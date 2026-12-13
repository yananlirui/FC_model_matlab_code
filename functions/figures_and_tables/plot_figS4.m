function result=plot_figS4(project,output_folder,report_folder)
% Current accepted quarter-day probabilities, no model execution or inference.
if nargin<1,project=fileparts(fileparts(fileparts(mfilename('fullpath'))));end
if nargin<2||isempty(output_folder),output_folder=fullfile(project,'output');end
if nargin<3||isempty(report_folder),report_folder=fullfile(project,'working/reports/figure_render_metadata');end
if ~isfolder(report_folder),mkdir(report_folder);end
mat=fullfile(project,'output/FC_model_final_results.mat');g=fc_figure_support('fc_final_fig5_grids',mat,[57 140 283 446 736]);
a=struct('R0',g.R,'severity',g.P,'capacities',g.H,'ACS',[0 .5]);
a.overload_probability=nan(10,10,2,5);a.reduction_pp=nan(10,10,5);
for j=1:5,a.overload_probability(:,:,:,j)=g.grids(j).probability/100;a.reduction_pp(:,:,j)=g.grids(j).reduction;end
a.avoiding_probability=1-a.overload_probability;
assert(all(a.avoiding_probability>=0&a.avoiding_probability<=1,'all'));
assert(max(abs(100*squeeze(a.avoiding_probability(:,:,2,:)-a.avoiding_probability(:,:,1,:))-a.reduction_pp),[],'all')<1e-11);
base=[239 245 250;214 230 242;182 211 233;134 185 219;75 151 202;0 114 189;8 69 120]/255;
a.colormap_RGB=interp1(linspace(0,1,7),base,linspace(0,1,256));
png=fullfile(output_folder,'FigS4_Probability_of_avoiding_hospital_overload.png');render=draw_existing(a,png);
result=struct('status','PASS','source',mat,'step_days',.25,'scenarios',1000,'pairs',500,'render',render);
f=fopen(fullfile(report_folder,'FigS4_current_validation.json'),'w');fprintf(f,'%s',jsonencode(result,PrettyPrint=true));fclose(f);
end

function render=draw_existing(a,png)
% Compact the row gaps and outer canvas without rescaling panels or fonts.
canvas=[37,33];cx=@(x)(40*x-1.7)/canvas(1);cy=@(y)(38*y)/canvas(2);cw=@(x)40*x/canvas(1);ch=@(y)38*y/canvas(2);
font='Times New Roman';f=figure('Visible','off','Color','w','Units','centimeters','Position',[1,1,canvas]);guard=onCleanup(@()close(f));
set(f,'PaperUnits','centimeters','PaperSize',canvas,'PaperPosition',[0,0,canvas],'PaperPositionMode','manual');
scale=1.60;left=cx([.120,.325,.555,.760]);bottom=cy([.700-3.3/38,.385-1.65/38,.070]);w=cw(.180);he=w*canvas(1)/canvas(2);pos=zeros(10,4);axes_handles=gobjects(2,5);
R=a.R0(:)';P=a.severity(:)';map=a.colormap_RGB;xt=1:.5:4;yt=0:20:100;
% Same index-coordinate transform as the existing matrices; no data interpolation.
xp=1+(xt-R(1))/(R(2)-R(1));yp=1+(yt-100*P(1))/(100*(P(2)-P(1)));
xr=[min(.5,min(xp)),max(10.5,max(xp))];yr=[min(.5,min(yp)),max(10.5,max(yp))];
for h=1:5
 row=ceil(h/2);group_col=mod(h-1,2);
 for ac=1:2
  k=(h-1)*2+ac;column=2*group_col+ac;ax=axes(f,'Position',[left(column),bottom(row),w,he]);axes_handles(ac,h)=ax;pos(k,:)=ax.Position;hold(ax,'on');colormap(ax,map);clim(ax,[0,100]);
  for ip=1:10,for ir=1:10,value=100*a.avoiding_probability(ip,ir,ac,h);patch(ax,ir+[-.5,.5,.5,-.5],ip+[-.5,-.5,.5,.5],value,'EdgeColor','none','CDataMapping','scaled','Tag','FigS4StoredCell','UserData',[ip,ir,ac,h]);end,end
  set(ax,'XLim',xr,'YLim',yr,'YDir','normal','XTick',xp,'XTickLabel',compose('%.1f',xt),'XTickLabelRotation',0,'YTick',yp,'YTickLabel',compose('%g',yt),'FontName',font,'FontSize',11*scale,'LineWidth',.8,'TickDir','out','Box','off','Layer','top');
  text(ax,.5,1.035,sprintf('%g%% ACS capacity',100*a.ACS(ac)),'Units','normalized','FontName',font,'FontSize',11*scale,'HorizontalAlignment','center','VerticalAlignment','bottom','Clipping','off');
 end
