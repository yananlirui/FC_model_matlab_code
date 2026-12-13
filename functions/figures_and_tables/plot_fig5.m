function plot_fig5(mat_file,output_folder,resolution,report_folder)
% Unique maintained Fig5 PNG; published MAT is read-only.
code=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(code,'parameter_preparation'));
if nargin<1,mat_file=[];end
[mat_file,~]=fc_project_files('fc_setup',mat_file);
if nargin<2||isempty(output_folder),output_folder=fullfile(fileparts(code),'output');end
if nargin<3,resolution=600;end
if nargin<4||isempty(report_folder),report_folder=fullfile(fileparts(code),'working','reports','figure_render_metadata');end
if ~isfolder(report_folder),mkdir(report_folder);end
palette=[239,245,250;214,230,242;182,211,233;134,185,219;75,151,202;0,114,189;8,69,120]/255;
options=struct('Candidate',true,'Round3',true,'FinalLayout',true,...
 'EdgesPP',[1,5,10,20,30,40,Inf],'Palette',palette,'Resolution',resolution,...
 'OutputName','Fig5_Future_pathogens.png','ExportPDF',false,'DetailsFolder',report_folder);
fc_figure_support('fc_check_destination',output_folder,mat_file,false);
up_plot_fig5(mat_file,output_folder,false,options);
end


function up_plot_fig5(mat_file,root,include_supplements,options)
if nargin<3,include_supplements=false;end
if nargin<4
 plot_fig5(mat_file,root);
 if ~include_supplements,return;end
 options=struct('SkipMain',true);
end
% Actual grid cells only. Class limits cover the new results without clipping.
a=fc_figure_support('fc_final_fig5_grids',mat_file,[57,140,283,446,736]);R=a.R(:)';P=100*a.P(:)';
G=arrayfun(@(g)g.reduction,a.grids,'UniformOutput',false);mx=max(cellfun(@(g)max(g,[],'all'),G));
top=max(1,min(100,10*ceil(mx/10)));edges=unique([0,1,5,10,20,40,top]);edges=edges(edges<=top);assert(edges(end)>=mx);
if isfield(options,'EdgesPP'),edges=options.EdgesPP;assert(all(diff(edges)>0)&&edges(end)>=mx);end
labels=cell(1,numel(edges));labels{1}='\leq0';
for j=2:numel(edges),labels{j}=sprintf('>%g-%g',edges(j-1),edges(j));end
output_name='Fig5_Future_pathogens.png';if isfield(options,'OutputName'),output_name=options.OutputName;end
if ~isfield(options,'SkipMain')||~options.SkipMain
 draw_main_grid(mat_file,G,R,P,edges,fullfile(root,output_name),options);
