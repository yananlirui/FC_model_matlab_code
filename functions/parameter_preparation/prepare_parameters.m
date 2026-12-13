function varargout=prepare_parameters(action,varargin)
% Current frozen inputs, design and explicit preparation actions. No default draws.
if nargin==0,action='current_run';end
switch char(action)
 case 'reproduction_metadata'
  if isempty(varargin),root=fileparts(fileparts(fileparts(mfilename('fullpath'))));else,root=varargin{1};end
  varargout{1}=jsondecode(fileread(fullfile(root,'functions','parameter_preparation','FC_model_reproducibility.json')));
 case 'current_run',[varargout{1:nargout}]=fc_load_current_run_inputs(varargin{:});
 case 'fc_load_current_parameter_inputs',[varargout{1:nargout}]=fc_load_current_parameter_inputs(varargin{:});
 case 'fc_occupancy_spec',[varargout{1:nargout}]=fc_occupancy_spec(varargin{:});
 case 'fc_sample_occupancy',[varargout{1:nargout}]=fc_sample_occupancy(varargin{:});
 case 'fc_future_fig5_design',[varargout{1:nargout}]=fc_future_fig5_design(varargin{:});
 case 'prepare_quarter_day_fig5_inputs',[varargout{1:nargout}]=prepare_quarter_day_fig5_inputs(varargin{:});
 otherwise,error('FCEntry:Action','Unknown prepare_parameters action.');
end
end

function [bank,inputs,release]=fc_load_current_run_inputs()
% Select the already approved run mapping; never redraw or mutate frozen files.
[base,inputs,release]=fc_load_current_parameter_inputs();
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
relative='output/Corrected_Fig5_Run_Inputs.mat';
file=fullfile(root,relative);metadata=prepare_parameters('reproduction_metadata',root);
assert(isfile(file),'FCParameters:RunMapping','The approved current run mapping is required; no fallback to an old grid.');
v=metadata.corrected_input_validation;h=fc_project_files('fc_final_digest',file);
assert(strcmp(v.status,'PASS')&&v.basic_parameter_rows_unchanged&&strcmp(h,v.output_sha256),...
 'FCParameters:RunMappingHash','Current run mapping has not passed its saved acceptance.');
m=load(file,'bank','inputs','run_release');design=fc_future_fig5_design();
assert(isequaln(m.inputs,inputs)&&isequaln(m.bank.samples,base.samples)&&isequaln(m.bank.conditional,base.conditional)&&...
 isequaln(m.bank.distribution_spec,base.distribution_spec),'FCParameters:RunMappingRows','The run mapping changed underlying frozen samples.');
assert(isequal(m.bank.scenario_grid.R0,design.R0)&&isequal(m.bank.scenario_grid.ps,design.ps)&&...
 m.run_release.time_step_days==.25,'FCParameters:RunMappingGrid','Current scenario grid does not match its approved design.');
bank=m.bank;release.returned_bank_source_relative=relative;release.returned_bank_source_sha256=h;
release.returned_mapping_version=m.run_release.version;
release.severity_grid_status='Returned current run mapping: corrected severity endpoint; original occupancy-only bank remains unchanged.';
end

