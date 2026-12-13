function varargout=fc_figure_support(action,varargin)
% Shared figure data, colours and reusable layouts. No model execution.
% Scientific data and existing interval estimates are read without resampling.
switch char(action)
 case 'fc_check_destination',[varargout{1:nargout}]=fc_check_destination(varargin{:});
 case 'fc_final_fig5_grids',[varargout{1:nargout}]=fc_final_fig5_grids(varargin{:});
 case 'fc_final_source_table',[varargout{1:nargout}]=fc_final_source_table(varargin{:});
 case 'fc_final_table',[varargout{1:nargout}]=fc_final_table(varargin{:});
 case 'fc_pathogen_colors',[varargout{1:nargout}]=fc_pathogen_colors(varargin{:});
 case 'fc_workbook_readcell',[varargout{1:nargout}]=fc_workbook_readcell(varargin{:});
 case 'fc_workbook_readtable',[varargout{1:nargout}]=fc_workbook_readtable(varargin{:});
 case 'fc_workbook_region',[varargout{1:nargout}]=fc_workbook_region(varargin{:});
 case 'fc_final_distribution_parameters',[varargout{1:nargout}]=fc_final_distribution_parameters(varargin{:});
 case 'up_plot_group',[varargout{1:nargout}]=up_plot_group(varargin{:});
 case 'plot_acs_capacity_facets',[varargout{1:nargout}]=plot_acs_capacity_facets(varargin{:});
 case 'fc_final_reference_axes',[varargout{1:nargout}]=fc_final_reference_axes(varargin{:});
 case 'fc_endpoint_probability_label',[varargout{1:nargout}]=fc_endpoint_probability_label(varargin{:});
 otherwise,error('FCFigure:Action','Unknown figure-support action.');
end
end

function fc_check_destination(destination,mat_file,check_all)
% Figure updates overwrite unique formal PNGs; scientific data are read-only.
validateattributes(destination,{'char','string'},{'nonempty'});
assert(isfile(mat_file),'The accepted master MAT is required.');
if ~isfolder(destination),mkdir(destination);end
if check_all,fc_final_table(mat_file,'Figure_Manifest');end
end

function a=fc_final_fig5_grids(mat_file,capacities)
% Default preserves the existing two-capacity supplementary figure interfaces.
if nargin<2,capacities=[283,736];end
assert(isrow(capacities)&&numel(unique(capacities))==numel(capacities));
B=fc_final_table(mat_file,'Fig5_Reduction');T=fc_final_table(mat_file,'Fig5_Probability');a.R=unique(B.basic_reproduction_number);a.P=unique(B.severe_case_proportion);a.H=capacities;
assert(numel(a.R)==10&&numel(a.P)==10&&all(ismember(capacities,unique(B.hospital_beds_per_100k))));
for j=1:numel(capacities)
 h=a.H(j);q=B(B.hospital_beds_per_100k==h,:);g=struct('beds',h,'reduction',nan(10),'lower',nan(10),'upper',nan(10),'probability',nan(10,10,2));
 assert(height(q)==100&&sum(T.hospital_beds_per_100k==h)==200);
 for k=1:height(q),ir=find(a.R==q.basic_reproduction_number(k));ip=find(a.P==q.severe_case_proportion(k));g.reduction(ip,ir)=q.reduction_pp(k);g.lower(ip,ir)=q.lower_pp(k);g.upper(ip,ir)=q.upper_pp(k);end
 for k=1:height(T)
  if T.hospital_beds_per_100k(k)~=h,continue,end
  ir=find(a.R==T.basic_reproduction_number(k));ip=find(a.P==T.severe_case_proportion(k));g.probability(ip,ir,1+round(2*T.acs_capacity_proportion(k)))=100*T.overload_probability(k);
 end
 assert(all(isfinite(g.reduction),'all')&&all(isfinite(g.probability),'all'));a.grids(j)=g;
end
end

function T=fc_final_source_table(mat_file,kind,varargin)
% In-memory compatibility layer for the existing graphics, sourced only from MAT.
switch kind
 case 'baseline_summary',T=fc_final_table(mat_file,'Fig3A');
 case 'representative_summary',T=fc_final_table(mat_file,'Fig4_Overload');
 case 'representative_benefits'
  T=fc_final_table(mat_file,'Fig4_Overload');T=T(T.acs_capacity_proportion>0,:);
  T.reduction_pp=T.overload_reduction_pp;T.lower_pp=T.overload_reduction_mc_ci_lower_pp;T.upper_pp=T.overload_reduction_mc_ci_upper_pp;
  if ismember('overload_reduction_mc_se_pp',T.Properties.VariableNames),T.mcse_pp=T.overload_reduction_mc_se_pp;end
  T.baseline_id=T.baseline_condition_id;
 case 'group_contributions'
  T=fc_final_table(mat_file,'Fig3_Contributions');T=T(T.hospital_beds_per_100k==varargin{1},:);
 case 'group_overall'
  T=fc_final_table(mat_file,'Fig3_Contributions');T=T(T.hospital_beds_per_100k==varargin{1}&T.from_step==0,:);
  T.initial_probability_percent=T.overall_initial_probability_percent;T.final_probability_percent=T.overall_final_probability_percent;
 case 'initialization_summary'
  A=fc_final_table(mat_file,'Sensitivity_Initial');B=fc_final_table(mat_file,'Sensitivity_Population');T=[A;B];[~,i]=unique(T.condition_id,'stable');T=T(i,:);
 case 'initialization_benefits'
  T=fc_final_source_table(mat_file,'initialization_summary');T=T(T.acs_ratio>0,:);T.reduction_pp=T.overload_reduction_pp;T.lower_pp=T.overload_reduction_mc_ci_lower_pp;T.upper_pp=T.overload_reduction_mc_ci_upper_pp;
 case 'final_fig3bc_daily'
  A=fc_final_table(mat_file,'Infection_Trajectories');B=fc_final_table(mat_file,'Occupancy_Trajectories');assert(isequal(A.condition_id,B.condition_id)&&isequal(A.day,B.day));
  T=table(A.condition_id,A.day,A.mean_cumulative_infections,B.mean_fraction_available_beds_occupied,A.daily_new_care_demand,A.daily_first_facility_admissions,...
   'VariableNames',{'condition_id','day','cumulative_infections','fraction_available_beds_occupied','daily_new_care_demand','daily_first_facility_admissions'});
 case 'timestep_summary',T=fc_final_table(mat_file,'Timestep_Validation');
 case 'timestep_benefits'
  A=fc_final_table(mat_file,'Timestep_Validation');A=A(A.acs_capacity_proportion==0,:);
  T=table(A.step_hours,A.combo,A.paired_reduction_probability,A.paired_reduction_mc_ci_lower,A.paired_reduction_mc_ci_upper,...
   'VariableNames',{'step_hours','combo','absolute_reduction','reduction_lower','reduction_upper'});
 case 'timestep_daily',T=fc_final_table(mat_file,'Timestep_Trajectories');
 otherwise,error('Unknown canonical source %s',kind);
end
new={'hospital_beds_per_100k','acs_capacity_proportion','population_size','n_simulations','overload_mc_ci_lower','overload_mc_ci_upper','overload_mc_se','cumulative_infections_ui_lower','cumulative_infections_ui_upper'};
old={'hospital_beds','acs_ratio','population','N','overload_lower','overload_upper','overload_mcse','infections_ui_lower','infections_ui_upper'};
for j=1:numel(new)
 if ismember(new{j},T.Properties.VariableNames)&&~ismember(old{j},T.Properties.VariableNames),ix=find(strcmp(T.Properties.VariableNames,new{j}));T.Properties.VariableNames{ix}=old{j};end
