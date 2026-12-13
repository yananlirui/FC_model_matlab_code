function plot_fig4(mat_file,output_folder)
% Maintained formal-only entry: update the unique accepted PNG in place.
code=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(code,'parameter_preparation'));
if nargin<1,mat_file=[];end
[mat_file,~]=fc_project_files('fc_setup',mat_file);
if nargin<2||isempty(output_folder),output_folder=fullfile(fileparts(code),'output');end
fc_figure_support('fc_check_destination',output_folder,mat_file,false);
up_plot_fig4(mat_file,output_folder);
end


function up_plot_fig4(mat_file,output_folder)
% Maintained Fig 4 wrapper; unique formal name.
fc_figure_support('plot_acs_capacity_facets',mat_file,output_folder,'Fig4_ACS_effectiveness.png','reduction');
end