end
if ~include_supplements,return;end
% Original probabilities are retained as discrete grid supplements too.
a=fc_figure_support('fc_final_fig5_grids',mat_file); % Explicitly retain the accepted283/736 supplements.
M={a.grids(1).probability(:,:,1),a.grids(1).probability(:,:,2),a.grids(2).probability(:,:,1),a.grids(2).probability(:,:,2)};
tt={'A. 283 beds/100,000; ACS 0%','B. 283 beds/100,000; ACS 50%','C. 736 beds/100,000; ACS 0%','D. 736 beds/100,000; ACS 50%'};
pe=0:10:100;pl=[{'0'},arrayfun(@(j)sprintf('>%g-%g',pe(j-1),pe(j)),2:numel(pe),'UniformOutput',false)];
draw_cells(M,R,P,pe,pl,tt,fullfile(root,'Supp_Future_pathogen_probabilities.png'),true);
M={a.grids(1).lower,a.grids(1).upper,a.grids(2).lower,a.grids(2).upper};mm=max(cellfun(@(g)max(g,[],'all'),M));ee=unique([edges,min(100,10*ceil(mm/10))]);
ll=cell(1,numel(ee));ll{1}='\leq0';for j=2:numel(ee),ll{j}=sprintf('>%g-%g',ee(j-1),ee(j));end
tt={'A. 283 beds; lower 95% MC limit','B. 283 beds; upper 95% MC limit','C. 736 beds; lower 95% MC limit','D. 736 beds; upper 95% MC limit'};
draw_cells(M,R,P,ee,ll,tt,fullfile(root,'Supp_Future_pathogen_intervals.png'),false);
end
function draw_cells(G,R,P,edges,labels,titles,file,probability)
palette=[242,242,242;226,242,239;180,221,213;121,194,181;57,157,144;17,118,111;3,74,80]/255;
cmap=interp1(linspace(0,1,7),palette,linspace(0,1,numel(edges)));n=numel(G);rows=ceil(n/2);
f=figure('Visible','off','Color','w','Units','centimeters','Position',[2,2,35,17.5*rows]);c=onCleanup(@()close(f));
xe=[R(1)-diff(R(1:2))/2,(R(1:end-1)+R(2:end))/2,R(end)+diff(R(end-1:end))/2];
ye=[max(0,P(1)-diff(P(1:2))/2),(P(1:end-1)+P(2:end))/2,min(100,P(end)+diff(P(end-1:end))/2)];
for k=1:n
 row=ceil(k/2);col=mod(k-1,2);height=.70/rows;bottom=.15+(rows-row)*.84/rows;
 ax=axes(f,'Position',[.08+col*.385,bottom,.34,height]);hold(ax,'on');g=G{k};cls=zeros(10);
 for j=1:numel(edges)
  if j==1,mask=g<=edges(j);else,mask=g>edges(j-1)&g<=edges(j);end
  cls(mask)=j;
 end
 assert(all(cls>0,'all'),'FinalPlot:Range','A grid value is outside the color classes');
 for ip=1:10
  for ir=1:10,patch(ax,xe([ir,ir+1,ir+1,ir]),ye([ip,ip,ip+1,ip+1]),cmap(cls(ip,ir),:),'EdgeColor','none');end
 end
 [rr,cc]=find(g<0);for j=1:numel(rr),plot(ax,R(cc(j)),P(rr(j)),'kx','MarkerSize',6,'LineWidth',1.1);end
 set(ax,'FontName','Times New Roman','FontSize',12.32,'LineWidth',1,'Box','off','TickDir','out','Layer','top','XLim',[xe(1),xe(end)],'YLim',[ye(1),ye(end)],'XTick',[1.25,1.5,2,2.5,3,3.5,3.7],'YTick',0:20:100,'XGrid','off','YGrid','off');
 xlabel(ax,'Basic reproduction number (R_0)','FontSize',14.3);if col==0,ylabel(ax,'Proportion of severe cases (%)','FontSize',14.3);end
 t=title(ax,titles{k},'FontSize',13.5,'FontWeight','bold','Interpreter','none');t.Units='normalized';t.Position=[0,1.045,0];t.HorizontalAlignment='left';
 colormap(ax,cmap);clim(ax,[.5,numel(edges)+.5]);
 if k==n
  cb=colorbar(ax,'Position',[.845,.15,.02,.70]);cb.Ticks=1:numel(edges);cb.TickLabels=labels;cb.FontName='Times New Roman';cb.FontSize=12.32;
  if probability,cb.Label.String='Hospital overload probability (%)';else,cb.Label.String='Reduction in overload probability (percentage points)';end
  cb.Label.FontSize=14.3;ax.Position=[.08+col*.385,bottom,.34,height];
 end
end
exportgraphics(f,file,'Resolution',300,'BackgroundColor','white','Padding',42);
end
function draw_main_grid(mat_file,G,R,P,edges,file,options)
% Five observed10x10 grids, no interpolation or numerical-range extrapolation.
beds=[57,140,283,446,736];
assert(numel(G)==5&&numel(R)==10&&numel(P)==10&&all(diff(R)>0)&&all(diff(P)>0));
assert(numel(edges)==7);
palette=[242,242,242;228,239,247;190,217,237;134,185,219;75,151,202;0,114,189;8,69,120]/255;
labels={'(-\infty, 0]','(0, 1]','(1, 5]','(5, 10]','(10, 20]','(20, 40]','(40, 70]'};
font='Times New Roman';tick=19.5;heading=22;subheading=heading*.825;axis_label=22.5;
legend_heading=20;legend_body=18.5;resolution=300;show_negative=true;candidate=false;final_layout=isfield(options,'FinalLayout')&&options.FinalLayout;round3=isfield(options,'Round3')&&options.Round3;
if isfield(options,'Candidate'),candidate=options.Candidate;end
if candidate
 tick=19.5*1.15;heading=22*1.10;subheading=22*.825*1.10;axis_label=22.5*1.12;
 legend_heading=20*1.12;legend_body=18.5*1.15;show_negative=false;
 labels=cell(1,7);labels{1}=sprintf('\\leq %g',edges(1));
 for j=2:7,labels{j}=sprintf('(%g, %g]',edges(j-1),edges(j));end