end
% Numerical-validation graphics use the original hospital_beds_per_100k column.
if startsWith(kind,'timestep_')&&ismember('hospital_beds',T.Properties.VariableNames),T.hospital_beds_per_100k=T.hospital_beds;end
if ismember('pathogen',T.Properties.VariableNames),T.pathogen(T.pathogen=="H1N1pdm09")="Flu";end
end

function T=fc_final_table(mat_file,sheet_name)
% Read a canonical, Excel-identical summary/plot table. No raw arrays are loaded.
persistent cached_file cached_stamp cached
v=dir(mat_file);assert(isscalar(v),'Master MAT does not exist.');stamp=[v.bytes,v.datenum];
if isempty(cached)||~strcmp(cached_file,mat_file)||~isequal(cached_stamp,stamp)
 info=whos('-file',mat_file);
 if ismember('plotting_data',{info.name})
  a=load(mat_file,'plotting_data');cached=a.plotting_data;
 elseif ismember('statistics',{info.name})
  a=load(mat_file,'statistics','package_metadata');
  assert(a.package_metadata.CI_processed,'Accepted local confidence intervals are required.');
  cached=current_release_plot_tables(a.statistics);
 else,error('FCFigure:MissingStatistics','No accepted plotting tables or current statistics in this MAT.');end
 cached_file=mat_file;cached_stamp=stamp;
end
assert(isfield(cached.tables,sheet_name),'Unknown table: %s',sheet_name);T=cached.tables.(sheet_name);
if strcmp(sheet_name,'Figure_Manifest')
 T.figure_file(T.figure_file=="Supp_Parameter_substitution.png")="FigS2_Parameter_substitution.png";
 T.figure_file(T.figure_file=="Supp_ACS_avoiding_overload.png")="FigS3_ACS_avoiding_overload.png";
end
end

function data=current_release_plot_tables(s)
% Presentation aliases only: every probability and CI comes from saved results.
T=s.representative_summary;B=s.representative_benefits;C=s.substitution_contributions;A=s.substitution_chain;
sets={T,B,C,A};
for j=1:4
 q=sets{j};for k=1:width(q),if iscell(q.(k))&&all(cellfun(@ischar,q.(k))),q.(k)=string(q.(k));end;end;sets{j}=q;
end
T=sets{1};B=sets{2};C=sets{3};A=sets{4};
T.hospital_beds_per_100k=T.hospital_beds;T.acs_capacity_proportion=T.acs_ratio;T.n_simulations=T.N;
T.population_size=repmat(100000,height(T),1);T.initial_exposed=repmat(20,height(T),1);
T.baseline_condition_id=strings(height(T),1);T.overload_reduction_pp=zeros(height(T),1);
T.overload_reduction_mc_ci_lower_pp=zeros(height(T),1);T.overload_reduction_mc_ci_upper_pp=zeros(height(T),1);
for j=1:height(T)
 b=T(T.pathogen==T.pathogen(j)&T.hospital_beds==T.hospital_beds(j)&T.acs_ratio==0,:);assert(height(b)==1);
 T.baseline_condition_id(j)=b.condition_id;
 if T.acs_ratio(j)>0
  z=B(B.condition_id==T.condition_id(j),:);assert(height(z)==1);
  T.overload_reduction_pp(j)=z.reduction_pp;T.overload_reduction_mc_ci_lower_pp(j)=z.lower_pp;T.overload_reduction_mc_ci_upper_pp(j)=z.upper_pp;
  assert(abs(T.overload_reduction_pp(j)-100*(b.overload_probability-T.overload_probability(j)))<1e-10);
 end
end
C.initial_probability_percent=nan(height(C),1);C.final_probability_percent=nan(height(C),1);
C.overall_initial_probability_percent=nan(height(C),1);C.overall_final_probability_percent=nan(height(C),1);
for j=1:height(C)
 chain=A(A.hospital_beds_per_100k==C.hospital_beds_per_100k(j)&A.comparison==C.comparison(j),:);
 b=chain(chain.step==0,:);e=chain(chain.step==3,:);
 from=chain(chain.condition_id==C.from_condition(j),:);to=chain(chain.condition_id==C.to_condition(j),:);
 assert(height(b)==1&&height(e)==1&&height(from)==1&&height(to)==1);
 C.initial_probability_percent(j)=from.probability_percent;C.final_probability_percent(j)=to.probability_percent;
 C.overall_initial_probability_percent(j)=b.probability_percent;C.overall_final_probability_percent(j)=e.probability_percent;
 assert(abs(C.change_pp(j)-(to.probability_percent-from.probability_percent))<1e-10);
end
data=struct;data.tables.Fig3A=T(T.acs_ratio==0,:);data.tables.Fig4_Overload=T;
data.tables.Fig3B=A;data.tables.Fig3_Contributions=C;
if isfield(s,'fig5_probability'),data.tables.Fig5_Probability=s.fig5_probability;data.tables.Fig5_Reduction=s.fig5_reduction;end
if isfield(s,'sensitivity'),data.tables.FigS5=s.sensitivity;end
end

function [colors,names]=fc_pathogen_colors()
% Canonical RGB values shared by Fig 3 and Fig 4, in formal pathogen order.
names=["H1N1pdm09","Ebola","SARS-CoV-2","SARS-CoV-1"];
colors=[.929,.694,.125;.494,.184,.556;0,.447,.741;.85,.325,.098];
end

function C=fc_workbook_readcell(book,logical_name)
% Preserve the historical table interface across the16-sheet compact workbook.
[sheet,range]=fc_workbook_region(book,logical_name);
if isempty(range),C=readcell(book,'Sheet',sheet,'UseExcel',false);
else,C=readcell(book,'Sheet',sheet,'Range',range,'UseExcel',false);end
end

function T=fc_workbook_readtable(book,logical_name)
% Read a canonical logical table without conflating separate analysis regions.
[sheet,range]=fc_workbook_region(book,logical_name);
if isempty(range),T=readtable(book,'Sheet',sheet,'VariableNamingRule','preserve','TextType','string');
else,T=readtable(book,'Sheet',sheet,'Range',range,'VariableNamingRule','preserve','TextType','string');end
end

function [sheet,range,region,compact]=fc_workbook_region(book,logical_name)
% Resolve canonical MAT table keys to bounded regions of either Excel layout.
% Never renames a MAT field or changes a scientific value.
persistent cached_book cached_stamp cached_names
info=dir(book);assert(isscalar(info),'FCWorkbook:File','Workbook missing.');stamp=[info.bytes,info.datenum];
if isempty(cached_book)||~strcmp(cached_book,char(book))||~isequal(cached_stamp,stamp)
 cached_book=char(book);cached_stamp=stamp;cached_names=string(sheetnames(book));
end
logical_name=char(logical_name);compact=any(cached_names=="Fig4_Results");sheet=logical_name;range='';region=struct;
if ~compact
 assert(any(cached_names==string(logical_name)),'FCWorkbook:Sheet','Legacy sheet not found: %s',logical_name);return
