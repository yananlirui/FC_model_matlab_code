% FC_model_main: current frozen-release workflow.
% Running this file redraws saved results. No parameter draws or simulations
% occur by default; model reproduction requires an explicit action.
% Parameter preparation, model execution/statistics, and presentation live in
% the three flat functions directories. Historical launchers are archived.
% Current results use a 1/4-day step and frozen empirical-Beta occupancy.
% See README.md for saved-result replay and controlled task reproduction.

%% S0. Set up the run
% Choose in the Command Window before running this file:
%   FC_MODEL_MODE = 'plot';       % saved data -> figures/workbook (default)
%   FC_MODEL_MODE = 'simulate';   % frozen inputs -> NEW simulation results
% Simulation mode also requires an explicit destination and full-run consent:
%   FC_MODEL_SIMULATION_SPEC = struct('destination','D:/FC_model_new_run', ...
%       'confirm_full_run',true,'workers',0);
% workers=0 uses serial computation; a positive count requests a local pool.
% Selecting simulate without confirm_full_run=true only prints the run plan.

% Default: reproduce saved figures, never silently run a propagation model.
entry_root=fileparts(mfilename('fullpath'));
addpath(fullfile(entry_root,'functions','parameter_preparation'),fullfile(entry_root,'functions','model_execution'));
if exist('FC_MODEL_MODE','var')&&~isempty(FC_MODEL_MODE)
 switch validatestring(char(FC_MODEL_MODE),{'plot','simulate'})
  case 'plot',FC_MODEL_ACTION='plot_completed_results';
  case 'simulate',FC_MODEL_ACTION='simulate_results';
 end
end
if ~exist('FC_MODEL_ACTION','var')||isempty(FC_MODEL_ACTION)
 FC_MODEL_ACTION='plot_completed_results';
 fprintf('FC_model: reproducing saved results; no propagation simulations or parameter draws.\n');
end
switch char(FC_MODEL_ACTION)
 case 'simulate_results'
  if ~exist('FC_MODEL_SIMULATION_SPEC','var'),FC_MODEL_SIMULATION_SPEC=struct;end
  FC_MODEL_SIMULATION_REPORT=run_simulations(entry_root,FC_MODEL_SIMULATION_SPEC);
  return
 case 'reproduce_frozen_task'
  assert(exist('FC_MODEL_REPRODUCE_SPEC','var')==1,'Provide an explicit frozen task and parameter IDs.');
  FC_MODEL_REPRODUCED=run_frozen_task(entry_root,FC_MODEL_REPRODUCE_SPEC);
  return
 case 'plot_completed_results'
  addpath(fullfile(entry_root,'functions','figures_and_tables'));
  current_mat=fullfile(entry_root,'output','FC_model_final_results.mat');
  assert(isfile(current_mat),'FCModel:MissingCurrentResults','Current local result MAT is required; do not substitute historical data.');
  current_output=fullfile(entry_root,'output');
  if exist('FC_MODEL_PLOT_DEST','var')&&~isempty(FC_MODEL_PLOT_DEST),current_output=FC_MODEL_PLOT_DEST;end
  if ~isfolder(current_output),mkdir(current_output);end
  if isfile(fullfile(entry_root,'output/frozen_reference_baselines.mat'))
   owned_figure=plot_figS1(current_output);close(owned_figure);
  end
  plot_fig3(current_mat,current_output);plot_fig4(current_mat,current_output);
  plot_figS2(current_mat,current_output);plot_figS3(current_mat,current_output);
  scope=load(current_mat,'statistics');
  if isfield(scope.statistics,'fig5_probability')
   plot_fig5(current_mat,current_output,400);plot_figS4(entry_root,current_output);plot_figS5(entry_root,'current',current_output);
  end
  current_workbook=fullfile(entry_root,'output','FC_model_final_results.xlsx');
  if ~isfile(current_workbook)
   export_tables(current_mat,fullfile(entry_root,'functions','figures_and_tables','table_template.xlsx'),current_workbook);
  end
  fprintf('Saved result workbook: %s\n',current_workbook);
  return
 case 'complete_local_results'
  assert(exist('FC_MODEL_LOCAL_SOURCE','var')==1&&exist('FC_MODEL_RELEASE_DEST','var')==1,...
   'FCModel:ExplicitRelease','Provide the accepted source directory and a NEW staged MAT destination.');
  FC_MODEL_RELEASE=postprocess_results('fc_complete_local_release',entry_root,FC_MODEL_LOCAL_SOURCE,FC_MODEL_RELEASE_DEST);
  return
 case 'assemble_local_results'
  assert(exist('FC_MODEL_LOCAL_SOURCE','var')==1,'FCModel:ExplicitSource','Provide the validated local result directory.');
  FC_MODEL_RELEASE=postprocess_results('fc_build_local_release',entry_root,FC_MODEL_LOCAL_SOURCE);
  addpath(fullfile(entry_root,'functions','figures_and_tables'));
  FC_MODEL_WORKBOOK=fullfile(entry_root,'output','FC_model_final_results.xlsx');
  if ~isfile(FC_MODEL_WORKBOOK)
   FC_MODEL_WORKBOOK_REPORT=export_tables(FC_MODEL_RELEASE.mat_file,...
    fullfile(entry_root,'functions','figures_and_tables','table_template.xlsx'),FC_MODEL_WORKBOOK);
  else
   fprintf('Existing workbook preserved: %s\n',FC_MODEL_WORKBOOK);
  end
  return
 case 'postprocess'
  assert(exist('FC_MODEL_POSTPROCESS_SPEC','var')==1,'FCModel:ExplicitSpec','Provide the source/version/pair specification.');
  FC_MODEL_STATISTICS=postprocess_results('fc_postprocess_quarter_day',FC_MODEL_POSTPROCESS_SPEC);
  return
 otherwise
  error('FCModel:Action','Unsupported explicit workflow action.');
end
