function report=run_simulations(root,spec)
% Explicit full reproduction from frozen inputs. No implicit remote access.
% Without confirm_full_run=true, return a plan and perform no computation.
if nargin<2,spec=struct;end
meta=prepare_parameters('reproduction_metadata',root);
tasks=meta.tasks;ct=meta.timestep_tasks;
reuse=[tasks.reuse_task]>0;
assert(numel(unique(string({tasks.id})))==numel(tasks)&&all([tasks.target]==10000));
for k=find(reuse)
 t=tasks(k);c=ct(t.reuse_task);
 assert(c.dt_hours/24==.25&&c.pathogen_index==t.virus&&c.beds==t.hospital_beds&&...
  c.pair_id==t.pair_id&&c.ACS(t.reuse_arm)==t.acs_ratio,...
  'FCReproduce:ReuseMapping','A reused timestep arm does not match its Fig4 scenario.');
end
report=struct('status','PLAN_ONLY','registry_scenarios',numel(tasks),...
 'registry_simulations',sum([tasks.target]),'timestep_simulations',400000,...
 'reused_registry_simulations',sum([tasks(reuse).target]),...
 'new_simulations',sum([tasks(~reuse).target])+400000,...
 'time_steps_days',[1 .5 .25 .125 1/24],'parameter_redraws',0,...
 'default_step_days',.25,'automatic_server_access',false);
assert(report.registry_scenarios==1404&&report.new_simulations==14360000);
disp(report);
if ~isfield(spec,'confirm_full_run')||~isequal(spec.confirm_full_run,true)
 fprintf('PLAN ONLY. To run, provide a new destination and confirm_full_run=true.\n');return
end
assert(isfield(spec,'destination'),'FCReproduce:Destination','An independent destination is required.');
dest=char(spec.destination);
assert(~isempty(regexp(dest,'^([A-Za-z]:[\\/]|/)','once')),'Use an absolute destination path.');
dest=char(java.io.File(dest).getCanonicalPath());root=char(java.io.File(root).getCanonicalPath());
assert(~strcmpi(dest,root)&&~startsWith(lower(dest),lower([root filesep 'output' filesep]))&&...
 ~strcmpi(dest,fullfile(root,'output'))&&~startsWith(lower(dest),lower([root filesep 'functions' filesep])),...
 'FCReproduce:ProtectedOutput','Do not use the project, formal output or function tree as the run destination.');
workers=0;if isfield(spec,'workers'),workers=spec.workers;end
validateattributes(workers,{'numeric'},{'scalar','integer','nonnegative'});
resume=isfield(spec,'resume')&&isequal(spec.resume,true);
raw=fullfile(dest,'working','reproduction','blocks');source=fullfile(dest,'working','reproduction','exports');
receipt_file=fullfile(dest,'working','reproduction','run.json');
meta_file=fullfile(root,'functions','parameter_preparation','FC_model_reproducibility.json');
meta_sha=fc_project_files('fc_final_digest',meta_file);
if isfolder(dest)
 assert(resume&&isfile(receipt_file),'FCReproduce:ExistingRun','An existing run requires resume=true and its run record.');
 old=jsondecode(fileread(receipt_file));
 assert(strcmp(old.metadata_sha256,meta_sha),'FCReproduce:Version','Cannot resume with changed code or frozen inputs.');
 complete=fullfile(dest,'working','reproduction','completion.json');
 if isfile(complete)
  report=jsondecode(fileread(complete));assert(strcmp(fc_project_files('fc_final_digest',report.mat_file),report.mat_sha256));
  report.status='PASS_EXISTING_COMPLETE_RUN';return
 end
else
 mkdir(dest);mkdir(fullfile(dest,'output'));mkdir(raw);mkdir(source);
 % An independent replay project; never copy old result MAT/Excel as new data.
 copyfile(fullfile(root,'FC_model_main.m'),fullfile(dest,'FC_model_main.m'));
 copyfile(fullfile(root,'README.md'),fullfile(dest,'README.md'));
 copyfile(fullfile(root,'functions'),fullfile(dest,'functions'));
 for k=1:numel(meta.input_files)
  e=meta.input_files(k);p=fullfile(dest,e.relative);folder=fileparts(p);if ~isfolder(folder),mkdir(folder);end
  if ~isfile(p),copyfile(fullfile(root,e.relative),p);end
  assert(strcmp(fc_project_files('fc_final_digest',p),e.sha256));
 end
 old=struct('metadata_sha256',meta_sha,'inputs_sha256',meta.run_config.inputs_sha256,...
  'expected_new_simulations',report.new_simulations,'parameters_redrawn',false,'workers',workers);
 write_record(receipt_file,old);
end
% Validate code, inputs and mappings without entering a model loop.
run_frozen_task(dest,struct('task_id',tasks(1).id,'parameter_ids',zeros(0,1)));
pool=[];owned=false;
if workers>0
 assert(license('test','Distrib_Computing_Toolbox'),'Parallel Computing Toolbox is required.');
 pool=gcp('nocreate');
 if isempty(pool),pool=parpool('Processes',workers);owned=true;
 else,assert(pool.NumWorkers==workers,'Do not resize an existing parallel pool automatically.');end