end
code=fileparts(fileparts(mfilename('fullpath')));layoutfile=fullfile(fileparts(code),'working','data','reproducibility','manifests','workbook_layout.json');
L=jsondecode(fileread(layoutfile));key=matlab.lang.makeValidName(logical_name);
assert(isfield(L.regions,key),'FCWorkbook:LogicalKey','Unknown canonical table key: %s',logical_name);
region=L.regions.(key);assert(strcmp(region.logical_name,logical_name));sheet=region.sheet;range=region.range;
assert(any(cached_names==string(sheet)),'FCWorkbook:PhysicalSheet','Mapped sheet missing: %s',sheet);
if ismember(logical_name,{'Index','README'}),range='';end
end

function T=fc_final_distribution_parameters(profiles)
% Deterministic nominal distribution metadata, no draws or parameter changes.
rows=cell(0,13);
for v=1:4
 p=profiles{v};
 for j=1:numel(p.param_names)
  mode=p.baseline(j);L=p.lower(j);U=p.upper(j);kind=string(p.distribution{j});alpha=NaN;beta=NaN;mu=NaN;sigma=NaN;lambda=NaN;
  if strcmpi(kind,'PERT')&&isfinite(L)&&isfinite(U)&&U>L
   lambda=4;alpha=1+lambda*(mode-L)/(U-L);beta=1+lambda*(U-mode)/(U-L);
  elseif strcmpi(kind,'Beta')
   sigma0=(U-L)/3.92;scale=mode*(1-mode)/sigma0^2-1;alpha=mode*scale;beta=(1-mode)*scale;
  elseif strcmpi(kind,'Lognormal')&&isfinite(L)&&isfinite(U)
   sigma=(log(U)-log(L))/3.92;mu=log(mode)-.5*sigma^2;
  end
  rows(end+1,:)={string(p.name),string(p.param_names{j}),kind,mode,L,U,lambda,alpha,beta,mu,sigma,string(p.source{j}),string(p.note{j})}; %#ok<AGROW>
 end
end
T=cell2table(rows,'VariableNames',{'pathogen','parameter','distribution','baseline_or_mean_or_mode','lower_input','upper_input','PERT_lambda','beta_alpha','beta_beta','lognormal_mu','lognormal_sigma','source','formula_or_note'});
T.Properties.Description='Exact nominal distribution parameters calculated from frozen input metadata. Lower/upper are hard supports for PERT/Uniform, uncertainty anchors for Beta/Lognormal, not universal truncation bounds. Joint clinical validity constraints affect accepted draws; frozen samples are authoritative.';
end

function up_plot_group(mat_file,root,mode)
% Local graphics from accepted full-sample statistics. Three category NET changes.
font='Times New Roman';C=[81,134,178;198,117,56;57,143,128]/255;
if strcmp(mode,'main')
 heading_size=19.9962;axis_label_size=17.6176;tick_size=16.696064;legend_size=16.696064;
 old=fc_final_reference_axes(mat_file);cl0=onCleanup(@()close(old));
 % Shorter canvas; compensate bar height in draw_main, never resize the PNG.
 height_scale=.89*.93; % Selected compact height.
 main_height=21*(8.7-.3)/(8.05-.3)*height_scale;
 legend_row_cm=.80*1.15;
 panel_gap=.115*.85;plot_width=.982-.060-panel_gap;
 width_a=plot_width*(.372/.807);width_b=plot_width-width_a;
 pos_a=[.060,.12,width_a,.75];pos_b=[.060+width_a+panel_gap,.12,width_b,.75];
 f=figure('Visible','off','Color','white','Units','centimeters','Position',[2,2,44,main_height]);cl=onCleanup(@()close(f));
 a=copyobj(findobj(old,'Tag','PanelA'),f);panel_a=a;a.Position=pos_a;hold(a,'on');
 set(a,'FontName',font,'FontSize',tick_size,'FontWeight','normal');
 ylabel(a,'Overload probability (%)','FontName',font,'FontSize',axis_label_size,'FontWeight','normal');
 xlabel(a,'Traditional hospital capacity (beds/100,000 population)','FontName',font,'FontSize',axis_label_size,'FontWeight','normal');
 title(a,'A. Hospital overload probability','FontName',font,'FontSize',heading_size,'FontWeight','bold');
 a.Title.Units='normalized';a.Title.Position=[0,1.075,0];a.Title.HorizontalAlignment='left';
 % Highlight the measured 57-bed slice without changing any plotted values.
 % 1.7 times the previous width, centered at 57 and well clear of 140.
 limits=a.YLim;band=patch(a,[26.06,87.94,87.94,26.06],[limits(1),limits(1),limits(2),limits(2)],...
  [.76,.76,.76],'FaceAlpha',.16,'EdgeColor','none','HandleVisibility','off');
 uistack(band,'bottom');
 points=findall(a,'Type','errorbar');
 for j=1:numel(points)
  ix=find(points(j).XData==57);assert(isscalar(ix));
  errorbar(a,57,points(j).YData(ix),points(j).YNegativeDelta(ix),points(j).YPositiveDelta(ix),...
   'o','Color',points(j).Color,'MarkerSize',6,'CapSize',8,...
   'MarkerFaceColor','white','LineWidth',points(j).LineWidth,'HandleVisibility','off');
 end
 pc=fc_pathogen_colors();
 n=["Low transmissibility, low severity (H1N1pdm09)","Low transmissibility, high severity (Ebola)","High transmissibility, low severity (SARS-CoV-2)","High transmissibility, high severity (SARS-CoV-1)"];
 draw_a_legend(a,n,pc,font,legend_size,legend_row_cm);
 a=axes(f,'Position',pos_b);draw_main(a,mat_file,57,C,font,height_scale,legend_row_cm);
 set(a,'FontName',font,'FontSize',tick_size,'FontWeight','normal');
 xlabel(a,'Overload probability (%)','FontName',font,'FontSize',axis_label_size,'FontWeight','normal');
 title(a,'B. Influence of pathogen characteristics','FontName',font,'FontSize',heading_size,'FontWeight','bold');a.Title.Units='normalized';a.Title.Position=[0,1.075,0];a.Title.HorizontalAlignment='left';
 text(a,0,1.02,'Sequential parameter substitution at 57 beds per 100,000 population','Units','normalized','FontName',font,'FontSize',13.7984,'VerticalAlignment','bottom','Clipping','off');
 drawnow;
 panel_a.XLabel.Units='normalized';panel_a.XLabel.Position=[.5,-.070,0];
 a.XLabel.Units='normalized';a.XLabel.Position=[.5,-.070,0];
 verify_legend_spacing(panel_a,a,legend_row_cm);
 file='Fig3_Overload_probability.png';sz=[44,main_height];