end
if round3,labels{7}='> 40';end
if isfield(options,'Palette'),palette=options.Palette;assert(isequal(size(palette),[7,3]));end
if isfield(options,'Resolution'),resolution=options.Resolution;end
sz=[44,31];if final_layout,sz(2)=30.1;end;pixels=round(sz/2.54*resolution);
f=figure('Visible','off','Color','white','Units','centimeters','Position',[2,2,sz]);guard=onCleanup(@()close(f));
positions=[.067,.565,.258,.325;.387,.565,.258,.325;.707,.565,.258,.325;...
 .067,.115,.258,.325;.387,.115,.258,.325];
if candidate,positions(:,1)=[.067;.398;.717;.067;.398];end
if final_layout
 positions(:,1)=[.073;.404;.717;.073;.404];
 positions(:,2)=[16.9;16.9;16.9;3.2;3.2]/sz(2);
 positions(:,4)=10.075/sz(2);
end
capacity_names={'Low hospital bed capacity','Low-middle hospital bed capacity',...
 'Moderate hospital bed capacity','Moderate-high hospital bed capacity','High hospital bed capacity'};
B=fc_figure_support('fc_final_table',mat_file,'Fig5_Reduction');assert(height(B)==500);
requested_heading=heading;
if candidate
 % Slight anchor adjustments retain all five axes sizes/ratios, not compression.
 % Fit the enlarged common title size to real glyph extents; never reduce body fonts.
 fit=1;
 for k=1:5
  pa=axes(f,'Position',[0,0,1,1],'Visible','off');probe=text(pa,0,0,sprintf('%c. %s','A'+k-1,capacity_names{k}),...
   'FontName',font,'FontSize',heading,'FontWeight','bold','Interpreter','none','Visible','off');
  probe.Units='centimeters';drawnow;
  if mod(k,3)==0,room=(1-positions(k,1))*sz(1)-.12;else,room=.331*sz(1)-.15;end
  fit=min(fit,room/probe.Extent(3));delete(pa);
 end
 heading=heading*min(1,fit*.995);assert(heading>=22*1.075,'Fig5:TitleFit','Enlarged titles need additional space.');
