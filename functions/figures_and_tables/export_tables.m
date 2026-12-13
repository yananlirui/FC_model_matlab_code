function report=export_tables(mat_file,template_file,destination)
% Presentation only. Reuse the approved workbook and S5/S6 display conventions.
% MATLAB supplies saved values; the approved Python formatter restores Excel
% styles/merges without changing numeric XML literals. No resampling/model run.
assert(isfile(mat_file)&&isfile(template_file)&&~isfile(destination));
a=load('-mat',mat_file,'statistics','package_metadata');s=a.statistics;
assert(a.package_metadata.CI_processed&&s.CI_processed);
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
scratch=tempname(fullfile(root,'working'));
assert(startsWith(lower(char(System.IO.Path.GetFullPath(scratch))),lower([fullfile(root,'working') filesep])));
mkdir(scratch);cl=onCleanup(@()rmdir(scratch,'s'));
unzip(template_file,scratch);
keep={'README','Fig3A','Fig3B','Fig3_Contributions','Fig4_Overload','Fig4_Infections','Table S5','Table S6'};
parts=workbook_keep_sheets(scratch,keep);
% Preserve all template styles, merges, widths, row heights and print settings.
% Erase historical cell contents before supplying this release's values.
for k=1:numel(parts)
 d=xml_document(parts{k});cells=d.SelectNodes('//*[local-name()="sheetData"]//*[local-name()="c"]');
 for j=0:cells.Count-1
  c=cells.Item(j);
  if ismember(keep{k},{'Table S5','Table S6'})
   rn=str2double(regexp(char(c.GetAttribute('r')),'\d+$','match','once'));
   data_rows=[7:10 13:16 19:22 25:28 31:34];
   if rn<40&&~ismember(rn,data_rows),continue;end
  end
  children=c.SelectNodes('*[local-name()="f" or local-name()="v" or local-name()="is"]');
  for q=children.Count-1:-1:0,c.RemoveChild(children.Item(q));end
  c.RemoveAttribute('t');
 end
 d.Save(parts{k});
end
staged=fullfile(root,'working',[char(java_free_stamp()) '_FC_model_final_results.xlsx']);
assert(~isfile(staged));zip_template_package(scratch,staged);
info={...
 'FC_model current results','PARTIAL: Fig3 and Fig4 modules';...
 'Simulation time step (days)',.25;...
 'Observation period (days)',100;...
 'Simulations per scenario',10000;...
 'Fig4 scenarios',280;...
 'Additional Fig3B / FigS2 scenarios',60;...
 'Available modules','Fig3A, Fig3B, Fig4, FigS2, FigS3, Table S5, Table S6';...
 'Not included yet','Fig5, FigS4 and FigS5';...
 'Hospital overload probability CI',s.policy.probability;...
 'Paired probability difference CI',s.policy.probability_difference;...
 'Continuous mean / effect CI','10000 percentile Bootstrap resamples; paired rows for effects';...
 'Statistics revision',s.policy.version;...
 'Background occupancy','Beta(14.6364, 5.8474)';...
 'Historical results','Preserved separately; no historical outcomes included in this workbook';...
 'Detailed individual outcomes',fullfile(root,'output','FC_model_final_results.mat')};
