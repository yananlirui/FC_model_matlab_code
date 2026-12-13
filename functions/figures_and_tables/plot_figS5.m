function result=plot_figS5(root,mode,output_folder,data_folder)
% Display existing data only. combined retains the historical candidate;
% timestep_only displays the accepted five-step C results without replacing it.
if nargin<1,root=fileparts(fileparts(fileparts(mfilename('fullpath'))));end
if nargin<2,mode='current';end
if nargin<3||isempty(output_folder),output_folder=fullfile(root,'output');end
if nargin<4,data_folder='';end
if ~isfolder(output_folder),mkdir(output_folder);end
result='';
if strcmp(mode,'current'),result=plot_current_sensitivity(root,output_folder);return;end
if strcmp(mode,'timestep_only'),result=plot_figS5C(root,output_folder,data_folder);return;end
assert(strcmp(mode,'combined'),'FCFigure:Mode','Use combined or timestep_only.');
addpath(fullfile(root,'functions','parameter_preparation'));
a=load(fullfile(root,'working','data','statistics','FigS5_candidate_09_dec_2026','FigS5_candidate_plot_data.mat'),'T');T=a.T;assert(height(T)==96);
steps=[24,12,6,3,1,1/2,1/6];
colors=fc_figure_support('fc_pathogen_colors');labels={'H1N1pdm09 (57 beds)','Ebola (57 beds)','SARS-CoV-2 (736 beds)','SARS-CoV-1 (140 beds)'};
f=figure('Visible','off','Color','w','Units','centimeters','Position',[1,1,40,30]);guard=onCleanup(@()close(f));
% Equal-sized 2-by-2 slots; lower-right slot contains only the shared legend.
pos=[.10,.60,.39,.29;.58,.60,.39,.29;.10,.15,.39,.29];
ymax=10*ceil((max(T.CI_upper_pp)+2)/10);ymin=min(0,10*floor(min(T.CI_lower_pp)/10));
titles={'A. Initial number of exposed individuals','B. Population size','C. Simulation time step'};
for panel=1:3
 ax=axes(f,'Position',pos(panel,:));hold(ax,'on');h=gobjects(1,4);
 for v=1:4
  z=T(T.Panel==string(char('A'+panel-1))&T.Pathogen_index==v,:);
  if panel==3,z=z(ismember(z.X_value,steps),:);assert(height(z)==7);end
  [x,ii]=sort(z.X_value);z=z(ii,:);
  h(v)=errorbar(ax,x,z.Reduction_pp,z.Reduction_pp-z.CI_lower_pp,z.CI_upper_pp-z.Reduction_pp,'-o','Color',colors(v,:),'LineWidth',1.9,'MarkerSize',5.5,'MarkerFaceColor',colors(v,:),'CapSize',5);
 end
 set(ax,'FontName','Times New Roman','FontSize',17,'LineWidth',1.1,'Box','off','TickDir','out','YLim',[ymin,ymax],'YTick',ymin:10:ymax,'YGrid','on','GridAlpha',.13,'XGrid','off','XMinorTick','off');
 title(ax,titles{panel},'FontSize',20,'FontWeight','bold','HorizontalAlignment','left','Units','normalized','Position',[0,1.085,0]);
 if panel==1,set(ax,'XScale','log');xticks(ax,[5,20,40]);xticklabels(ax,{'5','20','40'});xlim(ax,[5/1.15,40*1.15]);xlabel(ax,{'Initial exposed individuals','(log scale)'},'FontSize',19);xline(ax,20,'--','Color',[.55,.55,.55],'LineWidth',1.3,'HandleVisibility','off');
 elseif panel==2,set(ax,'XScale','log');xticks(ax,[50000,100000,200000]);xticklabels(ax,{'50,000','100,000','200,000'});xlim(ax,[50000/1.12,200000*1.12]);xlabel(ax,{'Population size','(log scale)'},'FontSize',19);xline(ax,100000,'--','Color',[.55,.55,.55],'LineWidth',1.3,'HandleVisibility','off');
 else
  set(ax,'XScale','log','XDir','reverse','XLim',[1/6/1.08,24*1.08]);xticks(ax,fliplr(steps));
  ticks={'24 h','12 h','6 h','3 h','1 h','30 min','10 min'};
  xticklabels(ax,fliplr(ticks));xtickangle(ax,55);xlabel(ax,'Simulation time step (log scale)','FontSize',19);xline(ax,1,'--','Color',[.55,.55,.55],'LineWidth',1.3,'HandleVisibility','off');
 end
 % Log-scale initialization can restore automatic minor ticks. Disable them
 % after configuring the scale, so only actual sampled X positions are marked.
 set(ax,'XMinorTick','off','YMinorTick','off');
 ax.XAxis.MinorTickValues=[];
 if panel~=2,ylabel(ax,{'Reduction in overload probability','(percentage points)'},'FontSize',19);end
 if panel==3,lg=legend(ax,h,labels,'NumColumns',1,'Box','off','FontName','Times New Roman','FontSize',17);lg.Units='normalized';lg.Position=[.60,.195,.36,.20];end