end
cleanup=onCleanup(@()close_owned_pool(pool,owned)); %#ok<NASGU>
% First compute five-step pairs. The quarter-day records feed Fig4 baselines.
jobs=cell(0,1);
for k=1:numel(ct)
 for first=1:1000:10000
  jobs{end+1,1}=struct('task_id',sprintf('FigS5C:%d',k),'first',first,...
   'file',fullfile(raw,sprintf('step_%02d_%05d.mat',k,first))); %#ok<AGROW>
 end
end
execute_jobs(dest,jobs,workers);
jobs=cell(0,1);
for k=find(~reuse)
 for first=1:1000:10000
  jobs{end+1,1}=struct('task_id',tasks(k).id,'first',first,...
   'file',fullfile(raw,sprintf('%s_%05d.mat',tasks(k).id,first))); %#ok<AGROW>
 end
end
execute_jobs(dest,jobs,workers);
exports_ready=fullfile(source,'exports_complete.json');
if ~isfile(exports_ready)
cfg=meta.run_config;cfg.task_id='FC_model_independent_reproduction';cfg.role='local';cfg.workers=workers;
cfg.remote_root=dest;cfg.reuse_root=raw;
provenance=struct('step_days',.25,'config',cfg,'source','Independent frozen-input reproduction',...
 'acceptance',struct('status','PASS','all_hashes_checked',true));
% Assemble the same individual-outcome interfaces used by validated statistics.
for module={'Fig4','Fig3B_FigS2'}
 ix=find(strcmp({tasks.module},module{1}));outcomes=cell(numel(ix),1);
 for k=1:numel(ix),outcomes{k}=read_task(raw,tasks(ix(k)),meta);end
 save(fullfile(source,[module{1} '_individual_outcomes.mat']),'outcomes','provenance','-v7.3');
end
metric_dictionary=fc_model_checks('fc_final_bulk_dictionary');
write_record(fullfile(source,'metric_dictionary.json'),metric_dictionary);
write_record(fullfile(source,'substitution_design.json'),meta.substitution_design);
write_manifest(source,{'Fig4_individual_outcomes.mat','Fig3B_FigS2_individual_outcomes.mat',...
 'metric_dictionary.json','substitution_design.json'});
% Endpoint-only remaining modules, with block hashes retained in receipts.
ix=find(~ismember({tasks.module},{'Fig4','Fig3B_FigS2'}));
q=struct('tasks',tasks(ix),'Parameter_ID',(1:10000)','occupancy',[],'provenance',provenance,...
 'overload',false(10000,numel(ix)),'capacity_days',zeros(10000,numel(ix)),...
 'cumulative_infections',zeros(10000,numel(ix)),'receipts',{cell(numel(ix),10)});
for k=1:numel(ix)
 o=read_task(raw,tasks(ix(k)),meta);q.occupancy=o.occupancy;
 q.overload(:,k)=logical(o.metrics(:,1));q.capacity_days(:,k)=o.metrics(:,2);
 q.cumulative_infections(:,k)=o.metrics(:,3);q.receipts(k,:)=o.metadata;
end
remaining=fullfile(source,'remaining');mkdir_if_missing(remaining);
save(fullfile(remaining,'remaining_outcomes.mat'),'-struct','q','-v7.3');
write_manifest(remaining,{'remaining_outcomes.mat'});
write_record(fullfile(source,'reproduction_layout.json'),struct('roles',{{'remaining'}}));
% Current five-step counts; no historical result substitution.
croot=fullfile(source,'timestep');mkdir_if_missing(fullfile(croot,'results'));cfiles={};
for k=1:numel(ct)
 t=ct(k);left=read_step_arm(raw,k,1);right=read_step_arm(raw,k,2);
 z=fc_statistics('paired',left(:,1),right(:,1),(1:10000)',(1:10000)');
 c=struct('task',t,'stats',z);rel=fullfile('results',sprintf('scenario_pair_%02d.json',k));
 write_record(fullfile(croot,rel),c);cfiles{end+1}=rel; %#ok<AGROW>
end
write_record(fullfile(croot,'results','acceptance.json'),struct('status','PASS','simulations',400000,'all_hashes_checked',true));
entries=cell(numel(cfiles),1);
for k=1:numel(cfiles),entries{k}=struct('relative',cfiles{k},'sha256',fc_project_files('fc_final_digest',fullfile(croot,cfiles{k})));end
write_record(fullfile(croot,'transfer_manifest.json'),vertcat(entries{:}));
write_record(exports_ready,struct('metadata_sha256',meta_sha,'all_blocks_checked',true));
else
 e=jsondecode(fileread(exports_ready));assert(strcmp(e.metadata_sha256,meta_sha)&&e.all_blocks_checked);