end
% Use actual sampled centers; fewer repeated x labels retain publication readability.
xindices=[1,3,5,7,10];axes_handles=gobjects(5,1);title_top=zeros(5,1);
for k=1:5
 a=axes(f,'Position',positions(k,:));axes_handles(k)=a;hold(a,'on');g=G{k};cls=zeros(10);counts=zeros(1,7);
 for j=1:7
  if j==1,mask=g<=edges(j);else,mask=g>edges(j-1)&g<=edges(j);end
  cls(mask)=j;counts(j)=sum(mask,'all');
 end
 assert(all(cls>0,'all')&&sum(counts)==100);
 for ip=1:10
  for ir=1:10
   q=B(B.hospital_beds_per_100k==beds(k)&B.basic_reproduction_number==R(ir)&...
    abs(100*B.severe_case_proportion-P(ip))<1e-10,:);
   assert(height(q)==1&&q.reduction_pp==g(ip,ir));
   patch(a,ir+[-.5,.5,.5,-.5],ip+[-.5,-.5,.5,.5],palette(cls(ip,ir),:),'EdgeColor','none','Tag','Fig5GridCell');
  end
 end
 if show_negative,[rr,cc]=find(g<0);else,rr=[];cc=[];end
 for j=1:numel(rr)
  plot(a,cc(j),rr(j),'kx','MarkerSize',8,'LineWidth',1.35);
  q=B(B.hospital_beds_per_100k==beds(k)&B.basic_reproduction_number==R(cc(j))&...
   abs(100*B.severe_case_proportion-P(rr(j)))<1e-10,:);
  fprintf('NEGATIVE_POINT id=%s beds=%g R0=%.17g ps=%.17g reduction_pp=%.17g lower_pp=%.17g upper_pp=%.17g\n',...
   q.condition_id,beds(k),R(cc(j)),P(rr(j))/100,q.reduction_pp,q.lower_pp,q.upper_pp);
 end
 set(a,'XLim',[.5,10.5],'YLim',[.5,10.5],'XTick',xindices,'YTick',1:10,...
  'XTickLabel',compose('%.2f',R(xindices)),'YTickLabel',compose('%.1f',P),...
  'FontName',font,'FontSize',tick,'LineWidth',1,'Box','off','TickDir','out','Layer','top',...
  'XGrid','off','YGrid','off','XMinorGrid','off','YMinorGrid','off');
 if round3
  % Tick locations are the exact affine transform of physical parameter values.
  xt=1.0:.5:3.5;yt=0:20:100;
  if final_layout,xt=1.0:.5:4.0;end
  set(a,'XLim',[-.15,10.5],'XTick',1+(xt-R(1))/(R(2)-R(1)),...
   'XTickLabel',compose('%.1f',xt),'YTick',1+(yt-P(1))/(P(2)-P(1)),...
   'YTickLabel',compose('%g',yt));
  if final_layout,a.XLim=[-.15,1+(4-R(1))/(R(2)-R(1))];end
 end
 if ~ismember(k,[1,4]),a.YTickLabel=[];end
 t=title(a,sprintf('%c. %s','A'+k-1,capacity_names{k}),...
  'FontName',font,'FontSize',heading,'FontWeight','bold','Interpreter','none');
 t.Units='centimeters';t.HorizontalAlignment='left';t.VerticalAlignment='bottom';
 sub=text(a,0,positions(k,4)*sz(2)+.18,sprintf('%g beds per 100,000 population',beds(k)),...
  'Units','centimeters','FontName',font,'FontSize',subheading,'FontWeight','normal','Interpreter','none',...
  'HorizontalAlignment','left','VerticalAlignment','bottom','Clipping','off');
 probe=text(a,0,0,capacity_names{k},'Units','centimeters','FontName',font,...
  'FontSize',heading,'FontWeight','bold','Visible','off');
 drawnow;indent=t.Extent(3)-probe.Extent(3);delete(probe);assert(indent>0);sub.Position(1)=indent;
 se=sub.Extent;sub.Position(2)=sub.Position(2)+positions(k,4)*sz(2)+.18-se(2);
 se=sub.Extent;te=t.Extent;t.Position=[0,t.Position(2)+se(2)+se(4)+.12-te(2),0];
 drawnow;te=t.Extent;title_top(k)=positions(k,2)*sz(2)+te(2)+te(4);
 assert(title_top(k)<sz(2)-.25,'Fig5:Clipping','Title exceeds canvas.');
 if candidate
  if mod(k,3)==0,title_room=(1-positions(k,1))*sz(1)-.12;else,title_room=.331*sz(1)-.15;end
 else
  if mod(k,3)==0,title_room=(1-positions(k,1))*sz(1)-.25;else,title_room=.32*sz(1)-.35;end
 end
 assert(te(3)<title_room,'Fig5:Clipping','Panel title reaches adjacent title or canvas edge.');
 fprintf('FIG5_AUDIT beds=%g min=%.17g max=%.17g negative=%d zero=%d counts=%s\n',...
  beds(k),min(g,[],'all'),max(g,[],'all'),sum(g<0,'all'),sum(g==0,'all'),mat2str(counts));
end
assert(all(title_top(4:5)<positions(1,2)*sz(2)-1),'Fig5:Spacing','Lower titles overlap upper axes.');
% Sixth region is reserved entirely for the one shared discrete color scale.
lp=[.707,.115,.258,.325];if candidate,lp=[.717,.075,.258,.42];end
if round3,lp=[.700,.075,.292,.42];end
a=axes(f,'Position',lp,'Visible','off');hold(a,'on');xlim(a,[0,1]);ylim(a,[0,1]);
if candidate
 draw_candidate_scale(a,sz,lp,palette,labels,font,legend_heading,tick,legend_body,round3);
