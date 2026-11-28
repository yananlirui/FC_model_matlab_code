function FC_model_initialization_run(parameter_inputs,output_dir,workers)
% Confirm initial-exposure and population sensitivities at fixed occupancy.
% Call after FC_model_main, using the in-memory fig3_parameters structure.
% Each condition uses 10,000 replicates; output is resumable in 1,000-run blocks.
NS=10000;
if nargin<3
 cluster=parcluster('Processes');workers=max(1,min(cluster.NumWorkers,feature('numcores')-2));
end
host_label='initialization';
par_samples_shared=parameter_inputs.samples;Cap_H=parameter_inputs.Cap_H;
sampling_audit=parameter_inputs.sampling_audit;model_revision=parameter_inputs.model_revision;
assert(all(cellfun(@(p)size(p,1)>=NS,par_samples_shared(1:4))));
dt=1/24;t=0:dt:100;block_size=min(1000,NS);assert(mod(NS,block_size)==0);
settings=[100000,5;100000,40;50000,10;200000,40];h_indices=[1,1,5,2];
queue=zeros(32,3);qi=0;
for v=1:4,for ci=1:4,for fi=1:2,qi=qi+1;queue(qi,:)=[v,ci,fi];end,end,end
run_config=struct('revision','20261127_initialization_confirmation_v1','NS',NS,'dt',dt,...
 'settings',settings,'h_indices',h_indices,'Cap_H',Cap_H,'occupancy',.714,'F_ratios',[0,.5],...
 'process_seed',192,'queue',queue,'model_revision',model_revision);
out_dir=output_dir;if ~exist(out_dir,'dir'),mkdir(out_dir);end
blocks_dir=fullfile(out_dir,'Blocks');if ~exist(blocks_dir,'dir'),mkdir(blocks_dir);end
manifest=fullfile(out_dir,'manifest.mat');
if isfile(manifest)
 old=load(manifest);assert(isequaln(old.run_config,run_config)&&isequaln(old.sampling_audit,sampling_audit));
else
 save(manifest,'run_config','sampling_audit');
end
finished_file=fullfile(out_dir,'complete.mat');
if isfile(finished_file)
 a=load(finished_file,'run_config','completed');assert(isequaln(a.run_config,run_config)&&all(a.completed));
 fprintf('INITIALIZATION_CONFIRMATION_REUSED\n');return;