else
 sz=[48,33*1.25*1.20*.90];f=figure('Visible','off','Color','white','Units','centimeters','Position',[2,2,sz]);cl=onCleanup(@()close(f));H=[140,283,446,736];
 % Keep bottom legend, shared label and title clearances in physical units;
 % distribute all added canvas height to the two rows of data axes.
 panel_height=(33*.29+(sz(2)-33)/2)/sz(2);
 lower_bottom=(33*.245)/sz(2);row_gap=(33*(.625-.245-.29))/sz(2);
 upper_bottom=lower_bottom+panel_height+row_gap;
 pos=[.130,upper_bottom,.365,panel_height;.615,upper_bottom,.365,panel_height;...
 .130,lower_bottom,.365,panel_height;.615,lower_bottom,.365,panel_height];
 labels={'Low-middle hospital bed capacity','Moderate hospital bed capacity','Moderate-high hospital bed capacity','High hospital bed capacity'};
 for j=1:4
  a=axes(f,'Position',pos(j,:));draw_main(a,mat_file,H(j),C,font,1,.92,false);
  xlabel(a,'');if j<=2,a.XTickLabel=[];end
  title(a,sprintf('%c. %s','A'+j-1,labels{j}),'FontName',font,'FontSize',19.9962*1.10,'FontWeight','bold');
  a.Title.Units='centimeters';a.Title.HorizontalAlignment='left';a.Title.VerticalAlignment='bottom';
  sub=text(a,0,pos(j,4)*sz(2)+.16,sprintf('%d beds per 100,000 population',H(j)),...
   'Units','centimeters','FontName',font,'FontSize',19.9962*.825,'FontWeight','normal',...
   'HorizontalAlignment','left','VerticalAlignment','bottom','Clipping','off','Interpreter','none');
  probe=text(a,0,0,labels{j},'Units','centimeters','FontName',font,'FontSize',19.9962*1.10,'FontWeight','bold','Visible','off');
  drawnow;indent=a.Title.Extent(3)-probe.Extent(3);delete(probe);sub.Position(1)=indent;
  se=sub.Extent;sub.Position(2)=sub.Position(2)+pos(j,4)*sz(2)+.16-se(2);
  se=sub.Extent;te=a.Title.Extent;a.Title.Position=[0,a.Title.Position(2)+se(2)+se(4)+.10-te(2),0];
  drawnow;top=pos(j,2)*sz(2)+a.Title.Extent(2)+a.Title.Extent(4);
  if j>2,assert(pos(1,2)*sz(2)-top>=a.Title.Extent(4));else,assert(top<sz(2)-.2);end
 end
 annotation(f,'textbox',[0,(33*.183)/sz(2),1,(33*.03)/sz(2)],'String','Overload probability (%)',...
  'FontName',font,'FontSize',17.6176*1.10,'FontWeight','normal','LineStyle','none','HorizontalAlignment','center','Margin',0);
 file='FigS2_Parameter_substitution.png';shared_process_legend(f,C,font);

end
drawnow;set(f,'PaperUnits','centimeters','PaperPosition',[0,0,sz],'PaperSize',sz,'InvertHardcopy','off');print(f,fullfile(root,file),'-dpng','-r300');
end
function draw_a_legend(a,names,colors,font,font_size,row_cm)
% Manual legend: positions are derived from physical centimetres, not Y units.
f=ancestor(a,'figure');height_cm=f.Position(4)*a.Position(4);width_cm=f.Position(3)*a.Position(3);
dy=diff(a.YLim);dx=diff(a.XLim);step=row_cm/height_cm*dy;
texts=gobjects(4,1);
for j=1:4
 texts(j)=text(a,0,0,names(j),'FontName',font,'FontSize',font_size,...
  'Interpreter','none','VerticalAlignment','middle','Tag','Fig3LegendA');
end
drawnow;max_width=0;
for j=1:4,b=texts(j).Extent;max_width=max(max_width,b(3));end
right_cm=.428*f.Position(3);left_cm=a.Position(1)*f.Position(3);
text_x=a.XLim(1)+(right_cm-left_cm)/width_cm*dx-max_width;
token_dx=(26/72*2.54)/width_cm*dx;gap_dx=.20/width_cm*dx;
for j=1:4
 y=a.YLim(1)+.57*dy+(2.5-j)*step;
 texts(j).Position=[text_x,y,0];
 plot(a,[text_x-gap_dx-token_dx,text_x-gap_dx],[y,y],...
  'Color',colors(j,:),'LineWidth',2.2,'HandleVisibility','off');
end
end
function verify_legend_spacing(a,b,row_cm)
drawnow;
for axes_handle=[a,b]
 if axes_handle==a,tag='Fig3LegendA';else,tag='Fig3LegendB';end
 t=findall(axes_handle,'Type','text','Tag',tag);ys=arrayfun(@(x)x.Position(2),t);
 f=ancestor(axes_handle,'figure');height_cm=f.Position(4)*axes_handle.Position(4);
 measured=diff(sort(ys))*height_cm/diff(axes_handle.YLim);
 assert(all(abs(measured-row_cm)<1e-8),'Legend row spacings differ in physical units.');
end
fprintf('Both Fig 3 legends: %.2f cm centre-to-centre row spacing.\n',row_cm);
end
function draw_main(a,mat_file,h,C,font,height_scale,legend_row_cm,internal_legend)
if nargin<8,internal_legend=true;end
% Shared main/Appendix waterfall renderer; statistics are read unchanged.
label_x=-5.2;
G=fc_final_source_table(mat_file,'group_contributions',h);
O=fc_final_source_table(mat_file,'group_overall',h);hold(a,'on');
set(a,'XLim',[-4,114],'XTick',0:20:100,'YLim',[.3,8.7],'YDir','reverse','YTick',[],...
 'FontName',font,'FontSize',16.696064,'LineWidth',1,'Box','off','TickDir','out',...
 'XGrid','on','YGrid','off','XMinorGrid','off','YMinorGrid','off','GridColor',[.88,.88,.88],'GridAlpha',.65);
if ~internal_legend,a.XLim=[-12,114];a.YLim=[.3,6.7];label_x=-15.2;a.FontSize=16.696064*1.10;end
endpoint_queue=struct('x',{},'y',{},'role',{});
for pair=1:6
 z=sortrows(G(G.comparison==pair,:),'from_step');o=O(O.comparison==pair,:);
 assert(height(z)==3&&height(o)==1);
 values=[o.initial_probability_percent;z.final_probability_percent];
 assert(abs(sum(z.change_pp)-(values(end)-values(1)))<1e-9);
 ys=pair+[-.27,0,.27];half=.098/height_scale;
 if ~internal_legend
  fig=ancestor(a,'figure');physical_axes_height=fig.Position(4)*a.Position(4);
  % Preserve the selected 0.37953-cm bar thickness while opening row gaps.
  bar_height=2*.098*1.295*(33*.29)/6.4;
  half=bar_height/2/physical_axes_height*6.4;
  offset=.60/physical_axes_height*6.4;
  ys=pair+[-offset,0,offset];
 end % Preserve physical bar thickness and label clearance.
 for g=1:3
  x=values(g);next=values(g+1);assert(abs(next-x-z.change_pp(g))<1e-9);
  if x~=next
   patch(a,[x,next,next,x],[ys(g)-half,ys(g)-half,ys(g)+half,ys(g)+half],C(g,:),'EdgeColor','none');
  end % A zero contribution has no invented rectangle length.
  if g<3,plot(a,[next,next],[ys(g)+half,ys(g+1)-half],'Color',[.50,.50,.50],'LineWidth',.8);end
  if x==next
   % Keep the zero-length state legible without inventing any horizontal effect.
   plot(a,[x,x],[ys(g)-half,ys(g)+half],'Color',[.50,.50,.50],'LineWidth',.8);
  end
 end
 plot(a,values(1),ys(1),'o','MarkerSize',6,'MarkerEdgeColor',[.15,.15,.15],'MarkerFaceColor','white','LineWidth',1.1,'Clipping','off');
 plot(a,values(end),ys(end),'o','MarkerSize',6,'MarkerEdgeColor',[.15,.15,.15],'MarkerFaceColor',[.15,.15,.15],'LineWidth',1.1,'Clipping','off');
 probability_font=13.95856;comparison_font=15.85584;
 if ~internal_legend,probability_font=probability_font*1.10;comparison_font=comparison_font*1.10;end
 endpoint_queue(end+1)=struct('x',values(1),'y',ys(1),'role','start');
 endpoint_queue(end+1)=struct('x',values(end),'y',ys(end),'role','end');
 text(a,label_x,pair,{char(o.source),[char(8594),' ',char(o.target)]},...
  'FontName',font,'FontSize',comparison_font,'HorizontalAlignment','right','VerticalAlignment','middle','Clipping','off','Interpreter','none','Tag','PathogenComparison');
