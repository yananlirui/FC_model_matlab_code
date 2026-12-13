function plot_figS3(mat_file,output_folder)
% Formal avoiding-overload figure, using the common Fig 4 layout.
code=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(code,'parameter_preparation'));
if nargin<1,mat_file=[];end
[mat_file,~]=fc_project_files('fc_setup',mat_file);
if nargin<2||isempty(output_folder),output_folder=fullfile(fileparts(code),'output');end
fc_figure_support('fc_check_destination',output_folder,mat_file,false);
up_plot_figS3(mat_file,output_folder);
end


function up_plot_figS3(mat_file,output_folder)
% Accepted overload-probability complement, including genuine baseline.
fc_figure_support('plot_acs_capacity_facets',mat_file,output_folder,'FigS3_ACS_avoiding_overload.png','avoiding');
end
