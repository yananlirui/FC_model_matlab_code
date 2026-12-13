function plot_figS2(mat_file,output_folder)
% Formal four-capacity parameter-substitution figure.
code=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(code,'parameter_preparation'));
if nargin<1,mat_file=[];end
[mat_file,~]=fc_project_files('fc_setup',mat_file);
if nargin<2||isempty(output_folder),output_folder=fullfile(fileparts(code),'output');end
fc_figure_support('fc_check_destination',output_folder,mat_file,false);
fc_figure_support('up_plot_group',mat_file,output_folder,'appendix');
end



