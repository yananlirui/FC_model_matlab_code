function FC_model_initialization_export(initialization_file,fig3_file,output_dir)
% Append initialization summaries to the Fig3 workbook and merged result file.
init=load(initialization_file);ref=load(fig3_file);target=output_dir;
assert(all(init.completed)&&isequaln(init.sampling_audit,ref.audit));
assert(init.run_config.NS==ref.config.NS);
names={'H1N1pdm09','Ebola','SARS-CoV-2','SARS-CoV-1'};NS=init.run_config.NS;rows=cell(0,24);
for v=1:4
 h=init.run_config.h_indices(v);beds=init.run_config.Cap_H(h);
 b=find(ismember(ref.queue,[v,h,1,2],'rows'));f=find(ismember(ref.queue,[v,h,14,2],'rows'));
 assert(isscalar(b)&&isscalar(f));reference=double(ref.O(:,b))-double(ref.O(:,f));
 for ci=0:4
  if ci==0
   n=100000;e0=20;pb=double(ref.O(:,b));pi=double(ref.O(:,f));
   db=double(ref.D(:,b));di=double(ref.D(:,f));
   ib=double(ref.I(:,b));ii=double(ref.I(:,f));group='Reference';
  else
   n=init.run_config.settings(ci,1);e0=init.run_config.settings(ci,2);
   jb=find(ismember(init.queue,[v,ci,1],'rows'));jf=find(ismember(init.queue,[v,ci,2],'rows'));
   assert(isscalar(jb)&&isscalar(jf));pb=double(init.O(:,jb));pi=double(init.O(:,jf));
   db=double(init.D(:,jb));di=double(init.D(:,jf));ib=double(init.I(:,jb));ii=double(init.I(:,jf));
   if ci<=2,group='Initial_exposed';else,group='Population_fixed_fraction';end
  end
  effect=pb-pi;change=effect-reference;es=std(effect)/sqrt(NS);cs=std(change)/sqrt(NS);
  dd=db-di;ds=std(dd)/sqrt(NS);actualbeds=beds*n/1e5;
  rows(end+1,:)={names{v},group,n,e0,100*e0/n,beds,actualbeds,actualbeds*(1-.714),NS,...
   mean(pb)*100,mean(pi)*100,mean(effect)*100,(mean(effect)-1.96*es)*100,(mean(effect)+1.96*es)*100,...
   mean(change)*100,(mean(change)-1.96*cs)*100,(mean(change)+1.96*cs)*100,mean(db),mean(di),mean(dd),...
   mean(dd)-1.96*ds,mean(dd)+1.96*ds,mean(ib)/n*100,mean(ii)/n*100}; %#ok<AGROW>
 end
end
Initialization=cell2table(rows,'VariableNames',{'Pathogen','Group','Population','InitialExposed','InitialExposedPercent',...
 'BedsPer100k','TotalHospitalBeds','AvailableHospitalBeds','Samples','BaselineOverloadPercent','InterventionOverloadPercent',...
 'BenefitPP','BenefitMCLower','BenefitMCUpper','ChangeFromReferencePP','ChangeMCLower','ChangeMCUpper',...
 'BaselineMeanDays','InterventionMeanDays','DaysReduced','DaysReducedMCLower','DaysReducedMCUpper',...
 'BaselineAttackPercent','InterventionAttackPercent'});
writetable(Initialization,fullfile(target,'Fig3_Tables.xlsx'),'Sheet','Initialization');
save(fullfile(target,'Fig3_Merged_Results.mat'),'Initialization','-append');
fprintf('INITIALIZATION_EXPORT_COMPLETE\n');
end