end
for j=1:numel(endpoint_queue)
 q=endpoint_queue(j);fc_endpoint_probability_label(a,q.x,q.y,q.role,font,probability_font);
end
xlabel(a,'Overload probability (%)','FontName',font,'FontSize',17.6176);
if ~internal_legend,a.YLim=[.3,6.7];return;end
names={'Transmission characteristics ({\it R}_{0}, 1/{\it\delta}, {\it k})',...
 'Disease severity and clinical course ({\it p}_{\it s}, 1/{\it\tau}_{\it m}, 1/{\it\tau}_{\it p}, 1/{\it\tau}_{\it h})',...
 'Healthcare-seeking characteristics ({\it p}_{\it a}, 1/{\it\phi}_{\it H})'};
f=ancestor(a,'figure');legend_step=legend_row_cm/(f.Position(4)*a.Position(4))*diff(a.YLim);
legend_first_y=8.15-4*legend_step;
for g=1:3
 y=legend_first_y+g*legend_step;
 patch(a,[3,7,7,3],[y-.075,y-.075,y+.075,y+.075],C(g,:),'EdgeColor','none');
 text(a,8.5,y,names{g},'FontName',font,'FontSize',16.696064,'VerticalAlignment','middle','Interpreter','tex','Tag','Fig3LegendB');
end
marker_names={'Before substitution','After all substitutions'};
for j=1:2
 y=legend_first_y+(j-1)*4*legend_step;face='white';if j==2,face=[.15,.15,.15];end
 plot(a,5,y,'o','MarkerSize',6,'MarkerEdgeColor',[.15,.15,.15],...
  'MarkerFaceColor',face,'LineWidth',1.1);
 text(a,8.5,y,marker_names{j},'FontName',font,'FontSize',16.696064,...
  'VerticalAlignment','middle','Interpreter','none','Tag','Fig3LegendB');
end
end
function shared_process_legend(f,C,font)
% Three unequal-width columns; center the entire measured legend as a block.
width=f.Position(3);height=4.3;bottom=.70;
a=axes(f,'Units','centimeters','Position',[0,bottom,width,height],'Visible','off');hold(a,'on');xlim(a,[0,width]);ylim(a,[0,height]);
names={'Before substitution', ...
 'Transmission characteristics ({\it R}_{0}, 1/{\it\delta}, {\it k})', ...
 'Disease severity and clinical course ({\it p}_{\it s}, 1/{\it\tau}_{\it m}, 1/{\it\tau}_{\it p}, 1/{\it\tau}_{\it h})', ...
 'Healthcare-seeking characteristics ({\it p}_{\it a}, 1/{\it\phi}_{\it H})', ...
 'After all substitutions'};
legend_font=16.696064*1.10*1.125;step=1.20;center=height/2;
t=gobjects(5,1);ys=[center,center+step,center,center-step,center];
for j=1:5
 t(j)=text(a,0,ys(j),names{j},'FontName',font,'FontSize',legend_font,'Interpreter','tex','VerticalAlignment','middle');
end
drawnow;e=vertcat(t.Extent);token_width=.75;gap=.32;column_gap=1.40;
text_widths=[e(1,3),max(e(2:4,3)),e(5,3)];
column_widths=token_width+gap+text_widths;
block_width=sum(column_widths)+2*column_gap;
assert(block_width<width-.8,'Three-column legend exceeds canvas width.');
left=(width-block_width)/2;
column_left=[left,left+column_widths(1)+column_gap,left+column_widths(1)+column_gap+column_widths(2)+column_gap];
for j=1:5
 col=2;if j==1,col=1;elseif j==5,col=3;end
 x=column_left(col);y=ys(j);t(j).Position(1)=x+token_width+gap;
 if j==1 || j==5
  face='white';if j==5,face=[.15,.15,.15];end
  plot(a,x+token_width/2,y,'o','MarkerSize',7,'MarkerEdgeColor',[.15,.15,.15],'MarkerFaceColor',face,'LineWidth',1.1);
 else
  patch(a,x+[0,token_width,token_width,0],y+[-.16,-.16,.16,.16],C(j-1,:),'EdgeColor','none');
 end
end
drawnow;e=vertcat(t.Extent);
assert(abs((left+max(e(:,1)+e(:,3)))/2-width/2)<1e-6);
assert(all(e(:,2)>0)&all(e(:,2)+e(:,4)<height));
for j=1:5
 for k=j+1:5
  overlap=e(j,1)<e(k,1)+e(k,3)&&e(j,1)+e(j,3)>e(k,1)&&e(j,2)<e(k,2)+e(k,4)&&e(j,2)+e(j,4)>e(k,2);
  assert(~overlap,'Shared legend text overlaps.');
 end
end
fprintf('APPENDIX_LEGEND_3_COLUMNS: font %.6f pt; middle row spacing %.2f cm; centered block width %.6f cm.\n',legend_font,step,block_width);
end

function plot_acs_capacity_facets(mat_file,output_folder,output_name,metric)
% Accepted MAT data only; selected capacity-faceted layout shared by all entries.
assert(ismember(metric,{'reduction','avoiding'}));
T=fc_final_source_table(mat_file,'representative_summary');
B=fc_final_source_table(mat_file,'representative_benefits');
source_names=["Flu","Ebola","SARS-CoV-2","SARS-CoV-1"];
names=["H1N1pdm09","Ebola","SARS-CoV-2","SARS-CoV-1"];
beds=[57,140,283,446,736];ratios=sort(unique(T.acs_ratio));
assert(numel(ratios)==14&&ratios(1)==0&&ratios(end)==.5&&height(B)==260);
D=nan(4,5,14);
for p=1:4
 for h=1:5
  t=sortrows(T(T.pathogen==source_names(p)&T.hospital_beds==beds(h),:),'acs_ratio');
  b=sortrows(B(B.pathogen==source_names(p)&B.hospital_beds==beds(h),:),'acs_ratio');
  assert(height(t)==14&&height(b)==13&&isequal(t.acs_ratio,ratios)&&isequal(b.acs_ratio,ratios(2:end)));
  % The no-ACS state is the saved baseline compared with itself, not a new run.
  D(p,h,1)=100*(t.overload_probability(1)-t.overload_probability(1));
  D(p,h,2:end)=reshape(b.reduction_pp,1,1,13);
  if strcmp(metric,'avoiding')
   assert(all(t.overload_probability>=0 & t.overload_probability<=1));
   D(p,h,:)=reshape(100*(1-t.overload_probability),1,1,14);
  end
  assert(all(abs(100*(t.overload_probability(1)-t.overload_probability(2:end))-b.reduction_pp)<1e-10));
 end
end
assert(all(isfinite(D),'all'));
style=struct('font','Times New Roman','tick',16.696064,'label',17.6176*1.175,...
 'heading',19.9962,'line',1.8*1.25,'halo',2.8,'alpha',.15);