end
cluster=parcluster('Processes');cluster.NumWorkers=workers;cluster.JobStorageLocation=fullfile(out_dir,'pool_jobs');
if ~exist(cluster.JobStorageLocation,'dir'),mkdir(cluster.JobStorageLocation);end
pool=gcp('nocreate');if isempty(pool),parpool(cluster,workers);else,assert(pool.NumWorkers==workers);end
pctRunOnAll('maxNumCompThreads(1);');
K=size(queue,1);O=false(NS,K);D=zeros(NS,K,'single');E=false(NS,K);I=zeros(NS,K,'uint32');
completed=false(K,1);seconds=zeros(K,1);done_blocks=0;started=datetime('now');
for qi=1:K
 v=queue(qi,1);ci=queue(qi,2);fi=queue(qi,3);n=settings(ci,1);e0=settings(ci,2);
 y=[n-e0,e0,zeros(1,9)];total_beds=Cap_H(h_indices(v))*n/1e5;
 hc=total_beds*(1-.714);fc=total_beds*.5*(fi-1);pars=par_samples_shared{v};
 for bi=1:NS/block_size
  first=(bi-1)*block_size+1;last=bi*block_size;ids=first:last;
  dest=fullfile(blocks_dir,sprintf('cell_%02d_block_%02d.mat',qi,bi));
  if isfile(dest)
   a=load(dest);assert(isequal(a.condition,queue(qi,:))&&a.first==first&&a.last==last);
   o=a.o;d=a.d;ep=a.ep;ni=a.ni;elapsed=a.elapsed;
  else
   if isfile(fullfile(out_dir,'STOP_AFTER_BLOCK'))
    fprintf('INITIALIZATION_GRACEFUL_STOP\n');delete(gcp('nocreate'));return;
   end
   o=false(block_size,1);d=zeros(block_size,1,'single');ep=false(block_size,1);ni=zeros(block_size,1,'uint32');
   block_pars=pars(ids,1:10);streams=400000000+(qi-1)*100000+ids;timer=tic;
   parfor j=1:block_size
    X=independent_trajectory(t,y,dt,hc,fc,block_pars(j,:)',streams(j),192);
    hospital=sum(X(:,8:10),2);o(j)=any(hospital>=hc);
    d(j)=single(sum(hospital(1:end-1)>=hc)*dt);ep(j)=hospital(end)>=hc;ni(j)=uint32(n-X(end,1));
   end
   elapsed=toc(timer);assert(all(d>=0&d<=100)&&all(d(~o)==0));condition=queue(qi,:);
   pending=[dest,'.pending.mat'];save(pending,'o','d','ep','ni','elapsed','condition','first','last');movefile(pending,dest,'f');
  end
  O(ids,qi)=o;D(ids,qi)=d;E(ids,qi)=ep;I(ids,qi)=ni;seconds(qi)=seconds(qi)+elapsed;done_blocks=done_blocks+1;
  status=struct('host',host_label,'completed_blocks',done_blocks,'assigned_blocks',K*NS/block_size,...
   'cell',qi,'last_block_seconds',elapsed,'updated',char(datetime('now')));
  fid=fopen(fullfile(out_dir,'status_next.json'),'w');fprintf(fid,'%s',jsonencode(status));fclose(fid);
  [status_ok,status_message]=movefile(fullfile(out_dir,'status_next.json'),fullfile(out_dir,'status.json'),'f');
  if ~status_ok,warning('FCModel:StatusWrite','Progress update skipped: %s',status_message);end
  fprintf('INITIALIZATION_BLOCK_DONE %d/%d seconds=%.3f %s\n',done_blocks,K*NS/block_size,elapsed,char(datetime('now')));
 end
 completed(qi)=true;
end
finished=datetime('now');pending=fullfile(out_dir,'complete_next.mat');
save(pending,'O','D','E','I','completed','seconds','run_config','sampling_audit','queue','started','finished','-v7.3');
movefile(pending,finished_file,'f');delete(gcp('nocreate'));fprintf('INITIALIZATION_CONFIRMATION_COMPLETE\n');
end

function X=independent_trajectory(t,y0,dt,hc,fc,pars,stream_id,seed)
% One independent process stream per scenario/sample, unaffected by scheduling.
previous=RandStream.getGlobalStream;stream=RandStream('Threefry','Seed',seed);stream.Substream=stream_id;
RandStream.setGlobalStream(stream);cleanup=onCleanup(@()RandStream.setGlobalStream(previous));
X=simulate_fc_model(t,y0,dt,hc,fc,pars);
end

function X=simulate_fc_model(t_range, y0, dt, H_cap, F_cap, Known_par)
% Draw transitions from the current trajectory random stream.
% Reject invalid inputs before a NaN trajectory can be counted as no overload.
validateattributes(Known_par, {'numeric'}, {'real','vector','numel',10,'finite'}, mfilename, 'Known_par');
if Known_par(1) < 0 || any(Known_par(2:3) < 0 | Known_par(2:3) > 1) || ...
        Known_par(4) < 0 || any(Known_par(5:10) <= 0)
    error('FCModel:InvalidParameters', 'R0 and k must be nonnegative, ps and pa in [0,1], and durations positive.');
end
validateattributes(dt, {'numeric'}, {'real','scalar','finite','positive'}, mfilename, 'dt');
validateattributes(t_range, {'numeric'}, {'real','vector','nonempty','finite'}, mfilename, 't_range');
if numel(t_range) > 1 && any(abs(diff(t_range)-dt) > 1e-10*max(1,abs(dt)))
    error('FCModel:InvalidTimeGrid', 't_range must increase uniformly in steps of dt.');
end
validateattributes(y0, {'numeric'}, {'real','vector','numel',11,'finite','nonnegative','integer'}, mfilename, 'y0');
if sum(y0) <= 0
    error('FCModel:InvalidPopulation', 'Initial total population must be positive.');
end
validateattributes(H_cap, {'numeric'}, {'real','scalar','finite','nonnegative'}, mfilename, 'H_cap');
validateattributes(F_cap, {'numeric'}, {'real','scalar','finite','nonnegative'}, mfilename, 'F_cap');
R0    = Known_par(1);
ps    = Known_par(2);
pa    = Known_par(3);
k     = Known_par(4);
delta = 1/Known_par(5);
gamma = 1/Known_par(6);
fi_H  = 1/Known_par(7);
Tao_m = 1/Known_par(8);
Tao_p = 1/Known_par(9);
Tao_h = 1/Known_par(10);
beta  = R0/(k/delta+1/gamma);%beta=R0/(k/delta+(1-alpha)/gamma+alpha/fi_H);

ns     = numel(t_range); % Include the initial state and every requested time point
X      = zeros(ns,11);
X(1,:) = y0;
% Competing exits share one total departure probability. Splitting separate
% exponentials changes the total rate and branch proportions at finite dt.
p_leave_E = -expm1(-delta*dt);
p_exp1 = (1-pa)*p_leave_E;
p_exp2 = pa*p_leave_E;
p_rec  = -expm1(-gamma*dt);
p_leave_A = -expm1(-fi_H*dt);
p_as1 = (1-ps)*p_leave_A;
p_as2 = ps*p_leave_A;
p_Tom  = -expm1(-Tao_m*dt);
p_Top  = -expm1(-Tao_p*dt);
p_Toh  = -expm1(-Tao_h*dt);
% Explicit Euler-multinomial updates use step-start counts and capacity.
% Newly entered individuals wait until the next step for another transition.
% Capacity is a routing threshold, not a hard cap: batch admissions may cross it.
% These approximations still require time-step sensitivity checks.
for t = 2:ns
    S =X(t-1,1);E =X(t-1,2);C =X(t-1,3);A=X(t-1,4);
    F1=X(t-1,5);F2=X(t-1,6);F3=X(t-1,7);
    H1=X(t-1,8);H2=X(t-1,9);H3=X(t-1,10);R=X(t-1,11);
    N=S+E+C+A+F1+F2+F3+H1+H2+H3+R;
    H=H1+H2+H3;F=F1+F2+F3;
   
    p_inf = -expm1(-beta*(k*E+C+A)/N*dt);
    Multi_S = binornd(S,p_inf); 
    Multi_E = mnrnd(E,[p_exp1,p_exp2,1-p_leave_E]);
    Multi_C = binornd(C,p_rec);
    Multi_F1 = binornd(F1,p_Tom);
    Multi_F2 = binornd(F2,p_Top);
    Multi_F3 = binornd(F3,p_Toh); 
    Multi_H1 = binornd(H1,p_Tom); 
    Multi_H2 = binornd(H2,p_Top); 
    Multi_H3 = binornd(H3,p_Toh);
    X(t,1) = S - Multi_S(1);
    X(t,2) = E + Multi_S(1) - Multi_E(1)- Multi_E(2);
    X(t,3) = C + Multi_E(1) - Multi_C(1);

    if F>=F_cap && H<H_cap
        %p_F=0;p_H1=1;p_H2=1;
        Multi_A = mnrnd(A,[p_as1,p_as2,1-p_leave_A]);
        X(t,4) = A + Multi_E(2) - Multi_A(1)-Multi_A(2);
        X(t,5) = F1- Multi_F1(1);
        X(t,6) = F2- Multi_F2(1);
        X(t,7) = F3- Multi_F3(1);
        X(t,8) = H1+ Multi_A(1) - Multi_H1(1);
        X(t,9) = H2+ Multi_A(2) - Multi_H2(1);
        X(t,10)= H3+ Multi_F2(1)+ Multi_H2(1)-Multi_H3(1);
        X(t,11)= R + Multi_C(1) + Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    elseif F>=F_cap && H>=H_cap
        %p_F=0;p_H1=0;p_H2=0;
        Multi_A =binornd(A,p_rec);
        X(t,4) = A + Multi_E(2) - Multi_A(1);
        X(t,5) = F1- Multi_F1(1);
        X(t,6) = F2- Multi_F2(1);
        X(t,7) = F3+ Multi_F2(1)- Multi_F3(1);
        X(t,8) = H1- Multi_H1(1);
        X(t,9) = H2- Multi_H2(1);
        X(t,10)= H3+ Multi_H2(1)- Multi_H3(1);
        X(t,11)= R + Multi_C(1)+ Multi_A(1)+ Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    elseif F<F_cap && H<H_cap
        %p_F=1;p_H1=0;p_H2=1;
        Multi_A = mnrnd(A,[p_as1,p_as2,1-p_leave_A]);
        X(t,4) = A + Multi_E(2) - Multi_A(1) -Multi_A(2);
        X(t,5) = F1+ Multi_A(1) - Multi_F1(1);
        X(t,6) = F2+ Multi_A(2) - Multi_F2(1);
        X(t,7) = F3- Multi_F3(1);
        X(t,8) = H1- Multi_H1(1);
        X(t,9) = H2- Multi_H2(1);
        X(t,10)= H3+ Multi_F2(1)+ Multi_H2(1)-Multi_H3(1);
        X(t,11)= R + Multi_C(1) + Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    elseif F<F_cap && H>=H_cap
        %p_F=1;p_H1=0;p_H2=0;
        Multi_A = mnrnd(A,[p_as1,p_as2,1-p_leave_A]);
        X(t,4) = A + Multi_E(2) - Multi_A(1) - Multi_A(2);
        X(t,5) = F1+ Multi_A(1) - Multi_F1(1);
        X(t,6) = F2+ Multi_A(2) - Multi_F2(1);
        X(t,7) = F3+ Multi_F2(1)- Multi_F3(1);
        X(t,8) = H1- Multi_H1(1);
        X(t,9) = H2- Multi_H2(1);
        X(t,10)= H3+ Multi_H2(1)-Multi_H3(1);
        X(t,11)= R + Multi_C(1) + Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    end
    if any(~isfinite(X(t,:))) || any(X(t,:) < 0)
        error('FCModel:InvalidTrajectory', 'Nonfinite or negative state at step %d; do not classify this run as no overload.', t);
    end
end
end