end
% These functions contain the already validated Wilson/Newcombe/bootstrap code.
postprocess_results('fc_build_local_release',dest,source);
staged=fullfile(dest,'working','reproduction','completed_results.mat');
if ~isfile(staged),postprocess_results('fc_complete_local_release',dest,source,staged);end
partial=fullfile(dest,'output','FC_model_final_results.mat');
backup=fullfile(dest,'working','reproduction','Fig3_Fig4_results.mat');
assert(~isfile(backup));movefile(partial,backup);movefile(staged,partial);
addpath(fullfile(root,'functions','figures_and_tables'));
export_tables(partial,fullfile(root,'functions','figures_and_tables','table_template.xlsx'),...
 fullfile(dest,'output','FC_model_final_results.xlsx'));
report.status='PASS';report.destination=dest;report.mat_file=partial;
report.mat_sha256=fc_project_files('fc_final_digest',partial);
write_record(fullfile(dest,'working','reproduction','completion.json'),report);
fprintf('NEW_DATA_COMPLETE: %s\n',partial);
end

function execute_jobs(root,jobs,workers)
if workers>0
 parfor k=1:numel(jobs),execute_block(root,jobs{k});end
else
 for k=1:numel(jobs),execute_block(root,jobs{k});end
end
end

function execute_block(root,j)
receipt=[j.file '.ready.json'];
if isfile(receipt)
 r=jsondecode(fileread(receipt));assert(isfile(j.file)&&strcmp(fc_project_files('fc_final_digest',j.file),r.sha256));return
end
assert(~isfile(j.file),'FCReproduce:UncommittedBlock','Preserve and inspect a result lacking its commit record; do not overwrite it.');
spec=struct('task_id',j.task_id,'parameter_ids',(j.first:j.first+999)',...
 'allow_large_run',true,'retain_trajectories',false,'output_file',[j.file '.pending.mat']);
assert(~isfile(spec.output_file),'Inspect an interrupted pending block before resuming.');
r=run_frozen_task(root,spec);assert(size(r.results,1)==1000); %#ok<NASGU>
movefile(spec.output_file,j.file);
write_record(receipt,struct('task_id',j.task_id,'first',j.first,'N',1000,...
 'sha256',fc_project_files('fc_final_digest',j.file)));
fprintf('COMMITTED %s rows %d-%d\n',j.task_id,j.first,j.first+999);
end

function o=read_task(raw,t,meta)
o=struct('task',t,'Parameter_ID',(1:10000)','Simulation_ID',(t.ordinal-1)*10000+(1:10000)',...
 'metrics',zeros(10000,25),'parameters',zeros(10000,10),'occupancy',zeros(10000,1),...
 'KH',zeros(10000,1),'KF',[],'stream_ids',zeros(10000,1),'metadata',{cell(1,10)});
for k=1:10
 first=(k-1)*1000+1;ids=first:first+999;arm=1;
 if t.reuse_task>0
  file=fullfile(raw,sprintf('step_%02d_%05d.mat',t.reuse_task,first));arm=t.reuse_arm;
 else,file=fullfile(raw,sprintf('%s_%05d.mat',t.id,first));end
 receipt=jsondecode(fileread([file '.ready.json']));
 assert(receipt.first==first&&receipt.N==1000&&strcmp(receipt.sha256,fc_project_files('fc_final_digest',file)));
 a=load('-mat',file,'result');z=a.result;assert(isequal(z.Parameter_ID,ids'));
 for n=1:1000
  v=z.results{n,arm};assert(v.Parameter_ID==ids(n));
  o.metrics(ids(n),:)=v.metrics;o.parameters(ids(n),:)=v.parameters;
  o.occupancy(ids(n))=v.occupancy;o.KH(ids(n))=v.KH;o.KF=v.KF;o.stream_ids(ids(n))=v.stream_id;
 end
 receipt.inputs_sha256=meta.run_config.inputs_sha256;o.metadata{k}=receipt;
end
assert(isequal(o.stream_ids,meta.run_config.substream_base+t.pair_id*100000+o.Parameter_ID));
end

function M=read_step_arm(raw,k,arm)
M=zeros(10000,25);
for first=1:1000:10000
 file=fullfile(raw,sprintf('step_%02d_%05d.mat',k,first));r=jsondecode(fileread([file '.ready.json']));
 assert(strcmp(r.sha256,fc_project_files('fc_final_digest',file)));a=load('-mat',file,'result');
 for n=1:1000,M(first+n-1,:)=a.result.results{n,arm}.metrics;end
end
end

function write_manifest(folder,names)
entries=cell(numel(names),1);
for k=1:numel(names),entries{k}=struct('name',names{k},'sha256',fc_project_files('fc_final_digest',fullfile(folder,names{k})));end
write_record(fullfile(folder,'transfer_manifest.json'),struct('all_transfer_hashes_pass',true,'files',vertcat(entries{:})));
end

function write_record(file,value)
f=fopen(file,'w');assert(f>=0);guard=onCleanup(@()fclose(f));fprintf(f,'%s',jsonencode(value));
end

function mkdir_if_missing(folder),if ~isfolder(folder),mkdir(folder);end,end
function close_owned_pool(pool,owned),if owned&&~isempty(pool),delete(pool);end,end