colors=fc_pathogen_colors();
xlimits=[min(-1,min(D,[],'all')-.6),10*ceil((max(D,[],'all')+1)/10)];

if strcmp(metric,'avoiding')
 xlimits=[-2,102];xticks=0:20:100;xlabel_text='Probability of avoiding hospital overload (%)';
else
 xticks=0:10:xlimits(2);xlabel_text='Reduction in overload probability (percentage points)';
end
capacity_names={'Low hospital bed capacity','Low-middle hospital bed capacity','Moderate hospital bed capacity','Moderate-high hospital bed capacity','High hospital bed capacity'};
base_height=28.5*.85;height_factor=1;
if strcmp(metric,'avoiding'),height_factor=1.10;end
sz=[44,base_height*height_factor];f=figure('Visible','off','Color','white','Units','centimeters','Position',[2,2,sz]);guard=onCleanup(@()close(f));
% Re-layout in MATLAB, not image resampling; all five axes retain equal size.
% Reserve physical space for two-level headings without shrinking fonts.
% For S3 only, allocate all extra height to the plots, keeping physical
% margins, heading clearance and row-gap distances unchanged.
physical_scale=base_height/sz(2);
lower_bottom=.104*physical_scale;top_edge=1-.090*physical_scale;
row_gap=((.561-(.104+.39))*1.4+.030)*physical_scale;
axes_height=(top_edge-lower_bottom-row_gap)/2;
upper_bottom=lower_bottom+axes_height+row_gap;
pos=[.060,upper_bottom,.289,axes_height;.369,upper_bottom,.289,axes_height;...
 .678,upper_bottom,.289,axes_height;.060,lower_bottom,.289,axes_height;.369,lower_bottom,.289,axes_height];
ax=gobjects(5,1);subtitles=gobjects(5,1);
for h=1:5
 a=axes(f,'Position',pos(h,:));ax(h)=a;hold(a,'on');
 for p=1:4
  x=squeeze(D(p,h,:));y=100*ratios;
  fill(a,[x;flipud(x)],[zeros(size(y));flipud(y)],colors(p,:),...
   'FaceAlpha',.15,'EdgeColor','none','HandleVisibility','off');
 end
 xline(a,0,'--','Color',[.65,.65,.65],'LineWidth',.8,'HandleVisibility','off');
 % Draw all white underlays before any colored line, so no halo can erase
 % another pathogen's colored curve at crossings or near zero effect.
 underlays=gobjects(4,1);strokes=gobjects(4,1);
 for p=1:4
  underlays(p)=plot(a,squeeze(D(p,h,:)),100*ratios,'-','Color','white',...
   'LineWidth',style.halo,'HandleVisibility','off');
 end
 for p=1:4
  strokes(p)=plot(a,squeeze(D(p,h,:)),100*ratios,'-','Color',colors(p,:),...
   'LineWidth',style.line,'Marker','none');
 end
 children=allchild(a); % Include HandleVisibility='off' white underlays.
 assert(min(find(ismember(children,underlays)))>max(find(ismember(children,strokes))),...
  'White underlays must remain below every colored curve.');
 for p=1:4
  assert(isequal(underlays(p).XData,strokes(p).XData)&&isequal(underlays(p).YData,strokes(p).YData));
 end
 set(a,'FontName',style.font,'FontSize',style.tick,'LineWidth',1,'Box','off','TickDir','out',...
  'XGrid','off','YGrid','on','XMinorGrid','off','YMinorGrid','off','GridColor',[.90,.90,.90],'GridAlpha',.5,...
  'XLim',xlimits,'XTick',xticks,'YLim',[0,51.5],'YTick',0:10:50);
 if h<=2,a.XTickLabel=[];end
 if ~ismember(h,[1,4]),a.YTickLabel=[];end
 subtitles(h)=text(a,0,axes_height*sz(2)+.16,sprintf('%g beds per 100,000 population',beds(h)),...
  'Units','centimeters','FontName',style.font,'FontSize',style.heading*.825,'FontWeight','normal',...
  'Interpreter','none','HorizontalAlignment','left','VerticalAlignment','bottom','Clipping','off');
 t=title(a,sprintf('%c. %s','A'+h-1,capacity_names{h}),...
  'FontName',style.font,'FontSize',style.heading,'FontWeight','bold','Interpreter','none');
 t.Units='centimeters';t.HorizontalAlignment='left';t.VerticalAlignment='bottom';
 % Measure the actual numbered-prefix advance in the same bold title font.
 body_probe=text(a,0,0,capacity_names{h},'Units','centimeters',...
  'FontName',style.font,'FontSize',style.heading,'FontWeight','bold',...
  'Interpreter','none','Visible','off');
 drawnow;
 indent=t.Extent(3)-body_probe.Extent(3);delete(body_probe);
 assert(indent>0);subtitles(h).Position(1)=indent;
 fprintf('PANEL_%c_SUBTITLE_INDENT_CM %.6f\n','A'+h-1,indent);
 se=subtitles(h).Extent;
 subtitles(h).Position(2)=subtitles(h).Position(2)+axes_height*sz(2)+.16-se(2);
 se=subtitles(h).Extent;te=t.Extent;
 t.Position=[0,t.Position(2)+(se(2)+se(4)+.10)-te(2),0];
 drawnow;
 assert(abs((t.Extent(2)-(se(2)+se(4)))-.10)<1e-6);
 assert(pos(h,2)*sz(2)+t.Extent(2)+t.Extent(4)<sz(2)-.2,'Heading exceeds canvas.');
end
% Measure actual text extents in centimetres, then place the legend as a
% single block. The two-line text objects preserve their native line spacing.
legend_pos=[.678,.104,.289,.3766];
if strcmp(metric,'avoiding')
 legend_pos(4)=.3766*physical_scale;
 legend_pos(2)=lower_bottom+(axes_height-legend_pos(4))/2;
end
a=axes(f,'Position',legend_pos,'Visible','off');hold(a,'on');
xlim(a,[0,1]);ylim(a,[0,1]);
legend_width=sz(1)*legend_pos(3);legend_height=sz(2)*legend_pos(4);
probe=text(a,0,0,'Low transmissibility, low severity','Units','centimeters',...
 'FontName',style.font,'FontSize',style.tick,'Interpreter','none','Visible','off');
head=text(a,.04*legend_width,0,'Representative PHEIC-level pathogens','Units','centimeters',...
 'FontName',style.font,'FontSize',style.heading,'FontWeight','bold','Interpreter','none','VerticalAlignment','bottom');
classes={'Low transmissibility, low severity','Low transmissibility, high severity',...
 'High transmissibility, low severity','High transmissibility, high severity'};
entries=gobjects(4,1);
for p=1:4
 entries(p)=text(a,.20*legend_width,0,{classes{p},['(',char(names(p)),')']},'Units','centimeters',...
  'FontName',style.font,'FontSize',style.tick,'VerticalAlignment','bottom','Interpreter','none');
