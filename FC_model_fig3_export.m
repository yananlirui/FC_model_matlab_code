function FC_model_fig3_export(result_files,output_dir)
% Merge matching completed partitions and export tables and original-style PNGs.
% Occupancy distributions represent explicit uncertainty assumptions.
if ischar(result_files)||isstring(result_files),result_files=cellstr(result_files);end
if ~exist(output_dir,'dir'),mkdir(output_dir);end
queue=[];O=[];D=[];E=[];I=[];timing=[];
for k=1:numel(result_files)
 a=load(result_files{k});assert(all(a.completed),'Incomplete partition.');
 if k==1,config=a.run_config;audit=a.sampling_audit;
 else,assert(matching_configs(config,a.run_config)&&isequaln(audit,a.sampling_audit),'Partition inputs do not match.');end
 queue=[queue;a.queue];O=[O,a.overload];D=[D,a.days_at_capacity];E=[E,a.at_day100];I=[I,a.infected];timing=[timing;a.cell_seconds]; %#ok<AGROW>
end
assert(size(queue,1)==size(config.all_queue,1)&&size(unique(queue,'rows'),1)==size(queue,1));
assert(all(ismember(config.all_queue,queue,'rows')),'Missing scenarios');
NS=config.NS;assert(size(O,1)==NS);names={'H1N1pdm09','Ebola','SARS-CoV-2','SARS-CoV-1'};
Fig3_results=cell(4,5);main_rows=cell(0,13);table2_rows=cell(0,7);duration_rows=cell(0,15);
for v=1:4
 for hi=1:5
  M=zeros(14,13);base=find(ismember(queue,[v,hi,1,1],'rows'));assert(isscalar(base));
  for fi=1:14
   j=find(ismember(queue,[v,hi,fi,1],'rows'));assert(isscalar(j));
   x=double(O(:,j));inf=double(I(:,j));delta=x-double(O(:,base));delta_inf=inf-double(I(:,base));
   se=std(x)/sqrt(NS);ds=std(delta)/sqrt(NS);dis=std(delta_inf)/sqrt(NS);
   pci=max(0,min(1,mean(x)+[-1.96,1.96]*se));
   M(fi,:)=[mean(x),pci,mean(inf),prctile(inf,[2.5,97.5]),...
    mean(delta),mean(delta)+[-1.96,1.96]*ds,mean(delta_inf),mean(delta_inf)+[-1.96,1.96]*dis,config.F_ratios(fi)];
   main_rows(end+1,:)={names{v},config.Cap_H(hi),config.F_ratios(fi),NS,mean(x)*100,...
    pci(1)*100,pci(2)*100,-mean(delta)*100,(-mean(delta)-1.96*ds)*100,...
    (-mean(delta)+1.96*ds)*100,mean(inf),mean(double(D(:,j))),mean(E(:,j))*100}; %#ok<AGROW>
  end
  Fig3_results{v,hi}=M;
  table2_rows(end+1,:)={config.Cap_H(hi),names{v},sprintf('%.1f (%.1f-%.1f)',M(1,1:3)*100),...
   benefit_text(M(3,:)),benefit_text(M(5,:)),benefit_text(M(9,:)),benefit_text(M(14,:))}; %#ok<AGROW>
 end
end
Main=cell2table(main_rows,'VariableNames',{'Pathogen','HospitalBedsPer100k','FacilityRatio','Samples',...
 'OverloadPercent','OverloadMCLower','OverloadMCUpper','BenefitPP','BenefitMCLower','BenefitMCUpper',...
 'MeanInfections','MeanDaysAtCapacity','AtDay100Percent'});
Table2=cell2table(table2_rows,'VariableNames',{'HospitalBedsPer100k','Pathogen','BaselineOverloadPercent',...
 'Benefit8Percent','Benefit16Percent','Benefit32Percent','Benefit50Percent'});
spec_names={'Bounded_Beta_mean71.4_concentration6','Fixed_71.4','Bounded_Beta_mean71.4_concentration3'};
for j=1:size(queue,1)
 v=queue(j,1);hi=queue(j,2);fi=queue(j,3);spec=queue(j,4);
 b=find(ismember(queue,[v,hi,1,spec],'rows'));assert(isscalar(b));
 d=double(D(:,j));dd=double(D(:,b))-d;se=std(d)/sqrt(NS);ds=std(dd)/sqrt(NS);
 duration_rows(end+1,:)={names{v},config.Cap_H(hi),spec_names{spec},config.F_ratios(fi),...
  mean(d),max(0,mean(d)-1.96*se),min(100,mean(d)+1.96*se),mean(dd),...
  mean(dd)-1.96*ds,mean(dd)+1.96*ds,mean(E(:,j))*100,mean(O(:,j))*100,NS,config.dt,timing(j)}; %#ok<AGROW>