end
png=fullfile(output_folder,'FigS5_Sensitivity_analysis.png');
% Update this candidate as explicitly requested.
exportgraphics(f,png,'Resolution',400,'BackgroundColor','white','Padding',24);
fprintf('FIGS5_V2_PASS: A/B unchanged; 28 saved C contrasts at 7 actual time points; no CI recalculation. %s\n',png);
end


function png=plot_figS5C(root,output_folder,data_folder)
% Preview from saved five-step results only; no statistics recomputation.
if nargin==0,root=fileparts(fileparts(fileparts(mfilename('fullpath'))));end
folder=fullfile(root,'working','data','timestep_validation','FigS5C_five_steps_20261210','summary_export');
if isempty(data_folder),data_folder=folder;end
if ~isfolder(data_folder),mkdir(data_folder);end
accept=jsondecode(fileread(fullfile(folder,'results','acceptance.json')));
assert(strcmp(accept.status,'PASS')&&accept.simulations==400000&&accept.all_hashes_checked);
manifest=jsondecode(fileread(fullfile(folder,'transfer_manifest.json')));
addpath(fullfile(root,'functions','parameter_preparation'));
for j=1:numel(manifest),assert(strcmp(fc_project_files('fc_final_digest',fullfile(folder,manifest(j).relative)),manifest(j).sha256));end
steps=[1 1/2 1/4 1/8 1/24];beds=[57 57 736 140];[colors,names]=fc_figure_support('fc_pathogen_colors');
Pathogen=strings(20,1);Step_days=zeros(20,1);Beds=Step_days;Estimate_pp=Step_days;Lower_pp=Step_days;Upper_pp=Step_days;Baseline_probability=Step_days;ACS50_probability=Step_days;
for k=1:20
 a=jsondecode(fileread(fullfile(folder,'results',sprintf('scenario_pair_%02d.json',k))));
 v=a.task.pathogen_index;assert(a.stats.N==10000&&a.task.beds==beds(v));
 assert(contains(a.stats.method,'Newcombe paired method 10'));
 assert(abs(a.stats.estimate-(a.baseline_probability-a.intervention_probability))<8*eps);
 Pathogen(k)=names(v);Step_days(k)=a.task.dt_hours/24;Beds(k)=a.task.beds;
 Estimate_pp(k)=100*a.stats.estimate;Lower_pp(k)=100*a.stats.ci(1);Upper_pp(k)=100*a.stats.ci(2);
 Baseline_probability(k)=a.baseline_probability;ACS50_probability(k)=a.intervention_probability;