end
drawnow;
assert(abs(probe.Extent(4)-.661458)<.02,'Font metrics changed; recalibrate PNG glyph spacing.');delete(probe);
header_extent=head.Extent;entry_extents=vertcat(entries.Extent);
% PNG-verified Times New Roman metrics at the fixed 300-dpi export:
% single-line ink height 64 px; Extent-based gaps contain another ~14 px
% of font padding. Account for that padding rather than counting it as air.
body_height=64/300*2.54;
font_gap_padding=.12;
header_gap=body_height-font_gap_padding;
group_gap=.8*body_height-font_gap_padding;
block_height=header_extent(4)+header_gap+sum(entry_extents(:,4))+3*group_gap;
assert(block_height<legend_height,'Legend does not fit at the retained font sizes.');
ink_center_offset=8/300*2.54;
cursor=(legend_height+block_height)/2+ink_center_offset;
head.Position(2)=cursor-header_extent(4)-(header_extent(2)-head.Position(2));
cursor=cursor-header_extent(4)-header_gap;
for p=1:4
 bottom=cursor-entry_extents(p,4);
 entries(p).Position(2)=bottom-(entry_extents(p,2)-entries(p).Position(2));
 y=(bottom+entry_extents(p,4)/2)/legend_height;
 plot(a,[.04,.16],[y,y],'Color',colors(p,:),'LineWidth',style.line);
 cursor=bottom-group_gap;