end
% Explicit scale axes prevent automatic tick relocation at enlarged font sizes.
cb=axes(f,'Position',[cx(.555),cy(.145),cw(.385),ch(.022)]);
imagesc(cb,[0,100],[0,1],repmat(linspace(0,100,256),2,1));colormap(cb,map);clim(cb,[0,100]);
set(cb,'XLim',[0,100],'YLim',[0,1],'XTick',0:20:100,'YTick',[],'XAxisLocation','bottom','XTickLabelRotation',0,'FontName',font,'FontSize',11*scale,'TickDir','out','LineWidth',.8,'Box','on','Layer','top');
for ac=1:2,for h=1:5,axes_handles(ac,h).Position=pos((h-1)*2+ac,:);end,end
for h=1:5
 row=ceil(h/2);group_col=mod(h-1,2);x=left(1+2*group_col);groupwidth=left(2+2*group_col)+w-x;
 annotation(f,'textbox',[x-cw(.008),bottom(row)+he+ch(.028),groupwidth+cw(.016),ch(.026)],'String',sprintf('%c. %d beds per 100,000 population','A'+h-1,a.capacities(h)),'FontName',font,'FontSize',12*scale,'FontWeight','bold','HorizontalAlignment','center','VerticalAlignment','middle','EdgeColor','none','Interpreter','none');
end
overlay=axes(f,'Position',[0,0,1,1],'Visible','off','HitTest','off');
text(overlay,cx(.067),cy(.51-1.65/38),'Proportion of severe cases (%)','Rotation',90,'FontName',font,'FontSize',14*scale,'HorizontalAlignment','center','VerticalAlignment','middle');
text(overlay,cx(.530),cy(.021),'Basic reproduction number (R_0)','FontName',font,'FontSize',14*scale,'Interpreter','tex','HorizontalAlignment','center','VerticalAlignment','middle');
text(overlay,cx(.7475),cy(.207),{'Probability of avoiding','hospital overload (%)'},'FontName',font,'FontSize',13*scale,'HorizontalAlignment','center','VerticalAlignment','middle','Interpreter','none');
drawnow;cells=findall(f,'Type','patch','Tag','FigS4StoredCell');assert(numel(cells)==1000);
for j=1:numel(cells),u=cells(j).UserData;assert(cells(j).CData==100*a.avoiding_probability(u(1),u(2),u(3),u(4)));end
for j=1:numel(axes_handles),assert(isequal(axes_handles(j).CLim,[0,100])&&isequal(axes_handles(j).XLim,xr)&&isequal(axes_handles(j).YLim,yr)&&isequal(colormap(axes_handles(j)),map));end
print(f,png,'-dpng','-r400');info=imfinfo(png);
% MATLAB normalizes axes positions; allow only roundoff at double precision.
assert(all(abs(pos(:,3)-w)<32*eps)&&all(abs(pos(:,4)-he)<32*eps)&&all(abs(pos(9,1:2)-[left(1),bottom(3)])<32*eps));
render=struct('layout',[4,4,2],'canvas_cm',canvas,'axes_positions',pos,'xlim',xr,'ylim',yr,'R0_ticks',xt,'severity_percent_ticks',yt,'colormap_RGB',map,'color_limits',[0,100],'PNG_dpi',400,'PNG_pixels',[info.Width,info.Height],'font',font,'font_scale',scale,'tick_font_size',11*scale,'group_title_font_size',12*scale,'axis_title_font_size',14*scale,'colorbar_title_font_size',13*scale,'heatmap_side_cm',w*canvas(1),'heatmap_area_change_vs_preceding_percent',0,'vertical_axes_gap',bottom(1)-bottom(2)-he,'vertical_axes_gap_cm',(bottom(1)-bottom(2)-he)*canvas(2),'Y_title_x',cx(.067),'right_heatmap_margin_cm',(1-left(4)-w)*canvas(1),'outer_canvas_trim_left_top_right_bottom_cm',[1.7,1.7,1.3,0],'exploratory_banner',false,'panel_letters','ABCDE','panel_mapping','A/B row1; C/D row2; E row3 left; each group ACS0 left and ACS50 right','colorbar_position',cb.Position,'same_heatmap_dimensions',true,'third_row_left_aligned',true,'overall_title',false,'grid_values_verified',1000,'data_interpolation',false);
end