else
text(a,0,.98,{'Reduction in overload probability','(percentage points)'},'Units','normalized',...
 'FontName',font,'FontSize',20,'FontWeight','bold','VerticalAlignment','top','Interpreter','none');
colormap(a,palette);clim(a,[.5,7.5]);
cb=colorbar(a,'Position',[.742,.196,.024,.180]);cb.Ticks=1:7;cb.TickLabels=labels;
cb.TickLabelInterpreter='tex';cb.FontName=font;cb.FontSize=tick;cb.LineWidth=.9;cb.AxisLocation='in';a.Position=lp;
text(a,0,.20,{'ACS capacity: 50% of','traditional hospital capacity'},'Units','normalized',...
 'FontName',font,'FontSize',18.5,'FontWeight','normal','VerticalAlignment','top','Interpreter','none');
plot(a,.025,.015,'kx','MarkerSize',8,'LineWidth',1.35);
text(a,.075,.015,'Negative point estimate','Units','normalized','FontName',font,'FontSize',18.5,...
 'VerticalAlignment','middle','Interpreter','none');
end
xlabel_text='Basic reproduction number ({\it R}_0)';
if final_layout,xlabel_text='Basic reproduction number (R_0)';end
xlabel_box=[0,.022,1,.046];if final_layout,xlabel_box=[0,.007,1,.045];end
annotation(f,'textbox',xlabel_box,'String',xlabel_text,...
 'FontName',font,'FontSize',axis_label,'FontWeight','normal','Interpreter','tex','LineStyle','none',...
 'HorizontalAlignment','center','VerticalAlignment','middle','Margin',0);
ylpos=[.005,.115,.025,.775];if candidate,ylpos(1)=0;end
a=axes(f,'Position',ylpos,'Visible','off');
text(a,.5,.5,'Proportion of severe cases (%)','Units','normalized','Rotation',90,...
 'FontName',font,'FontSize',axis_label,'FontWeight','normal','HorizontalAlignment','center',...
 'VerticalAlignment','middle','Clipping','off');
drawnow;
set(f,'PaperUnits','inches','PaperPosition',[0,0,pixels/resolution],'PaperSize',pixels/resolution,'InvertHardcopy','off');
print(f,file,'-dpng',sprintf('-r%d',resolution));
% PNG-only publication export; PDF generation disabled by user.
if candidate
 assert(numel(findall(f,'Type','patch','Tag','Fig5GridCell'))==500);
 assert(isempty(findall(f,'Type','line','Marker','x')),'Fig5:Markers','Candidate must contain no x markers.');
 if round3
  for k=2:5
   assert(isequal(axes_handles(k).XLim,axes_handles(1).XLim));
   assert(isequal(axes_handles(k).XTick,axes_handles(1).XTick));
   assert(isequal(axes_handles(k).YLim,axes_handles(1).YLim));
   assert(isequal(axes_handles(k).YTick,axes_handles(1).YTick));
  end
 end
 details=struct('round3',round3,'x_limits_grid_units',axes_handles(1).XLim,...
  'y_limits_grid_units',axes_handles(1).YLim,'x_ticks_grid_units',axes_handles(1).XTick,...
  'y_ticks_grid_units',axes_handles(1).YTick,'R0_centers',R,'severity_percent_centers',P,...
  'candidate',true,'upper_bounds_pp',edges,'palette',palette,'canvas_cm',sz,'axes_positions',positions,...
  'axes_size_unchanged',all(abs(positions(:,3)*sz(1)-11.352)<1e-10 & abs(positions(:,4)*sz(2)-10.075)<1e-10),'tick_font',tick,'title_font',heading,...
  'requested_title_font',requested_heading,'subtitle_font',subheading,'axis_title_font',axis_label,'scale_title_font',legend_heading,...
  'scale_numbers_font',tick,'ACS_legend_font',legend_body,'negative_markers',0,'grid_cells',500,'resolution_dpi',resolution,...
  'fonts_at_180mm',struct('title',heading*18/44,'tick',tick*18/44,'axis_title',axis_label*18/44));
 [~,name]=fileparts(file);fid=fopen(fullfile(options.DetailsFolder,[name,'_render_details.json']),'w');assert(fid>0);fwrite(fid,jsonencode(details),'char');fclose(fid);
