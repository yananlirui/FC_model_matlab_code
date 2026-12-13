function result=run_frozen_task(root,spec)
% Reproduce named current-release tasks from immutable frozen rows.
% Never samples parameters. Default maximum 100 trajectories; large runs require
% a separate explicit allow_large_run flag and caller-specified independent output.
if nargin<1||isempty(root),root=fileparts(fileparts(fileparts(mfilename('fullpath'))));end
assert(nargin==2&&isstruct(spec)&&isfield(spec,'task_id')&&isfield(spec,'parameter_ids'));
d=fullfile(root,'working/reproducibility_release_20261212');
code_manifest=fullfile(d,'current_core_manifest.json');
if isfile(code_manifest)
 cm=jsondecode(fileread(code_manifest));for n=1:numel(cm.files),e=cm.files(n);assert(strcmp(fc_project_files('fc_final_digest',fullfile(root,e.relative)),e.sha256),'FCReproduce:CodeHash','Maintained reproduction code changed; review and version the release.');end
end
manifest=jsondecode(fileread(fullfile(d,'input_manifest.json')));
for j=1:numel(manifest.files),f=manifest.files(j);assert(strcmp(fc_project_files('fc_final_digest',fullfile(d,f.relative)),f.sha256),'FCReproduce:InputHash','Frozen input changed.');end
cfg=jsondecode(fileread(fullfile(d,'run_config.json')));a=load('-mat',fullfile(d,'job_inputs.mat'));ids=double(spec.parameter_ids(:));assert(all(ids>=1&ids<=10000&ids==round(ids))&&numel(unique(ids))==numel(ids));
if numel(ids)>100,assert(isfield(spec,'allow_large_run')&&isequal(spec.allow_large_run,true),'FCReproduce:LargeRunDisabled','Large runs require explicit authorization.');end
if isfield(spec,'output_file'),assert(~isfile(spec.output_file),'Protect existing results');end
assert(strcmp(fc_project_files('fc_final_digest',fullfile(d,'job_inputs.mat')),cfg.inputs_sha256));
if startsWith(string(spec.task_id),'FigS5C:')
 ordinal=str2double(extractAfter(string(spec.task_id),':'));tasks=jsondecode(fileread(fullfile(d,'FigS5C_tasks.json')));ct=tasks(ordinal);assert(ordinal>=1&&ordinal<=20);dt=ct.dt_hours/24;arms=ct.ACS;task=struct('ordinal',ct.ordinal,'id',char(spec.task_id),'mode','native','virus',ct.pathogen_index,'hospital_beds',ct.beds,'population',100000,'initial_exposed',20,'pair_id',ct.pair_id);p=a.inputs.profiles{task.virus}.samples(ids,1:10);
else
 tasks=jsondecode(fileread(fullfile(d,'all_tasks.json')));ix=find(strcmp({tasks.id},spec.task_id));assert(isscalar(ix),'Unique registered task ID required');task=tasks(ix);dt=.25;arms=task.acs_ratio;
 switch task.mode
  case 'native',p=a.inputs.profiles{task.virus}.samples(ids,1:10);
  case 'group',p=a.group_matrices{task.matrix_index}(ids,1:10);
  case 'unknown'
   S=a.bank.samples(ids,:);g=a.bank.scenario_grid;R=g.R0(task.R0_index);ps=g.ps(task.ps_index);p=[repmat(R,numel(ids),1),repmat(ps,numel(ids),1),S.pa,S.k,S.incubation_days,g.gamma_days(ids,task.ps_index),S.onset_to_admission_days,S.mild_stage_days,S.presevere_stage_days,S.severe_stage_days];
   assert(all(abs(R./(p(:,4).*p(:,5)+p(:,6))-g.beta(ids,task.R0_index,task.ps_index))<1e-11));
  otherwise,error('Unsupported frozen task mode');
 end
end
assert(cfg.process_seed==192&&cfg.substream_base==51000000000);initial=RandStream.getGlobalStream;guard=onCleanup(@()RandStream.setGlobalStream(initial));t=(0:round(100/dt))'*dt;results=cell(numel(ids),numel(arms));
for k=1:numel(ids)
 for j=1:numel(arms)
  stream=cfg.substream_base+task.pair_id*100000+ids(k);s=RandStream('Threefry','Seed',cfg.process_seed);s.Substream=stream;RandStream.setGlobalStream(s);
  H=ceil(task.hospital_beds*task.population/100000*(1-a.inputs.occupancy(ids(k))));F=ceil(task.hospital_beds*task.population/100000*arms(j));y0=[task.population-task.initial_exposed,task.initial_exposed,zeros(1,9)];
  [X,E,Q]=simulate_fc_model(t,y0,dt,H,F,p(k,:));metrics=fc_model_checks('timestep_audit',X,E,Q,H,F,dt,p(k,:));
  simulation_id=(task.ordinal-1)*10000+ids(k);if startsWith(string(spec.task_id),'FigS5C:'),simulation_id=(2*task.ordinal+j-3)*10000+ids(k);end
  results{k,j}=struct('Simulation_ID',simulation_id,'Parameter_ID',ids(k),'stream_id',stream,'parameters',p(k,:),'occupancy',a.inputs.occupancy(ids(k)),'KH',H,'KF',F,'X',uint32(X),'events',E,'Q',Q,'metrics',metrics);
  if isfield(spec,'retain_trajectories')&&~spec.retain_trajectories,results{k,j}=rmfield(results{k,j},{'X','events','Q'});end
 end
end
result=struct('task',task,'step_days',dt,'ACS',arms,'Parameter_ID',ids,'results',{results},'parameters_redrawn',false,'process_seed',cfg.process_seed,'substream_base',cfg.substream_base,'matlab_version',version);
if isfield(spec,'output_file'),save(spec.output_file,'result','-v7.3');end
end