writecell(info,staged,'Sheet','README','Range','A1','UseExcel',false);
T=s.representative_summary;B=s.representative_benefits;
base=T(T.acs_ratio==0,:);assert(height(base)==20);
writetable(base,staged,'Sheet','Fig3A','Range','A1','UseExcel',false);
writetable(s.substitution_chain,staged,'Sheet','Fig3B','Range','A1','UseExcel',false);
writetable(s.substitution_contributions,staged,'Sheet','Fig3_Contributions','Range','A1','UseExcel',false);
writetable(T,staged,'Sheet','Fig4_Overload','Range','A1','UseExcel',false);
writetable(B,staged,'Sheet','Fig4_Infections','Range','A1','UseExcel',false);
names={'H1N1pdm09','Ebola','SARS-CoV-2','SARS-CoV-1'};source_names={'Flu','Ebola','SARS-CoV-2','SARS-CoV-1'};
beds=[57 140 283 446 736];acs=[.08 .16 .32 .5];rows5=cell(80,16);rows6=cell(80,15);n=0;
for h=1:5
 for v=1:4
  b=T(strcmp(T.pathogen,source_names{v})&T.hospital_beds==beds(h)&T.acs_ratio==0,:);assert(height(b)==1);
  row=7+(h-1)*6+v-1;
  display5=cell(1,5);display6=cell(1,5);
  display5{1}=table_days_text(b.full_capacity_days,b.full_capacity_days_mean_ci_lower,b.full_capacity_days_mean_ci_upper);
  display6{1}=table_infections_text(b.cumulative_infections,b.cumulative_infections_mean_ci_lower,b.cumulative_infections_mean_ci_upper,true);
  for c=1:4
   z=B(strcmp(B.pathogen,source_names{v})&B.hospital_beds==beds(h)&abs(B.acs_ratio-acs(c))<1e-12,:);assert(height(z)==1);
   i=T(strcmp(T.condition_id,z.condition_id),:);assert(height(i)==1);n=n+1;
   display5{c+1}=table_days_text(z.duration_reduction_days,z.duration_reduction_ci_lower,z.duration_reduction_ci_upper);
   display6{c+1}=table_infections_text(z.relative_infections_reduction_percent,z.relative_infections_reduction_ci_lower,z.relative_infections_reduction_ci_upper,false);
   seed=s.bootstrap_groups{find(cellfun(@(g)g.virus==v&&g.hospital_beds==beds(h),s.bootstrap_groups))}.seed;
   rows5(n,:)={beds(h),names{v},acs(c),char(b.condition_id),char(z.condition_id),b.full_capacity_days,i.full_capacity_days,...
    z.duration_reduction_days,z.duration_reduction_ci_lower,z.duration_reduction_ci_upper,10000,'Current quarter-day individual outcomes',...
    'Matched Parameter_ID and process substream',sprintf('Paired percentile Bootstrap; B=10000; seed=%.0f',seed),...
    b.full_capacity_days_mean_ci_lower,b.full_capacity_days_mean_ci_upper};
   rows6(n,:)={beds(h),names{v},acs(c),char(b.condition_id),char(z.condition_id),b.cumulative_infections,i.cumulative_infections,...
    z.relative_infections_reduction_percent,z.relative_infections_reduction_ci_lower,z.relative_infections_reduction_ci_upper,...
    10000,10000,seed,b.cumulative_infections_mean_ci_lower,b.cumulative_infections_mean_ci_upper};
  end
  writecell([{names{v}},display5],staged,'Sheet','Table S5','Range',sprintf('A%d',row),'UseExcel',false);
  writecell([{names{v}},display6],staged,'Sheet','Table S6','Range',sprintf('A%d',row),'UseExcel',false);
 end
end
headers5={'hospital_beds_per_100000','pathogen','acs_capacity_proportion','baseline_condition_ID','intervention_condition_ID',...
 'baseline_mean_days','intervention_mean_days','paired_mean_reduction_days','MC95_lower_days','MC95_upper_days','N_paired',...
 'baseline_source','paired_source','CI_method','baseline_mean_MC95_lower_days','baseline_mean_MC95_upper_days'};
headers6={'hospital_beds_per_100k','pathogen','acs_capacity_proportion','baseline_condition_id','acs_condition_id',...
 'baseline_mean_cumulative_infections','acs_mean_cumulative_infections','relative_reduction_percent',...
 'relative_reduction_CI_lower_percent','relative_reduction_CI_upper_percent','n_simulations','bootstrap_replicates',...
 'bootstrap_seed','baseline_mean_MC95_lower_infections','baseline_mean_MC95_upper_infections'};