end
drawnow;
e=vertcat(entries.Extent);he=head.Extent;
measured_header=he(2)-(e(1,2)+e(1,4));
measured_groups=e(1:3,2)-(e(2:4,2)+e(2:4,4));
assert(abs(measured_header+font_gap_padding-body_height)<1e-6);
assert(all(abs(measured_groups+font_gap_padding-.8*body_height)<1e-6));
assert(abs((he(2)+he(4)+e(4,2))/2-ink_center_offset-legend_height/2)<1e-6);
fprintf('LEGEND_TEXT_CM body=%.6f; header_clear=%.6f; group_clear=%s; block_height=%.6f\n',...
 body_height,measured_header,mat2str(measured_groups',6),block_height);
% Validate lower-title upper edges against the top row's actual axes baseline.
for j=4:5
 ax(j).Title.Units='centimeters';ext=ax(j).Title.Extent;
 title_height=ext(4);
 title_top=pos(j,2)*sz(2)+ext(2)+ext(4);
 clear=upper_bottom*sz(2)-title_top;
 assert(clear>=title_height,'Insufficient clear space above lower-row title.');
 fprintf('PANEL_%c_TITLE_CM height=%.6f; clear_above=%.6f\n','A'+j-1,title_height,clear);
end
annotation(f,'textbox',[0,.016*physical_scale,1,.045*physical_scale],'String',xlabel_text,...
 'FontName',style.font,'FontSize',style.label,'FontWeight','normal','LineStyle','none','HorizontalAlignment','center','Margin',0);
a=axes(f,'Position',[.005,lower_bottom,.025,top_edge-lower_bottom],'Visible','off');
text(a,.5,.5,'Alternate care site capacity (% of traditional hospital capacity)',...
 'Units','normalized','Rotation',90,'FontName',style.font,'FontSize',style.label,'FontWeight','normal',...
 'HorizontalAlignment','center','VerticalAlignment','middle','Clipping','off');
drawnow;set(f,'PaperUnits','centimeters','PaperPosition',[0,0,sz],'PaperSize',sz,'InvertHardcopy','off');
print(f,fullfile(output_folder,output_name),'-dpng','-r300');
fprintf('ACS_CAPACITY_FACETS %s: 280 states; 14 ACS levels; range %.12g to %.12g.\n',metric,min(D,[],'all'),max(D,[],'all'));
if strcmp(metric,'avoiding'),fprintf('Baseline complements (pathogens x capacities):\n');disp(D(:,:,1));end
end

function f=fc_final_reference_axes(mat_file,height_cm)
data=struct;data.A=fc_final_source_table(mat_file,'baseline_summary');
info=whos('-file',mat_file);
if ismember('statistics',{info.name})
 % The maintained Fig3 copies only Panel A. Do not require obsolete trajectory panels.
 if nargin<2,height_cm=26;end
 f=figure('Visible','off','Color','white','Units','centimeters','Position',[2 2 30 height_cm]);
 ax=axes(f,'Units','normalized','Position',[.080 .608 .415 .310],'Tag','PanelA');hold(ax,'on');
 colors=fc_pathogen_colors();names=["Flu","Ebola","SARS-CoV-2","SARS-CoV-1"];beds=[57;140;283;446;736];
 for j=1:4
  z=sortrows(data.A(data.A.pathogen==names(j),:),'hospital_beds');assert(isequal(z.hospital_beds,beds));
  p=100*z.overload_probability;errorbar(ax,beds,p,p-100*z.overload_lower,100*z.overload_upper-p,...
   '-o','Color',colors(j,:),'LineWidth',1.25,'MarkerSize',4,'MarkerFaceColor','none','CapSize',5);
 end
 set(ax,'XLim',[20 775],'XTick',beds,'YLim',[-3 104],'YTick',0:20:100,...
  'FontName','Times New Roman','FontSize',11.2,'LineWidth',1,'Box','off','TickDir','out',...
  'XGrid','off','YGrid','on','GridColor',[.85 .85 .85],'GridAlpha',.70,'GridLineStyle','-');
 return
end
data.daily=fc_final_source_table(mat_file,'final_fig3bc_daily');data.reference_ids=["b_0001","b_0002","m_0009","m_0001"];
% Graphics layer only: accepts tables, returns a figure, performs no file I/O.
% The identical layout is used for illustrative and formal progressive data.
if nargin<2,height_cm=26;end
validateattributes(height_cm,{'numeric'},{'real','finite','scalar','positive'});
font='Times New Roman';tick=11.2;label=13;heading=13.5;lw=1.25;
colors=fc_pathogen_colors();
waterfall_colors=[.929,.694,.125;.494,.184,.556;0,.447,.741;.68,.70,.73];
names=["Flu","Ebola","SARS-CoV-2","SARS-CoV-1"];
legend_names=["H1N1pdm09","Ebola","SARS-CoV-2","SARS-CoV-1"];
classification_names=["Low transmissibility, low severity (H1N1pdm09)",...
 "Low transmissibility, high severity (Ebola)",...
 "High transmissibility, low severity (SARS-CoV-2)",...
 "High transmissibility, high severity (SARS-CoV-1)"];
bed=[57;140;283;446;736];
f=figure('Visible','off','Color','white','Units','centimeters','Position',[2,2,30,height_cm],...
 'Name','Fig 3','NumberTitle','off');
positions=[.080,.608,.415,.310;.555,.608,.415,.310;.080,.194,.415,.310;.555,.194,.415,.310];
ax=gobjects(4,1);lines=gobjects(4,3);
for j=1:4
 ax(j)=axes(f,'Units','normalized','Position',positions(j,:),'Tag',sprintf('Panel%c','A'+j-1));hold(ax(j),'on');
 set(ax(j),'FontName',font,'FontSize',tick,'LineWidth',1,'Box','off','TickDir','out',...
  'XGrid','off','YGrid','on','XMinorGrid','off','YMinorGrid','off','XMinorTick','off','YMinorTick','off',...
  'GridColor',[.85,.85,.85],'GridAlpha',.70,'GridLineStyle','-','GridLineWidth',.5,...
  'TickLabelInterpreter','tex','XTickLabelRotation',0);
end
for k=1:4
 a=sortrows(data.A(data.A.pathogen==names(k),:),'hospital_beds');
 assert(isequal(a.hospital_beds,bed));p=100*a.overload_probability;
 lines(k,1)=errorbar(ax(1),bed,p,p-100*a.overload_lower,100*a.overload_upper-p,...
  '-','Marker','o','Color',colors(k,:),'LineWidth',lw,'MarkerSize',4,...
  'MarkerFaceColor','none','CapSize',5,'DisplayName',legend_names(k));
 z=sortrows(data.daily(data.daily.condition_id==data.reference_ids(k),:),'day');
 assert(height(z)==101&&isequal(z.day,(0:100)'));
 infection=z.cumulative_infections;assert(all(infection>=0&isfinite(infection)));infection(infection==0)=NaN;
 lines(k,2)=plot(ax(2),z.day,infection,'Color',colors(k,:),'LineWidth',lw,'DisplayName',legend_names(k));
 occupancy=100*z.fraction_available_beds_occupied;assert(all(occupancy>=0&occupancy<=100+1e-8));
 lines(k,3)=plot(ax(3),z.day,occupancy,'Color',colors(k,:),'LineWidth',lw,'DisplayName',legend_names(k));
end
set(ax(1),'XLim',[20,775],'XTick',bed,'YLim',[-3,104],'YTick',0:20:100);
xlabel(ax(1),'Capacity (beds/100,000 population)','FontName',font,'FontSize',label);
ylabel(ax(1),'Overload probability (%)','FontName',font,'FontSize',label);
set(ax(2),'XLim',[0,100],'XTick',0:10:100,'YScale','log','YLim',[10,30000],...
 'YTick',10.^(1:4),'YTickLabel',{'10^{1}','10^{2}','10^{3}','10^{4}'},'YMinorTick','off');
ylabel(ax(2),'Cumulative infections','FontName',font,'FontSize',label);
set(ax(3),'XLim',[0,100],'XTick',0:10:100,'YLim',[0,110],'YTick',0:20:100);
yline(ax(3),100,'--','Color',[.55,.55,.55],'LineWidth',1,'HandleVisibility','off');
ylabel(ax(3),'Available bed occupancy (%)','FontName',font,'FontSize',label);
for j=2:3,xlabel(ax(j),'Time since epidemic onset (days)','FontName',font,'FontSize',label);end
titles={'Hospital overload probability','Cumulative infections','Hospital bed occupancy'};
for j=1:3
 title(ax(j),sprintf('%c. %s','A'+j-1,titles{j}),'FontName',font,'FontSize',heading,'FontWeight','bold','Interpreter','none');
 ax(j).Title.Units='normalized';ax(j).Title.Position=[0,1.055,0];ax(j).Title.HorizontalAlignment='left';
 ax(j).XLabel.Units='normalized';ax(j).XLabel.Position=[.5,-.125,0];ax(j).YLabel.Units='normalized';ax(j).YLabel.Position=[-.076,.5,0];
end
objects=findall(f,'-property','FontSize');title_handles=[ax.Title];for j=1:numel(objects),if ~any(objects(j)==title_handles),objects(j).FontSize=objects(j).FontSize*1.10;end,end
tighten_fig3_ylabels(ax(1:3),.64);tighten_fig3_ylabels(ax(1:3),.40);drawnow;
end

function t=fc_endpoint_probability_label(a,x,y,role,font,font_size)
% Shared Fig 3B/S2 endpoint labels: physical spacing, collision-aware sides.
% Only displayed precision changes; data coordinates and probabilities do not.
assert(ismember(role,{'start','end'}));
f=ancestor(a,'figure');width=f.Position(3)*a.Position(3);height=f.Position(4)*a.Position(4);
to_x=@(v)(v-a.XLim(1))/diff(a.XLim)*width;
if strcmp(a.YDir,'reverse'),to_y=@(v)(a.YLim(2)-v)/diff(a.YLim)*height;
else,to_y=@(v)(v-a.YLim(1))/diff(a.YLim)*height;end
digits=1;if (x~=0&&round(x,1)==0)||(x~=100&&round(x,1)==100),digits=2;end
t=text(a,to_x(x),to_y(y),sprintf('%.*f%%',digits,x),'Units','centimeters',...
 'FontName',font,'FontSize',font_size,'VerticalAlignment','middle',...
 'Clipping','off','Interpreter','none','Tag','EndpointProbability');
directions=[-1,1];if strcmp(role,'end'),directions=[1,-1];end
gap=.24;placed=false;
for side=directions
 t.Position=[to_x(x)+side*gap,to_y(y),0];
 if side<0,t.HorizontalAlignment='right';else,t.HorizontalAlignment='left';end
 drawnow;box=t.Extent;
 % Text Extent contains leading above/below the printed glyphs. Do not
 % mistake that blank font padding for visible overlap with a nearby bar.
 ink_padding=font_size/72*2.54*.09;
 box(2)=box(2)+ink_padding;box(4)=box(4)-2*ink_padding;
 if box(1)<.025||box(1)+box(3)>width-.025,continue;end
 blocked=false;
 patches=findall(a,'Type','patch');
 for k=1:numel(patches)
  px=to_x(patches(k).XData);py=to_y(patches(k).YData);
  if overlap(box,[min(px),min(py),range(px),range(py)]),blocked=true;break;end
 end
 if blocked,continue;end
 lines=findall(a,'Type','line');
 for k=1:numel(lines)
  px=to_x(lines(k).XData);py=to_y(lines(k).YData);
  if strcmp(lines(k).Marker,'o')
   radius=lines(k).MarkerSize/2/72*2.54+.015;
   obstacle=[px(1)-radius,py(1)-radius,2*radius,2*radius];
  else
   obstacle=[min(px)-.015,min(py)-.015,range(px)+.03,range(py)+.03];
  end
  if overlap(box,obstacle),blocked=true;break;end
 end
 if blocked,continue;end
 texts=findall(a,'Type','text');
 for k=1:numel(texts)
  other=texts(k);
  if other==t||~ismember(string(other.Tag),["PathogenComparison","EndpointProbability"]),continue;end
  units=other.Units;other.Units='centimeters';obstacle=other.Extent;other.Units=units;
  if overlap(box,obstacle),blocked=true;break;end
 end
 if ~blocked,placed=true;break;end
end
assert(placed,'No collision-free endpoint label position for %.12g%% (%s).',x,role);
assert(abs(t.Position(2)-to_y(y))<1e-10);
assert(abs(abs(t.Position(1)-to_x(x))-gap)<1e-10);
end
function yes=overlap(a,b)
yes=a(1)<b(1)+b(3)&&a(1)+a(3)>b(1)&&a(2)<b(2)+b(4)&&a(2)+a(4)>b(2);
end


function spacing=tighten_fig3_ylabels(ax,fraction)
% Reduce the measured label-to-tick gap without moving tick labels or data.
strings=cell(numel(ax),1);tick_left=zeros(numel(ax),1);
for k=1:numel(ax),strings{k}=ax(k).YLabel.String;ax(k).YLabel.String='';end
drawnow;
for k=1:numel(ax),tick_left(k)=-ax(k).TightInset(1)/ax(k).Position(3);ax(k).YLabel.String=strings{k};end
drawnow;spacing=zeros(numel(ax),2);
for k=1:numel(ax)
 ax(k).YLabel.Units='normalized';e=ax(k).YLabel.Extent;p=ax(k).YLabel.Position;
 gap=tick_left(k)-(e(1)+e(3));spacing(k,1)=gap;
 if gap>0,p(1)=p(1)+fraction*gap;ax(k).YLabel.Position=p;end
 spacing(k,2)=max(0,gap)*(1-fraction);
end
drawnow;
end