end
Duration=cell2table(duration_rows,'VariableNames',{'Pathogen','HospitalBedsPer100k','OccupancySpecification',...
 'FacilityRatio','MeanDaysAtCapacity','MeanDaysMCLower','MeanDaysMCUpper','DaysReduced',...
 'DaysReducedMCLower','DaysReducedMCUpper','AtDay100Percent','OverloadPercent','Samples','StepDays','RuntimeSeconds'});
representative_h=[1,1,5,2];occupancy_rows=cell(0,13);
for spec=1:3
 for v=1:4
 hi=representative_h(v);b=find(ismember(queue,[v,hi,1,spec],'rows'));j=find(ismember(queue,[v,hi,14,spec],'rows'));
 assert(isscalar(b)&&isscalar(j));pb=double(O(:,b));pi=double(O(:,j));effect=pb-pi;
 es=std(effect)/sqrt(NS);dd=double(D(:,b))-double(D(:,j));ds=std(dd)/sqrt(NS);
 occupancy_rows(end+1,:)={names{v},config.Cap_H(hi),.5,spec_names{spec},mean(pb)*100,mean(pi)*100,...
 mean(effect)*100,(mean(effect)-1.96*es)*100,(mean(effect)+1.96*es)*100,...
 mean(dd),mean(dd)-1.96*ds,mean(dd)+1.96*ds,NS}; %#ok<AGROW>
 end
end
Occupancy=cell2table(occupancy_rows,'VariableNames',{'Pathogen','HospitalBedsPer100k','FacilityRatio',...
 'OccupancySpecification','BaselineOverloadPercent','InterventionOverloadPercent','BenefitPP',...
 'BenefitMCLower','BenefitMCUpper','DaysReduced','DaysReducedMCLower','DaysReducedMCUpper','Samples'});
workbook=fullfile(output_dir,'Fig3_Tables.xlsx');
writetable(Table2,workbook,'Sheet','Table2');writetable(Main,workbook,'Sheet','Fig3_AllRatios');
writetable(Occupancy,workbook,'Sheet','Occupancy_Assumptions');writetable(Duration,workbook,'Sheet','Capacity_Duration');
o=config.occupancy_spec;
Notes=table({'Step';'Horizon';'Parameters';'Occupancy main';'Occupancy alternatives';'Capacity';'Duration';'Intervals'},...
 {'1 hour';'100 days';'Identical parameter rows across baseline and intervention';...
 sprintf('Bounded Beta: lower %.3f, upper %.3f, mean %.3f, concentration %g; scenario assumption, not empirical fit',o.lower,o.upper,o.mean,o.concentration);...
 'Representative scenarios: fixed 71.4% and broader bounded Beta with same mean and bounds, concentration 3';...
 'Available hospital beds = total beds*(1-occupancy); alternate-site beds = total beds*facility ratio';...
 'Time at/above available capacity on [0,100); day100 separate; means include zero-duration runs';...
 'Normal-approximation Monte Carlo confidence intervals for means; infection percentiles describe simulation variability'},...
 'VariableNames',{'Setting','Explanation'});writetable(Notes,workbook,'Sheet','Notes');
save(fullfile(output_dir,'Fig3_Merged_Results.mat'),'Fig3_results','queue','O','D','E','I','timing',...
 'config','audit','Main','Occupancy','Duration','Table2','-v7.3');