writecell([headers5;rows5],staged,'Sheet','Table S5','Range','A44','UseExcel',false);
writecell([headers6;rows6],staged,'Sheet','Table S6','Range','A44','UseExcel',false);
writecell({'Table S5. Cumulative time at or above hospital capacity and reductions associated with ACS activation across four representative PHEIC-level pathogens and five traditional hospital capacity levels.'},staged,'Sheet','Table S5','Range','A1','UseExcel',false);
writecell({'Table S6. Effects of ACSs on cumulative infections across different traditional hospital capacity levels and representative PHEIC-level pathogens.'},staged,'Sheet','Table S6','Range','A1','UseExcel',false);
note5=['Note: Cumulative days at hospital capacity are counted over 100 days when traditional hospital occupancy reached or exceeded available capacity. Means include all 10,000 simulations, including zero days. Parentheses show 95% Monte Carlo CIs from 10,000 percentile Bootstrap resamples. Reductions use paired simulation IDs relative to 0% ACS. Positive values indicate fewer days. ACS capacity is relative to total traditional hospital beds. ' char(8224) ' The estimate and both confidence limits have absolute values below 0.1 days. Full-precision values are below.'];
note6='Note: Cumulative infections are counted over 100 days per 100,000 population. Parentheses show 95% Monte Carlo CIs from 10,000 percentile Bootstrap resamples. Baseline means use ordinary resampling; relative reductions use paired IDs and equal 100 x (baseline mean - ACS mean) / baseline mean. Positive values indicate reductions. ACS capacity is relative to total traditional hospital beds. Full-precision values are below.';
writecell({note5},staged,'Sheet','Table S5','Range','A36','UseExcel',false);
writecell({note6},staged,'Sheet','Table S6','Range','A36','UseExcel',false);
% Current complete modules are added without changing earlier summary values.
if isfield(s,'fig5_probability')
 writetable(s.fig5_probability,staged,'Sheet','Fig5_Probability','UseExcel',false);
 writetable(s.fig5_reduction,staged,'Sheet','Fig5_Reduction','UseExcel',false);
 S4=s.fig5_probability;S4.avoiding_probability=1-S4.overload_probability;
 S4.avoiding_CI_lower=1-S4.upper;S4.avoiding_CI_upper=1-S4.lower;
 writetable(S4,staged,'Sheet','FigS4_Probability','UseExcel',false);
 assert(isfield(s,'sensitivity_display'),'Publication sensitivity mapping is required.');
 display=s.sensitivity_display;assert(height(display)==60);
 for panel=1:3
  q=display(display.Panel==string(char('A'+panel-1)),:);
  writetable(q,staged,'Sheet',['FigS5' char('A'+panel-1)],'UseExcel',false);
 end
 writecell({'FC_model current results','COMPLETE: current result modules';...
 'Available modules','Fig3, Fig4, Fig5, FigS2, FigS3, FigS4, FigS5, Table S5, Table S6';...
 'Time step (days)',.25;'Observation period (days)',100;...
 'Scope','Current empirical-Beta occupancy and corrected severity grid';...
 'Sensitivity reference','A/B reference points and C quarter-day use matched Fig4 reference results';...
 'Fig5 scenario count',1000;'Fig5 ACS pairs',500;...
 'Continuous CIs','Existing accepted 10000 percentile Bootstrap results preserved';...
 'Binary CIs','Wilson score; Newcombe paired method 10';...
 'Background occupancy','Beta(14.6364, 5.8474)';...
 'Complete raw trajectories','Retained on source servers';...
 'Detailed individual outcomes',fullfile(root,'output','FC_model_final_results.mat');...
 'Historical results','Preserved separately; no mixing with historical parameter releases';...
 'Statistics revision',s.policy.version;...
 'FigS5A','Population size; X_value in persons';...
 'FigS5B','Initial exposed proportion; X_value in percent';...
 'FigS5C','Simulation time step; X_value in days';...
 'FigS5 source identifiers','Original design panels, task IDs and raw X values retained in provenance columns'},staged,'Sheet','README','Range','A1','UseExcel',false);
end
% MATLAB writecell may auto-resize columns and unmerge title/note ranges.
% Finish presentation with the explicit user-approved Python formatter.
format_workbook_presentation(staged,template_file,root);
% Reopen and compare every full-precision table entry against the source.
q5=readcell(staged,'Sheet','Table S5','Range','A45:P124','UseExcel',false);
q6=readcell(staged,'Sheet','Table S6','Range','A45:O124','UseExcel',false);
compare_workbook_cells(q5,rows5);compare_workbook_cells(q6,rows6);
assert(height(readtable(staged,'Sheet','Fig3A','UseExcel',false))==20);
assert(height(readtable(staged,'Sheet','Fig4_Overload','UseExcel',false))==280);
movefile(staged,destination);
report=struct('status','PASS','workbook',destination,'scope',string(a.package_metadata.release_status),...
 'template',template_file,'TableS5_baselines',20,'TableS5_effects',80,'TableS6_baselines',20,'TableS6_effects',80,...
 'CI_policy',s.policy,'external_Python_required',true,'external_R_or_Excel_required',false,'full_precision_cell_checks','PASS');
fprintf('WORKBOOK_PASS: %s\n',destination);
end

function format_workbook_presentation(book,template,root)
python=getenv('FC_MODEL_PYTHON');
if isempty(python)
 python=fullfile(getenv('USERPROFILE'),'.cache','codex-runtimes','codex-primary-runtime','dependencies','python','python.exe');
 if ~isfile(python),python='python';end
end
helper=fullfile(root,'functions','figures_and_tables','format_results_workbook.py');assert(isfile(helper));
for value={python,helper,book,template},assert(~contains(value{1},'"')&&~contains(value{1},newline));end
[status,message]=system(sprintf('"%s" "%s" --workbook "%s" --template "%s"',python,helper,book,template));
assert(status==0,'FCWorkbook:Format','Python workbook presentation failed: %s',message);
fprintf('%s\n',message);
end