end
T=table(Pathogen,Step_days,Beds,Estimate_pp,Lower_pp,Upper_pp,Baseline_probability,ACS50_probability);
assert(all(Lower_pp<=Estimate_pp&Upper_pp>=Estimate_pp));
f=figure('Visible','off','Color','white','Units','centimeters','Position',[1 1 27 20]);guard=onCleanup(@()close(f));
ax=axes(f,'Position',[.13 .28 .82 .61]);hold(ax,'on');h=gobjects(4,1);
for v=1:4
 z=T(T.Pathogen==names(v),:);assert(height(z)==5&&isequal(sort(z.Step_days)',sort(steps)));
 [~,ix]=ismember(steps,z.Step_days);z=z(ix,:);
 h(v)=errorbar(ax,z.Step_days,z.Estimate_pp,z.Estimate_pp-z.Lower_pp,z.Upper_pp-z.Estimate_pp,...
  '-o','Color',colors(v,:),'MarkerFaceColor',colors(v,:),'MarkerSize',7,'LineWidth',2,'CapSize',7);
end
set(ax,'FontName','Times New Roman','FontSize',16,'LineWidth',1.1,'Box','off','TickDir','out',...
 'XScale','log','XDir','reverse','XLim',[.85/24 28/24],'XTick',[1/24 1/8 1/4 1/2 1],...
 'XTickLabel',{'1/24','1/8','1/4','1/2','1'},'YLim',[0 70],'YTick',0:10:70,...
 'YGrid','on','GridAlpha',.14,'XGrid','off','XMinorTick','off','YMinorTick','off');
ax.XAxis.MinorTickValues=[];
xline(ax,1/4,'--','Color',[.55 .55 .55],'LineWidth',1.3,'HandleVisibility','off');
title(ax,'C. Simulation time step','FontSize',21,'FontWeight','bold','HorizontalAlignment','left','Units','normalized','Position',[0 1.06 0]);
xlabel(ax,'Simulation time step (days; log scale)','FontSize',18);
ylabel(ax,{'Reduction in overload probability','(percentage points)'},'FontSize',18);
labels=cell(4,1);for v=1:4,labels{v}=sprintf('%s (%d beds)',names(v),beds(v));end
lg=legend(ax,h,labels,'NumColumns',2,'Box','off','FontName','Times New Roman','FontSize',14);
lg.Units='normalized';lg.Position=[.12 .045 .83 .105];
png=fullfile(output_folder,'FigS5C_Time_step_sensitivity.png');
% Authorized display-only update; previous image preserved in archive/.
exportgraphics(f,png,'Resolution',450,'BackgroundColor','white','Padding',16);
source=struct('occupancy','Beta(14.6364,5.8474)','samples',10000,'days',100,...
 'interval','Saved paired Newcombe method 10, 95% Monte Carlo CI','model','Current step-start cohort core',...
 'parameter_redraws',0,'model_runs',0,'CI_recomputed',false);
save(fullfile(data_folder,'FigS5C_plot_data.mat'),'T','source','-v7.3');
fprintf('FIGS5C_PREVIEW_PASS: %s\n',png);disp(T(:,1:6));
end
function png=plot_current_sensitivity(root,output_folder)
% Present accepted current-model A/B/C estimates with matched binary CIs.
a=load(fullfile(root,'output/FC_model_final_results.mat'),'statistics','package_metadata');assert(strcmp(a.package_metadata.release_status,'COMPLETE_REQUESTED_RESULT_MODULES'));assert(isfield(a.statistics,'sensitivity_display'),'Update the publication panel mapping before plotting.');T=a.statistics.sensitivity_display;assert(height(T)==60&&a.statistics.final_reference_check.PASS);
[colors,names]=fc_figure_support('fc_pathogen_colors');
font='Times New Roman';
canvas=[40 29.5];
f=figure('Visible','off','Color','white','Units','centimeters','Position',[1 1 canvas]);guard=onCleanup(@()close(f));
% Identical physical plot boxes; retain all data ranges while tightening gaps.
positions_cm=[2.6 16.95 17.7 10.55;21.5 16.95 17.7 10.55;2.6 2.4 17.7 10.55];
positions=positions_cm./[canvas canvas];
% Retain the established ranges for each scientific variable after A/B swap.
reference_fraction=.46;
a_lower=.0043;a_upper=a_lower*(.02/a_lower)^(1/reference_fraction);
c_lower=(1/24)/1.12;c_upper=exp((log(.25)-reference_fraction*log(c_lower))/(1-reference_fraction));
ymin=0;ymax=80;titles={'A. Impact of population size','B. Impact of initial exposed proportion','C. Impact of simulation time step'};
axes_handles=gobjects(3,1);
reference_lines=gobjects(3,1);reference_values=[1e5 .02 .25];
for panel=1:3
 ax=axes(f,'Position',positions(panel,:));axes_handles(panel)=ax;hold(ax,'on');
 for v=1:4
  q=T(T.Panel==string(char('A'+panel-1))&T.Pathogen_index==v,:);assert(height(q)==5);[x,i]=sort(q.X_value);q=q(i,:);
  if panel==2
   assert(all(q.Population==100000)&&all(abs(x-100*q.Initial_exposed./q.Population)<1e-14));
  end
  errorbar(ax,x,q.Reduction_pp,q.Reduction_pp-q.CI_lower_pp,q.CI_upper_pp-q.Reduction_pp,'-o','Color',colors(v,:),'MarkerFaceColor',colors(v,:),'MarkerSize',6.5,'LineWidth',2.1,'CapSize',6);
 end
 set(ax,'FontName',font,'FontSize',20.5,'LineWidth',1.15,'Box','off','TickDir','out','YLim',[ymin ymax],'YTick',ymin:10:ymax,'YGrid','on','GridAlpha',.13,'XScale','log');
 ax.TickLength=[.006 .006];
 if isprop(ax.YAxis,'TickLabelGapOffset'),ax.YAxis.TickLabelGapOffset=-1.5;end
 title(ax,titles{panel},'FontName',font,'FontSize',23,'FontWeight','bold','HorizontalAlignment','left','Units','normalized','Position',[0 1+.68/positions_cm(panel,4) 0]);
 if panel==2
  x=[.005 .01 .02 .05 .1];xticks(ax,x);xticklabels(ax,{'0.005','0.01','0.02','0.05','0.1'});xlim(ax,[a_lower a_upper]);xlabel(ax,'Initial exposed proportion (%; log scale)','FontSize',22);reference=.02;
 elseif panel==1
  x=[1e4 3e4 1e5 3e5 1e6];xticks(ax,x);xticklabels(ax,{'10,000','30,000','100,000','300,000','1,000,000'});xlim(ax,[8000 1.32e6]);xlabel(ax,'Population size (log scale)','FontSize',22);reference=1e5;
 else
  x=[1/24 1/8 1/4 1/2 1];xticks(ax,x);xticklabels(ax,{'1/24','1/8','1/4','1/2','1'});set(ax,'XDir','reverse','XLim',[c_lower c_upper]);xlabel(ax,'Simulation time step (days; log scale)','FontSize',22);reference=.25;
 end
 reference_lines(panel)=xline(ax,reference,'--','Color',[.55 .55 .55],'LineWidth',1.3,'HandleVisibility','off');set(ax,'XMinorTick','off','YMinorTick','off');ax.XAxis.MinorTickValues=[];
 ax.XTickLabelRotation=0;ax.XLabel.Rotation=0;
 if panel==2,ax.YTickLabel=[];end
end
% One figure-level vertical label for all three matched probability axes.
overlay=axes(f,'Position',[0 0 1 1],'Visible','off','XLim',[0 1],'YLim',[0 1]);
shared_y=text(overlay,.72/canvas(1),mean([positions_cm(3,2),sum(positions_cm(1,[2 4]))])/canvas(2),'Reduction in overload probability (percentage points)',...
 'Rotation',90,'FontName',font,'FontSize',23,'HorizontalAlignment','center','VerticalAlignment','middle');
% Use line-only legend keys, never errorbar objects as legend tokens.
W=positions_cm(3,3);H=10.55;legend_center_y=positions_cm(3,2)+positions_cm(3,4)/2;
legend_cm=[positions_cm(2,1),legend_center_y-H/2,W,H];legend_position=legend_cm./[canvas canvas];
lg=axes(f,'Position',legend_position,'Visible','off','XLim',[0 W],'YLim',[0 H]);hold(lg,'on');
head=text(lg,0,0,'Representative PHEIC-level pathogens','FontName',font,'FontSize',22,'FontWeight','bold','VerticalAlignment','bottom','Interpreter','none');
classes={'Low transmissibility, low severity','Low transmissibility, high severity',...
 'High transmissibility, low severity','High transmissibility, high severity'};
entries=gobjects(4,1);beds=[57 57 736 140];
for v=1:4
 entries(v)=text(lg,0,0,{classes{v},sprintf('(%s; %d beds/100,000 population)',char(names(v)),beds(v))},...
  'FontName',font,'FontSize',20.5,'VerticalAlignment','bottom','Interpreter','none');
end
drawnow;
he=head.Extent;ee=vertcat(entries.Extent);
header_gap=.45;group_gap=.65;token_width=.95;token_gap=.35;
block_h=he(4)+header_gap+sum(ee(:,4))+3*group_gap;
block_w=max([he(3);token_width+token_gap+ee(:,3)]);
assert(block_h<H-.1&&block_w<W-.2,'FigS5 legend exceeds available space.');
left=(W-block_w)/2;cursor=(H+block_h)/2;
head.Position=[left,head.Position(2)+cursor-(he(2)+he(4)),0];cursor=cursor-he(4)-header_gap;
for v=1:4
 entries(v).Position=[left+token_width+token_gap,entries(v).Position(2)+cursor-(ee(v,2)+ee(v,4)),0];
 y=cursor-ee(v,4)/2;plot(lg,left+[0 token_width],[y y],'-','Color',colors(v,:),'LineWidth',2.6);
 cursor=cursor-ee(v,4);if v<4,cursor=cursor-group_gap;end
end
drawnow;all_text=[head;entries];boxes=vertcat(all_text.Extent);
assert(all(boxes(:,1)>=0&boxes(:,2)>=0&boxes(:,1)+boxes(:,3)<=W&boxes(:,2)+boxes(:,4)<=H));
assert(abs(mean([max(boxes(:,2)+boxes(:,4)),min(boxes(:,2))])-H/2)<1e-8,'Legend text is not vertically centered.');
assert(max(abs(positions_cm(:,3:4)-positions_cm(1,3:4)),[],'all')<1e-12);
assert(abs(legend_cm(2)+H/2-legend_center_y)<1e-12);
fprintf('FIGS5_LEGEND: classification plus reference pathogen and capacity; measured block %.3f x %.3f cm.\n',block_w,block_h);
assert(all(arrayfun(@(ax)ax.XTickLabelRotation==0&&ax.XLabel.Rotation==0,axes_handles)));
assert(isempty(findall(f,'Type','legend')),'Legend must use line-only keys.');
screen_x=zeros(3,1);
for k=1:3
 ax=axes_handles(k);assert(reference_lines(k).Value==reference_values(k));fraction=log(reference_values(k)/ax.XLim(1))/log(ax.XLim(2)/ax.XLim(1));
 if strcmp(ax.XDir,'reverse'),fraction=1-fraction;end
 screen_x(k)=ax.Position(1)+ax.Position(3)*fraction;
end
fprintf('FIGS5_LAYOUT: A/B source swap [2 1 3]; true references=%s; original variable-specific ranges retained.\n',mat2str(reference_values));
fprintf('FIGS5_SIZE: canvas %.1f cm high; column gap=%.2f cm; row gap=%.2f cm; equal %.2f x %.2f cm panels.\n',canvas(2),positions_cm(2,1)-sum(positions_cm(1,[1 3])),positions_cm(1,2)-sum(positions_cm(3,[2 4])),positions_cm(1,3),positions_cm(1,4));
fprintf('FIGS5_LAYOUT: shared Y title; single-line horizontal X labels; line-only legend; all 60 saved estimates and CIs unchanged.\n');
png=fullfile(output_folder,'FigS5_Sensitivity_analysis.png');exportgraphics(f,png,'Resolution',400,'BackgroundColor','white','Padding',12);
end