function [bank,inputs,release]=fc_load_current_parameter_inputs()
% Explicit occupancy-only source release. Its original scenario grid is retained.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
metadata=prepare_parameters('reproduction_metadata',root);
release=metadata.parameter_release;assert(~release.automatic_simulation_start);
master=fc_project_files('fc_relocate_paths',fullfile(root,release.master_inputs_relative));
frozen=fc_project_files('fc_relocate_paths',fullfile(root,release.schemeB_bank_relative));
assert(strcmp(fc_project_files('fc_final_digest',master),release.master_inputs_sha256),'Current master input checksum mismatch');
assert(strcmp(fc_project_files('fc_final_digest',frozen),release.schemeB_bank_sha256),'Current Scheme B checksum mismatch');
a=load(master,'inputs');b=load(frozen,'bank','occupancy_inputs','parameter_release');
inputs=a.inputs;bank=b.bank;s=fc_occupancy_spec();
assert(strcmp(inputs.occupancy_spec.version,s.version));
assert(isequal(inputs.occupancy,b.occupancy_inputs.occupancy));
assert(inputs.NS==10000&&height(bank.samples)==10000);
assert(isequal(bank.samples.Parameter_ID,(1:10000)'));
assert(inputs.occupancy_spec.alpha==s.alpha&&inputs.occupancy_spec.beta==s.beta);
end

function s=fc_occupancy_spec()
% Current prospective prior. Historical results retain their original inputs.
s=struct('version','occupancy_empirical_beta_20261210_v1',...
 'distribution','Beta','alpha',14.6364,'beta',5.8474,...
 'seed',271127,'generator','Threefry','sample_count',10000,...
 'mean',14.6364/(14.6364+5.8474),...
 'source','OECD Health Statistics 2025 Figure 5.20; 30-country latest cross-section; MLE rounded as authorized');
end

function [occupancy,replay]=fc_sample_occupancy(n,s)
% Dedicated stream: preserves caller RNG and all other parameter draws.
if nargin<2,s=fc_occupancy_spec();end
assert(n==s.sample_count && s.alpha==14.6364 && s.beta==5.8474);
old=RandStream.getGlobalStream;restore=onCleanup(@()RandStream.setGlobalStream(old));
stream=RandStream(s.generator,'Seed',s.seed);
RandStream.setGlobalStream(stream);initial=stream.State;
occupancy=betarnd(s.alpha,s.beta,n,1); % Unscaled, untruncated Beta on (0,1).
replay=struct('generator',s.generator,'seed',s.seed,'initial_state',initial,...
 'final_state',stream.State,'MATLAB_version',version,'function','betarnd(alpha,beta,n,1)');
assert(all(isfinite(occupancy)&occupancy>0&occupancy<1));
end

function design = fc_future_fig5_design()
% Current intended Fig5 scenario design, revised 10 December 2026.
% This is a prospective design, NOT coordinates for existing results.
% Never use it to relabel historical results or modify a frozen bank.
design.design_id = 'Fig5_ps_upper_corrected_20261210';
design.R0 = linspace(1.25,3.70,10);
design.ps = linspace(0.038,0.9046435015080864,10);
design.hospital_beds_per_100k = [57 140 283 446 736];
design.acs_capacity_proportion = [0 0.5];
design.simulations_per_scenario = 10000;
design.scenario_count = numel(design.R0)*numel(design.ps)*5*2;
design.total_simulations = design.scenario_count*10000;
design.automatic_simulation_start = false;
assert(design.scenario_count==1000 && design.total_simulations==10000000);
assert(all(diff(design.ps)>0) && design.ps(end)<1);
end

function report=prepare_quarter_day_fig5_inputs(root)
% Deterministic prospective grid remapping; no draws or propagation model calls.
if nargin==0,root=fileparts(fileparts(fileparts(mfilename('fullpath'))));end
dest=fullfile(root,'working','data','rerun_quarter_day_20261210');
file=fullfile(dest,'Corrected_Fig5_Run_Inputs.mat');assert(~isfile(file),'No overwrite of an existing mapping');
caller=rng;[bank,inputs,source_release]=fc_load_current_parameter_inputs();original=bank;
design=fc_future_fig5_design();assert(design.ps(end)==0.9046435015080864);
S=bank.samples;N=height(S);assert(N==10000&&isequal(S.Parameter_ID,(1:N)'));
g=bank.scenario_grid;g.R0=design.R0;g.ps=design.ps;
g.P1=S.q.*g.ps;g.P2=(1-S.q).*g.ps;g.P3=ones(N,1)*(1-g.ps);
g.gamma_days=S.T1_days.*g.P1+S.T2_days.*g.P2+S.T3_days.*g.P3;g.gamma=1./g.gamma_days;
assert(all(g.gamma_days>0&isfinite(g.gamma_days),'all'));
assert(all(g.P1>=0&g.P2>=0&g.P3>=0,'all')&&max(abs(g.P1+g.P2+g.P3-1),[],'all')<8*eps);
g.rho_Funit_Vinv=zeros(N,10);g.beta=zeros(N,10,10);g.R0_back=g.beta;g.max_R0_error_by_parameter_ps=zeros(N,10);
for j=1:10
 for n=1:N
  delta=1/S.incubation_days(n);gamma=g.gamma(n,j);pa=S.pa(n);
  F=[S.k(n),1,1;0,0,0;0,0,0];V=[delta,0,0;-(1-pa)*delta,gamma,0;-pa*delta,0,gamma];
  rho=max(abs(eig(F/V)));assert(isfinite(rho)&&rho>0);g.rho_Funit_Vinv(n,j)=rho;
  for ir=1:10
   beta=g.R0(ir)/rho;back=max(abs(eig((beta*F)/V)));
   g.beta(n,ir,j)=beta;g.R0_back(n,ir,j)=back;
  end
  g.max_R0_error_by_parameter_ps(n,j)=max(abs(reshape(g.R0_back(n,:,j),1,10)-g.R0));
 end
 fprintf('FULL_NGM_MAPPING_CHECK %d/10 severity levels\n',j);
end
assert(max(g.max_R0_error_by_parameter_ps,[],'all')<1e-12);
bank.scenario_grid=g;bank.metadata.run_mapping_version='new_occupancy_corrected_ps_quarter_day_20261210';
bank.metadata.run_mapping_note='Same nine frozen basic inputs; only scenario-dependent probabilities, gamma and full-NGM beta remapped. Step length is a run configuration, not an extra random input.';
assert(isequaln(bank.samples,original.samples)&&isequaln(bank.conditional,original.conditional)&&isequaln(bank.reproducibility,original.reproducibility)&&isequaln(bank.distribution_spec,original.distribution_spec));
assert(isequal(caller,rng));
run_release=struct('version','new_occupancy_corrected_ps_quarter_day_20261210',...
 'time_step_days',.25,'horizon_days',100,'ps_grid',g.ps,'R0_grid',g.R0,...
 'occupancy_alpha',inputs.occupancy_spec.alpha,'occupancy_beta',inputs.occupancy_spec.beta,...
 'source_release',source_release,'new_parameter_draws',0,'propagation_model_runs',0,...
 'status','INPUT_MAPPING_PASS_NOT_A_SIMULATION_LAUNCH');
save(file,'bank','inputs','run_release','-v7.3');z=load(file);assert(isequaln(z.bank,bank)&&isequaln(z.inputs,inputs));
report=struct('status','PASS','rows',N,'scenario_mappings',1000000,'max_R0_reverse_error',max(g.max_R0_error_by_parameter_ps,[],'all'),...
 'basic_parameter_rows_unchanged',true,'random_state_unchanged',true,'new_draws',0,...
 'source_bank_sha256',source_release.schemeB_bank_sha256,'output_sha256',fc_project_files('fc_final_digest',file),...
 'output_bytes',dir(file).bytes,'simulations_submitted',0,'time_step_days',.25);
f=fopen(fullfile(dest,'Corrected_Input_Validation.json'),'w');assert(f>0);fprintf(f,'%s',jsonencode(report,PrettyPrint=true));fclose(f);
fprintf('CORRECTED_QUARTER_DAY_INPUTS_PASS; max full-NGM error %.8g. No simulations started.\n',report.max_R0_reverse_error);
end