draw_fig3(Fig3_results,output_dir);
fprintf('FIG3_EXPORT_COMPLETE: %d cells, Excel tables and 2 PNGs.\n',size(queue,1));
end
function tf=matching_configs(a,b)
% Allow platform roundoff only in arithmetic input summaries; sampled vectors,
% scenario definitions, seeds and all other configuration fields must match exactly.
x=a.input_signature;y=b.input_signature;
summary_matches=isequal(size(x),size(y))&&all(abs(x-y)<=128*eps(max(1,max(abs(x),abs(y)))),'all');
a=rmfield(a,'input_signature');b=rmfield(b,'input_signature');
tf=summary_matches&&isequaln(a,b);
end
function text=benefit_text(row)
text=sprintf('%.1f (%.1f-%.1f)',-row(7)*100,-row(9)*100,-row(8)*100);
end
function draw_fig3(Fig3_results,folder)
data=struct('Fig3_results',{Fig3_results});
colors={[.894,.102,.110],[.216,.494,.722],[.302,.686,.290],[.596,.306,.639],[1,.498,0]};
labels={'Low (57/100,000 population)','Low-middle (140/100,000 population)',...
 'Moderate (283/100,000 population)','Moderate-high (446/100,000 population)','High (736/100,000 population)'};
titles={'(A) Low transmissibility and low severity (H1N1pdm09)',...
 '(B) Low transmissibility and high severity (Ebola)',...
 '(C) High transmissibility and low severity (SARS-CoV-2)',...
 '(D) High transmissibility and high severity (SARS-CoV-1)'};
tags={'Fig3_Avoiding_Overload','Fig3_Reduction'};
for mode=1:2
 target=fullfile(folder,[tags{mode},'.png']);
 fig=figure('Visible','off','Position',[100,100,1400,1300],'Color','white');
 for v=1:4
  ax=axes(fig,'Position',[.115+.47*mod(v-1,2),.565-.465*floor((v-1)/2),.365,.355]);hold(ax,'on');
  for hi=1:5
   M=data.Fig3_results{v,hi};fc=M(:,13);
   if mode==1,x=1-M(:,1);else,x=-M(:,7)*100;end
   % Same semi-transparent filled region and line treatment as original Fig3.
   fill(ax,[x;flip(x)],[fc;zeros(size(fc))],colors{hi},'FaceAlpha',.15,...
    'EdgeColor','none','HandleVisibility','off');
   plot(ax,x,fc,'Color',colors{hi},'LineWidth',2.2,'DisplayName',labels{hi});
  end
  ylim(ax,[0,.5]);yticks(ax,0:.1:.5);yticklabels(ax,{'0%','10%','20%','30%','40%','50%'});
  if mode==1
   xlim(ax,[0,1]);xticks(ax,0:.1:1);xticklabels(ax,arrayfun(@(q)sprintf('%g%%',q),0:10:100,'UniformOutput',false));
   xlabeltext='Probability of avoiding overload';
  else
   xlim(ax,[0,60]);xticks(ax,0:10:60);xlabeltext='Reduction in overload probability (pp)';
  end
  set(ax,'FontName','Times New Roman','FontSize',16,'Box','off','LineWidth',1.2,...
   'TickDir','out','TickLength',[.02,.02],'GridLineStyle','--','GridAlpha',.3);
  grid(ax,'on');
  xtickangle(ax,0);
  heading=title(ax,titles{v},'FontName','Times New Roman','FontSize',17,'FontWeight','bold');
  heading.Units='normalized';heading.Position=[.5,1.055,0];
  if v>=3,xlabel(ax,xlabeltext,'FontName','Times New Roman','FontSize',17,'FontWeight','bold');end
  if mod(v,2)==1
   ylabel(ax,{'Alternate care site capacity','(% of traditional hospital capacity)'},...
    'FontName','Times New Roman','FontSize',17,'FontWeight','bold');
  end
  if v==1
   % Explicit positions avoid MATLAB compressing multiline legend entries.
   legend(ax,'off');
   left=.035;if mode==2,left=.43;end
   text(ax,left,.965,'Traditional hospital capacity level','Units','normalized',...
    'FontName','Times New Roman','FontSize',15,'FontWeight','bold',...
    'VerticalAlignment','top','Clipping','off');
   for item=1:5
    yy=.86-(item-1)*.08;
    plot(ax,[left,left+.07]*diff(xlim(ax))+min(xlim(ax)),[yy,yy]*.5,...
     'Color',colors{item},'LineWidth',2.2,'HandleVisibility','off','Clipping','off');
    text(ax,left+.085,yy,labels{item},'Units','normalized',...
     'FontName','Times New Roman','FontSize',14,'VerticalAlignment','middle',...
     'Clipping','off');
   end
  end
 end
 set(fig,'PaperPositionMode','auto');
 temporary_png=[tempname,'.png'];print(fig,temporary_png,'-dpng','-r300');close(fig);
 movefile(temporary_png,target,'f');
end
end