end
fprintf('FIG5_FIVE_CAPACITIES:500 actual cells;1000 scenarios;10000000 accepted simulations; no interpolation.\n');
fprintf('FIG5_X_CENTERS %s; PS_PERCENT_CENTERS %s\n',mat2str(R,17),mat2str(P,17));
fprintf('FIG5_PUBLICATION_FONTS_AT_180MM title=%.3fpt tick=%.3fpt label=%.3fpt\n',...
 heading*18/44,tick*18/44,axis_label*18/44);
end
function draw_candidate_scale(a,sz,lp,palette,labels,font,title_font,number_font,body_font,round3)
% All heights measured in physical centimetres; center the legend as one block.
W=lp(3)*sz(1);H=lp(4)*sz(2);xlim(a,[0,W]);ylim(a,[0,H]);
headlines={'Reduction in','overload probability','(percentage points)'};
if round3,headlines={'Reduction in overload probability','(percentage points)'};end
head=text(a,0,0,headlines,...
 'FontName',font,'FontSize',title_font,'FontWeight','bold','Interpreter','none','VerticalAlignment','bottom');
footer=text(a,0,0,{'ACS capacity: 50% of','traditional hospital capacity.'},...
 'FontName',font,'FontSize',body_font,'Interpreter','none','VerticalAlignment','bottom');
if round3,footer.String='';footer.Visible='off';end
numbers=gobjects(7,1);
for j=1:7,numbers(j)=text(a,0,0,labels{j},'FontName',font,'FontSize',number_font,'Interpreter','tex','VerticalAlignment','middle');end
drawnow;he=head.Extent;fe=footer.Extent;ne=vertcat(numbers.Extent);
row_height=max(ne(:,4))+.015;head_gap=.28;foot_gap=.34;
if round3,fe=[0,0,0,0];foot_gap=0;end
block_height=he(4)+head_gap+7*row_height+foot_gap+fe(4);
fprintf('SCALE_MEASURE head=%g foot=%g row=%g total=%g H=%g\n',he(4),fe(4),row_height,block_height,H);assert(block_height<=H-.08,'Fig5:ScaleFit','Legend does not fit without decreasing font sizes.');
left=0;bottom=(H-block_height)/2;foot_bottom=bottom;
footer.Position(1)=left;footer.Position(2)=footer.Position(2)+foot_bottom-fe(2);
bar_bottom=foot_bottom+fe(4)+foot_gap;bar_left=.90;bar_width=1.05;
for j=1:7
 y=bar_bottom+(j-1)*row_height;
 patch(a,bar_left+[0,bar_width,bar_width,0],y+[0,0,row_height,row_height],palette(j,:),...
  'EdgeColor','none','Tag','Fig5ScaleCell');
 numbers(j).Position=[bar_left+bar_width+.28,y+row_height/2,0];
end
head_bottom=bar_bottom+7*row_height+head_gap;head.Position(1)=left;head.Position(2)=head.Position(2)+head_bottom-he(2);
drawnow;he=head.Extent;fe=footer.Extent;ne=vertcat(numbers.Extent);
assert(he(1)+he(3)<W+.02&&fe(1)+fe(3)<W+.02&&all(ne(:,1)+ne(:,3)<W));
assert(he(2)+he(4)<H&&(round3||fe(2)>0)&&he(2)>bar_bottom+7*row_height);
assert(all(ne(2:end,2)>ne(1:end-1,2)+ne(1:end-1,4)),'Fig5:ScaleOverlap','Scale labels overlap.');
fprintf('CANDIDATE_SCALE_CM row_height=%.8g head_gap=%.8g foot_gap=%.8g block=%.8g available=%.8g\n',row_height,head_gap,foot_gap,block_height,H);
end
