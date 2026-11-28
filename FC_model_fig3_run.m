% FC_model_fig3_run
% Fig3 analysis for Alternate care sites to reduce hospital strain in the early
% stages of future pandemics: a modeling study.
% Sample baseline occupancy once per parameter row; share input parameters
% across capacity scenarios, with independent reproducible trajectory streams.
% Save overload, time at capacity, day-100 status, and cumulative infections.
% Each block is saved atomically. Create STOP_AFTER_BLOCK in output_dir for a
% graceful stop; remove it and rerun the same host configuration to resume.
try
if exist('fig3_parameters','var') && exist('fig3_config','var')
 par_samples_shared=fig3_parameters.samples;y0=fig3_parameters.y0;Cap_H=fig3_parameters.Cap_H;
 sampling_audit=fig3_parameters.sampling_audit;model_revision=fig3_parameters.model_revision;
 host_label=fig3_config.host_label;workers=fig3_config.workers;out_dir=fig3_config.output_dir;queue=[];
else
 run('host_config.m');
 bundle=load(bundle_path,'par_samples_shared','y0','Cap_H','sampling_audit','model_revision');
 par_samples_shared=bundle.par_samples_shared;y0=bundle.y0;Cap_H=bundle.Cap_H;
 sampling_audit=bundle.sampling_audit;model_revision=bundle.model_revision;
 out_dir=fullfile(pwd,'Output');
end
assert(strcmp(model_revision,'20261125_competing_exits_v1'));
NS=10000;block_size=1000;dt=1/24;time_grid=0:dt:100;F_ratios=[0:.04:.48,.5];
assert(sum(y0)==100000&&y0(2)==20&&numel(F_ratios)==14);
assert(all(cellfun(@(p)size(p,1)>=NS,par_samples_shared(1:4))));
% Distributional uncertainty assumptions, not an estimated global distribution.
occupancy_spec=struct('lower',.4,'upper',.95,'mean',.714,'concentration',6,'seed',271127);
if exist('fig3_parameters','var'),occupancy_spec=fig3_parameters.occupancy_spec;end
assert(occupancy_spec.lower>=0&&occupancy_spec.upper<1&&occupancy_spec.lower<occupancy_spec.mean ...
 &&occupancy_spec.mean<occupancy_spec.upper&&occupancy_spec.concentration>0);
q=(occupancy_spec.mean-occupancy_spec.lower)/(occupancy_spec.upper-occupancy_spec.lower);
occupancy_spec.alpha=q*occupancy_spec.concentration;
occupancy_spec.beta=(1-q)*occupancy_spec.concentration;
previous_stream=RandStream.getGlobalStream;
RandStream.setGlobalStream(RandStream('Threefry','Seed',occupancy_spec.seed));
occupancy_samples=occupancy_spec.lower+(occupancy_spec.upper-occupancy_spec.lower)*...
 betarnd(occupancy_spec.alpha,occupancy_spec.beta,NS,1);
alternative_samples=occupancy_spec.lower+(occupancy_spec.upper-occupancy_spec.lower)*betarnd(q*3,(1-q)*3,NS,1);
RandStream.setGlobalStream(previous_stream);
assert(all(occupancy_samples>occupancy_spec.lower&occupancy_samples<occupancy_spec.upper));
assert(abs(mean(occupancy_samples)-occupancy_spec.mean)<.01,'Unexpected occupancy sample mean');
% Queue columns: pathogen, hospital-capacity index, facility-ratio index,
% occupancy specification (1: bounded Beta; 2: fixed 71.4%; 3: wider bounded Beta).
all_queue=[];
for v=1:4,for h=1:5,for f=1:14,all_queue(end+1,:)=[v,h,f,1];end,end,end %#ok<SAGROW>
representative_h=[1,1,5,2];
for spec=2:3
 for v=1:4
  for f=[1,14]
   all_queue(end+1,:)=[v,representative_h(v),f,spec]; %#ok<SAGROW>
  end
 end