function parts=workbook_keep_sheets(folder,keep)
% Preserve selected worksheet XML and its original style resources.
wb=xml_document(fullfile(folder,'xl','workbook.xml'));rels=xml_document(fullfile(folder,'xl','_rels','workbook.xml.rels'));
types=xml_document(fullfile(folder,'[Content_Types].xml'));sheets=wb.SelectNodes('//*[local-name()="sheet"]');parts=cell(size(keep));
old_names=cell(sheets.Count,1);for k=0:sheets.Count-1,old_names{k+1}=char(sheets.Item(k).GetAttribute('name'));end
retained=find(ismember(old_names,keep));
for k=sheets.Count-1:-1:0
 node=sheets.Item(k);name=char(node.GetAttribute('name'));rid=char(node.GetAttribute('id','http://schemas.openxmlformats.org/officeDocument/2006/relationships'));
 rs=rels.SelectSingleNode(['//*[local-name()="Relationship" and @Id="' rid '"]']);target=strrep(char(rs.GetAttribute('Target')),'\','/');
 if startsWith(target,'/'),relative=target(2:end);else,relative=['xl/' target];end
 p=fullfile(folder,strrep(relative,'/',filesep));
 if ismember(name,keep),parts{strcmp(keep,name)}=p;
 else
  node.ParentNode.RemoveChild(node);rs.ParentNode.RemoveChild(rs);
  ct=types.SelectSingleNode(['//*[local-name()="Override" and @PartName="/' relative '"]']);if ~isempty(ct),ct.ParentNode.RemoveChild(ct);end
  if isfile(p),delete(p);end
 end
end
assert(all(~cellfun(@isempty,parts)));
% Print areas/titles are sheet-local defined names indexed by workbook order.
% Reindex retained names and remove names belonging to excluded modules.
defined=wb.SelectNodes('//*[local-name()="definedName"]');
for k=defined.Count-1:-1:0
 n=defined.Item(k);
 if n.HasAttribute('localSheetId')
  old_index=str2double(char(n.GetAttribute('localSheetId')))+1;new_index=find(retained==old_index);
  if isempty(new_index),n.ParentNode.RemoveChild(n);
  else,n.SetAttribute('localSheetId',sprintf('%d',new_index-1));end
 else
  % This release exports static tables and uses no workbook-level names.
  n.ParentNode.RemoveChild(n);
 end
end
% Reindex the active tab after removing unrelated historical modules.
views=wb.SelectNodes('//*[local-name()="workbookView"]');for k=0:views.Count-1,views.Item(k).SetAttribute('activeTab','0');end
wb.Save(fullfile(folder,'xl','workbook.xml'));rels.Save(fullfile(folder,'xl','_rels','workbook.xml.rels'));types.Save(fullfile(folder,'[Content_Types].xml'));
end

function d=xml_document(p)
NET.addAssembly('System.Xml');
d=System.Xml.XmlDocument;d.PreserveWhitespace=true;d.Load(p);
end

function zip_template_package(folder,destination)
NET.addAssembly('System.IO.Compression.FileSystem');
System.IO.Compression.ZipFile.CreateFromDirectory(folder,destination);
end

function s=java_free_stamp()
s=string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
end

function t=table_days_text(p,l,u)
% Reuse the approved previous S5 display rule, without changing precision.
if p==0&&l==0&&u==0,t='0';return;end
if max(abs([p l u]))<.1,t=['<0.1' char(8224)];return;end
t=sprintf('%s (%s, %s)',one_decimal_text(p),one_decimal_text(l),one_decimal_text(u));
end

function t=table_infections_text(p,l,u,baseline)
if baseline
 t=sprintf('%s (%s%s%s)',comma_integer(p),comma_integer(l),char(8211),comma_integer(u));
elseif p==0&&l==0&&u==0,t='0';
else,t=sprintf('%s%% (%s, %s)',one_decimal_text(p),one_decimal_text(l),one_decimal_text(u));end
end

function t=one_decimal_text(v)
v=round(v,1);if v==0,v=0;end;t=strrep(sprintf('%.1f',v),'-',char(8722));
end

function t=comma_integer(v)
t=regexprep(sprintf('%.0f',round(v)),'(?<=\d)(?=(\d{3})+$)',',');
end

function compare_workbook_cells(actual,expected)
assert(isequal(size(actual),size(expected)));
for k=1:numel(expected)
 if isnumeric(expected{k}),assert(isnumeric(actual{k})&&abs(actual{k}-expected{k})<=16*eps(max(1,abs(expected{k}))));
 else,assert(strcmp(string(actual{k}),string(expected{k})));end
end
end

