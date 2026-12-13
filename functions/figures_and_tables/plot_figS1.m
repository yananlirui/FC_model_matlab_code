function [fig,files,validation]=plot_figS1(output_folder,source_file)
% Current potential-future-pathogen Scheme B: nine upstream parameters, frozen rows only.
% No sampling, density fitting, model execution or independent gamma/tau_h draws.
% Historical MAT is read ONLY for six original reference-pathogen baselines.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'functions','parameter_preparation'));
if nargin<1||isempty(output_folder),output_folder=fullfile(root,'output');end
if nargin<2||isempty(source_file),source_file=fullfile(root,'working/reproducibility_release_20261212/job_inputs.mat');end
assert(isfolder(output_folder)&&isfile(source_file),'Existing output and frozen bank required.');
state=rng;source_sha=fc_project_files('fc_final_digest',source_file);a=load(source_file,'bank');bank=a.bank;S=bank.samples;
names={'incubation_days','k','pa','onset_to_admission_days','mild_stage_days','presevere_stage_days','T1_days','T2_days','q'};
assert(height(S)==10000&&isequal(S.Parameter_ID,(1:10000)')&&isequal(bank.parameter_names,names));
values=S{:,names};spec=bank.distribution_spec;assert(isequal(size(values),[10000,9])&&isequal(size(spec),[9,6]));
assert(all(isfinite(values),'all')&&all(values>=spec(:,1)'-1e-12,'all')&&all(values<=spec(:,3)'+1e-12,'all'));
ref_file=fullfile(root,'working/reproducibility_release_20261212/frozen_reference_baselines.mat');ref_sha=fc_project_files('fc_final_digest',ref_file);a=load(ref_file,'reference_profile');old=a.reference_profile;
assert(isequal(old.param_names,{'R0','ps','pa','k','1/delta','1/gamma','1/phi_H','1/tau_m','1/tau_p','1/tau_h'}));
reference=[old.baseline_matrix([5,4,3,7,8,9],:);bank.baseline_checks.T1_days';bank.baseline_checks.T2_days';bank.baseline_checks.q'];
[colors,pathogens]=fc_figure_support('fc_pathogen_colors');assert(isequal(string(bank.baseline_checks.Pathogen),pathogens'));
assert(isequal(size(reference),[9,4])&&all(isfinite(reference),'all'));
conditional_rows=nnz(bank.conditional.active);assert(conditional_rows==0&&isequal(S.T2_days,bank.conditional.T2_unconditional_same_uniform),'This accepted bank has no active T2 conditioning; review before using a different bank.');
titles={'A. 1/\delta','B. {\it k}','C. {\it p_a}','D. 1/\phi_H',...
 'E. 1/\tau_m','F. 1/\tau_p','G. {\it T}_1','H. {\it T}_2','I. Fatality among severe cases'};
xlabels={'Days','Dimensionless','Proportion','Days','Days','Days','Days','Days','Proportion'};
font='Times New Roman';fig=figure('Visible','off','Color','white','Units','centimeters','Position',[1,1,27,24]);
set(fig,'PaperUnits','centimeters','PaperSize',[27,24],'PaperPosition',[0,0,27,24],'PaperPositionMode','manual');
axs=gobjects(9,1);bars=gobjects(9,1);lines=gobjects(9,4);counts=zeros(9,30);edges=zeros(9,31);width=.27;axis_height=.23;left=[.065,.385,.705];bottom=[.700,.3825,.065];
for i=1:9
 row=ceil(i/3);col=mod(i-1,3)+1;ax=axes(fig,'Position',[left(col),bottom(row),width,axis_height]);axs(i)=ax;hold(ax,'on');
 set(ax,'FontName',font,'FontSize',10.5,'LineWidth',.8,'Box','off','TickDir','out','XGrid','off','YGrid','on','GridColor',[.85,.85,.85],'GridAlpha',.45);
 edges(i,:)=linspace(spec(i,1),spec(i,3),31);counts(i,:)=histcounts(values(:,i),edges(i,:));assert(sum(counts(i,:))==10000);
 bars(i)=histogram(ax,values(:,i),'BinEdges',edges(i,:),'FaceColor',[.32,.60,.79],'FaceAlpha',.82,'EdgeColor','white','LineWidth',.35);
 assert(isequal(bars(i).Values,counts(i,:)));ymax=max(counts(i,:))*1.16;
 for v=1:4
  lines(i,v)=line(ax,[reference(i,v),reference(i,v)],[0,ymax*.88],'Color',colors(v,:),'LineStyle','--','LineWidth',1.25);
  assert(isequal(lines(i,v).XData,[reference(i,v),reference(i,v)]));
 end
 pad=.045*(spec(i,3)-spec(i,1));xlim(ax,[min(spec(i,1),min(reference(i,:)))-pad,max(spec(i,3),max(reference(i,:)))+pad]);ylim(ax,[0,ymax]);
 title(ax,titles{i},'FontName',font,'FontSize',11.7,'FontWeight','bold','Interpreter','tex','HorizontalAlignment','left','Units','normalized','Position',[0,1.045,0]);
 xlabel(ax,xlabels{i},'FontName',font,'FontSize',12,'Interpreter','tex');ylabel(ax,'Count','FontName',font,'FontSize',11.5);
 hold(ax,'off');
end
leg=legend(axs(1),lines(1,:),cellstr(pathogens),'NumColumns',4,'Orientation','horizontal','Box','off','FontName',font,'FontSize',11,'Interpreter','none','AutoUpdate','off');leg.Units='normalized';drawnow;legend_position=leg.Position;legend_position(1)=(1-legend_position(3))/2;legend_position(2)=.973;leg.Position=legend_position;
drawnow;legend_position=leg.Position;legend_center_error=abs(legend_position(1)+legend_position(3)/2-.5);assert(legend_center_error<1e-8);for ii=1:9,for jj=1:4,assert(isequal(lines(ii,jj).Color,colors(jj,:)));end,end;positions=vertcat(axs.Position);assert(max(abs(positions(:,3)-width))<1e-12&&max(abs(positions(:,4)-axis_height))<1e-12);
% Validate actual text extents after rendering, not only nominal axis positions.
text_boxes=zeros(9,4);xlabel_boxes=zeros(9,4);ylabel_boxes=zeros(9,4);
for i=1:9
 ax=axs(i);ax.Title.Units='normalized';ax.XLabel.Units='normalized';ax.YLabel.Units='normalized';e=ax.Title.Extent;xe=ax.XLabel.Extent;ye=ax.YLabel.Extent;p=ax.Position;
 text_boxes(i,:)=[p(1)+e(1)*p(3),p(2)+e(2)*p(4),e(3)*p(3),e(4)*p(4)];
 xlabel_boxes(i,:)=[p(1)+xe(1)*p(3),p(2)+xe(2)*p(4),xe(3)*p(3),xe(4)*p(4)];
 ylabel_boxes(i,:)=[p(1)+ye(1)*p(3),p(2)+ye(2)*p(4),ye(3)*p(3),ye(4)*p(4)];
 assert(text_boxes(i,1)>0&&sum(text_boxes(i,[1,3]))<1&&sum(text_boxes(i,[2,4]))<legend_position(2)-.005,'Figure title exceeds panel/canvas boundary');
 if i>3,assert(sum(text_boxes(i,[2,4]))<xlabel_boxes(i-3,2)-.005,'Row text overlap');end
end
assert(isequal(state,rng)&&strcmp(source_sha,fc_project_files('fc_final_digest',source_file))&&strcmp(ref_sha,fc_project_files('fc_final_digest',ref_file)),'Frozen inputs or RNG changed');
files={fullfile(output_folder,'FigS1_Potential_future_pathogen_parameter_distributions.png')};exportgraphics(fig,files{1},'Resolution',400,'BackgroundColor','white','Padding',12);
validation=struct('status','PASS','layout',[3,3],'data_panels',9,'sample_rows',10000,'parameter_names',{names},'counts',counts,'bin_edges',edges,'reference_values',reference,'source_file',source_file,'source_sha256',source_sha,'reference_file',ref_file,'reference_sha256',ref_sha,'conditional_T2_rows',conditional_rows,'rng_unchanged',true,'source_unchanged',true,'new_random_draws',0,'derived_parameters_independently_drawn',false,'k_exact_zero_count',nnz(S.k==0),'reference_k_zeros',reference(2,1:2),'SARS1_T2_exact_reference',reference(8,4),'T2_PERT_maximum',spec(8,3),'axis_positions',positions,'rendered_title_boxes',text_boxes,'rendered_xlabel_boxes',xlabel_boxes,'rendered_ylabel_boxes',ylabel_boxes,'reference_colors',colors,'reference_pathogens',pathogens,'legend_position',legend_position,'legend_center_error',legend_center_error,'PNG_sha256',fc_project_files('fc_final_digest',files{1}));
fig.UserData=validation;fprintf('FIGS1_UNKNOWN_VIRUS_NINE_PARAMETERS_PASS\n%s\n',files{1});
end