end
if isempty(queue),queue=all_queue;end
assert(all(ismember(queue,all_queue,'rows'))&&size(unique(queue,'rows'),1)==size(queue,1));
input_signature=zeros(4,3);
for v=1:4
 a=par_samples_shared{v}(1:NS,1:10);input_signature(v,:)=[sum(a,'all'),sum(a.^2,'all'),sum(a.*(1:NS)','all')];
end
run_config=struct('revision','20261127_sampled_occupancy_blocks_v1',...
 'model_revision',model_revision,'NS',NS,'block_size',block_size,'dt',dt,'horizon',100,...
 'F_ratios',F_ratios,'Cap_H',Cap_H,'population',sum(y0),'y0',y0,...
 'occupancy_spec',occupancy_spec,'occupancy_samples',occupancy_samples,'alternative_samples',alternative_samples,...
 'alternative_concentration',3,...
 'input_signature',input_signature,'all_queue',all_queue,'process_seed',192,...
 'stream_rule','global_scenario_zero_based*100000+rep',...
 'duration_rule','H>=available capacity at left endpoints on [0,100); day100 separate');
if ~exist(out_dir,'dir'),mkdir(out_dir);end
blocks_dir=fullfile(out_dir,'Blocks');if ~exist(blocks_dir,'dir'),mkdir(blocks_dir);end
manifest=fullfile(out_dir,'manifest.mat');
if isfile(manifest)
 old=load(manifest);assert(isequaln(old.run_config,run_config)&&isequaln(old.sampling_audit,sampling_audit));
 assert(isequal(old.queue,queue),'Assignment changed; use another output directory.');
else
 save(manifest,'run_config','sampling_audit','queue','host_label','workers','-v7.3');
end
finished_file=fullfile(out_dir,'complete.mat');
if isfile(finished_file)
 a=load(finished_file,'run_config','queue','completed');
 assert(isequaln(a.run_config,run_config)&&isequal(a.queue,queue)&&all(a.completed));
 fprintf('FIG3_MATCHING_RESULTS_REUSED %s\n',finished_file);return;
end
% Verify the recorded endpoint and basic state invariants before using workers.
assert(sum([0;10;10]>=10)*dt==2*dt);
for v=1:4
 p=par_samples_shared{v}(1,1:10)';
 X=independent_trajectory(0:dt:2,y0,dt,16.302,28.5,p,v,192);
 Y=independent_trajectory(0:dt:2,y0,dt,16.302,28.5,p,v,192);
 assert(isequal(X,Y)&&all(sum(X,2)==sum(y0))&&all(X>=0,'all')&&all(X==floor(X),'all'));
end
cluster=parcluster('Processes');cluster.NumWorkers=workers;
cluster.JobStorageLocation=fullfile(out_dir,'pool_jobs');
if ~exist(cluster.JobStorageLocation,'dir'),mkdir(cluster.JobStorageLocation);end
pool=gcp('nocreate');if isempty(pool),parpool(cluster,workers);else,assert(pool.NumWorkers==workers);end
pctRunOnAll('maxNumCompThreads(1);');
% Full-horizon pilot checks all four pathogens, both care conditions and bounds.
pilot_file=fullfile(out_dir,'pilot.mat');
if ~isfile(pilot_file)
 pilot_ok=false(2000,1);pilot_clock=tic;
 parfor rep=1:2000
  v=mod(rep-1,4)+1;fc=28.5*mod(floor((rep-1)/4),2);b=.4+.55*mod(floor((rep-1)/8),2);
  hc=57*(1-b);p=par_samples_shared{v}(rep,1:10)'; %#ok<PFBNS>
  X=independent_trajectory(time_grid,y0,dt,hc,fc,p,900000000+rep,192);
  H=sum(X(:,8:10),2);d=sum(H(1:end-1)>=hc)*dt;
  pilot_ok(rep)=all(X>=0,'all')&&all(X==floor(X),'all')&&all(sum(X,2)==sum(y0))&&d>=0&&d<=100;
 end
 assert(all(pilot_ok),'Pilot failed.');pilot_seconds=toc(pilot_clock);
 save(pilot_file,'pilot_ok','pilot_seconds','run_config');
 fprintf('PILOT_PASS trajectories=2000 seconds=%.3f %s\n',pilot_seconds,char(datetime('now')));
end
K=size(queue,1);nblocks=NS/block_size;overload=false(NS,K);days_at_capacity=zeros(NS,K,'single');
at_day100=false(NS,K);infected=zeros(NS,K,'uint32');completed=false(K,1);cell_seconds=zeros(K,1);
done_blocks=0;started=datetime('now');
for qi=1:K
 v=queue(qi,1);hi=queue(qi,2);fi=queue(qi,3);spec=queue(qi,4);
 global_id=(((v-1)*5+(hi-1))*14+(fi-1))*3+(spec-1);
 global_cell=find(ismember(all_queue,queue(qi,:),'rows'));assert(isscalar(global_cell));
 if spec==1,b=occupancy_samples;elseif spec==2,b=repmat(.714,NS,1);else,b=alternative_samples;end
 hc=Cap_H(hi)*(1-b);fc=Cap_H(hi)*F_ratios(fi);pars=par_samples_shared{v};
 for bi=1:nblocks
  first=(bi-1)*block_size+1;last=bi*block_size;ids=first:last;
  destination=fullfile(blocks_dir,sprintf('cell_%03d_block_%02d.mat',global_cell,bi));
  if isfile(destination)
   a=load(destination);assert(isequal(a.condition,queue(qi,:))&&a.first==first&&a.last==last);
   o=a.o;d=a.d;e=a.e;ni=a.ni;elapsed=a.elapsed;
  else
   if isfile(fullfile(out_dir,'STOP_AFTER_BLOCK'))
    fprintf('GRACEFUL_STOP saved_blocks=%d %s\n',done_blocks,char(datetime('now')));
    delete(gcp('nocreate'));return;
   end
   fprintf('BLOCK_START cell=%d q=%d/%d block=%d/%d %s\n',global_cell,qi,K,bi,nblocks,char(datetime('now')));
   o=false(block_size,1);d=zeros(block_size,1,'single');e=false(block_size,1);ni=zeros(block_size,1,'uint32');timer=tic;
   block_hc=hc(ids);block_pars=pars(ids,1:10);block_stream_ids=global_id*100000+ids;
   parfor j=1:block_size
    X=independent_trajectory(time_grid,y0,dt,block_hc(j),fc,block_pars(j,:)',block_stream_ids(j),192);
    H=sum(X(:,8:10),2);o(j)=any(H>=block_hc(j));d(j)=single(sum(H(1:end-1)>=block_hc(j))*dt);
    e(j)=H(end)>=block_hc(j);ni(j)=uint32(sum(y0)-X(end,1));
   end
   elapsed=toc(timer);assert(all(d>=0&d<=100)&&all(d(~o)==0));condition=queue(qi,:);
   pending=[destination,'.pending.mat'];save(pending,'o','d','e','ni','elapsed','condition','first','last');
   movefile(pending,destination,'f');
  end
  overload(ids,qi)=o;days_at_capacity(ids,qi)=d;at_day100(ids,qi)=e;infected(ids,qi)=ni;
  cell_seconds(qi)=cell_seconds(qi)+elapsed;done_blocks=done_blocks+1;
  status=struct('host',host_label,'state','running','completed_blocks',done_blocks,'assigned_blocks',K*nblocks,...
   'completed_cells',qi-1+(bi==nblocks),'assigned_cells',K,'cell',global_cell,'block',bi,...
   'last_block_seconds',elapsed,'simulation_seconds',sum(cell_seconds),'updated',char(datetime('now')));
  tmp_status=fullfile(out_dir,'status_next.json');fid=fopen(tmp_status,'w');fprintf(fid,'%s',jsonencode(status));fclose(fid);
  % Progress is advisory: a reader's file lock must never abort saved computation.
  [status_ok,status_message]=movefile(tmp_status,fullfile(out_dir,'status.json'),'f');
  if ~status_ok,warning('FCModel:StatusWrite','Progress update skipped: %s',status_message);end
  fprintf('BLOCK_DONE %d/%d seconds=%.3f %s\n',done_blocks,K*nblocks,elapsed,char(datetime('now')));
 end
 completed(qi)=true;
end
assert(all(completed));finished=datetime('now');
pending=fullfile(out_dir,'complete_next.mat');
save(pending,'overload','days_at_capacity','at_day100','infected','completed','cell_seconds',...
 'run_config','sampling_audit','queue','workers','host_label','started','finished','-v7.3');
movefile(pending,finished_file,'f');delete(gcp('nocreate'));
fprintf('FIG3_COMPLETE %s\n',char(finished));
catch ME
fprintf(2,'%s\n',getReport(ME,'extended','hyperlinks','off'));rethrow(ME);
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

