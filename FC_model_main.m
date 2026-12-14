% FC_MODEL_MAIN MATLAB code accompanying the manuscript:
%   Exploring the impact of alternate care sites on hospital strain in the
%   early stages of future pandemics: a modeling study.
%
% This entry coordinates parameter loading, stochastic model execution,
% statistical analysis, and presentation for Figures 3-5, Supplementary
% Figures S1-S5, and Tables S5/S6. The main analyses cover 100 days with a
% 1/4-day time step and frozen empirical-Beta hospital occupancy inputs.
% Historical reference pathogens inform parameter construction and validation;
% they are not additional strata of the potential-future-pathogen Fig 5 grid.
%
% All helpers are stored directly in functions/, without subdirectories.
% Names distinguish preparation (prepare_), execution (run_, simulate_),
% presentation (generate_), and shared support (fc_) functions.
%
% By default, this file redraws saved results. A new complete model run requires
% an explicit mode and confirmation; parameters are not redrawn by default.
% See README.md for dependencies, input files, and reproduction instructions.

% WARNING: Full reproduction involves a large number of stochastic
% simulations and is highly computationally intensive. Depending on
% the available computational resources, completing all analyses
% may require a substantial amount of time.
%
% Mode 1 (default): Reproduce figures and tables from saved results.
% Mode 2: Run full simulations and reproduce all results.
% Both modes use released frozen samples; neither automatically redraws them.
%
%% S0. Select the execution mode
% Set the public mode before running the script. Simulation settings are passed
% to the runner; selecting a mode alone does not authorize a full model run.
% Choose in the Command Window before running this file:
%   FC_MODEL_MODE = 'plot';       % Saved data -> figures/workbook (default).
%   FC_MODEL_MODE = 'simulate';   % Frozen inputs -> NEW simulation results.
% Simulation mode also requires an explicit destination and full-run consent:
%   FC_MODEL_SIMULATION_SPEC = struct('destination', 'D:/FC_model_new_run', ...
%       'confirm_full_run', true, 'workers', 0);
% workers = 0 uses serial computation; a positive count requests a local pool.
% Selecting simulate without confirm_full_run = true only prints the run plan.

%% S1. Configure project paths and select the workflow
% Resolve paths from this file rather than the caller's current directory.
% Add maintained helpers explicitly so historical archives stay off the path.
entry_root = fileparts(mfilename('fullpath'));
addpath(fullfile(entry_root, 'functions'));

% A supplied public mode takes precedence over an advanced workflow action.
if exist('FC_MODEL_MODE', 'var') && ~isempty(FC_MODEL_MODE)
    switch validatestring(char(FC_MODEL_MODE), {'plot', 'simulate'})
        case 'plot'
            FC_MODEL_ACTION = 'plot_completed_results';
        case 'simulate'
            FC_MODEL_ACTION = 'simulate_results';
    end
end

% Retain an explicit advanced action when no public mode was supplied.
% With neither setting present, use saved results rather than run the model.
if ~exist('FC_MODEL_ACTION', 'var') || isempty(FC_MODEL_ACTION)
    FC_MODEL_ACTION = 'plot_completed_results';
    fprintf('FC_model: reproducing saved results; no propagation simulations or parameter draws.\n');
end

%% S2. Execute the selected workflow
% Each branch returns after its own workflow, preventing unintended fall-through.
switch char(FC_MODEL_ACTION)
    case 'simulate_results'
        % An empty specification requests a plan only. The runner checks the
        % destination and full-run confirmation before starting simulations.
        if ~exist('FC_MODEL_SIMULATION_SPEC', 'var')
            FC_MODEL_SIMULATION_SPEC = struct;
        end

        fprintf(['WARNING: Full reproduction involves a large number of stochastic\n' ...
            'simulations and is highly computationally intensive. Depending on\n' ...
            'the available computational resources, completing all analyses\n' ...
            'may require a substantial amount of time.\n']);
        if isfield(FC_MODEL_SIMULATION_SPEC, 'confirm_full_run') && ...
                isequal(FC_MODEL_SIMULATION_SPEC.confirm_full_run, true)
            % 01: validate the released frozen inputs; do not draw new parameters.
            fc01_prepare_parameters('current_run');
        end
        % 02: simulation blocks and exports; unconfirmed requests return a plan.
        FC_MODEL_SIMULATION_REPORT = fc02_run_epidemic_simulations( ...
            'run', entry_root, FC_MODEL_SIMULATION_SPEC);
        if strcmp(FC_MODEL_SIMULATION_REPORT.status, 'PLAN_ONLY')
            return
        end
        result_root = FC_MODEL_SIMULATION_REPORT.destination;
        % 03: analyze once; verified finished analysis can be resumed separately.
        FC_MODEL_ANALYSIS_REPORT = fc03_analyze_simulation_results( ...
            'assemble_full_run', result_root, FC_MODEL_SIMULATION_REPORT.source);
        % 04/05: use only this run's new results, never the provided final MAT.
        generate_saved_outputs(result_root, fullfile(result_root, 'output'));
        return

    case 'reproduce_frozen_task'
        % Replay selected frozen parameter IDs with their original random streams.
        assert( ...
            exist('FC_MODEL_REPRODUCE_SPEC', 'var') == 1, ...
            'Provide an explicit frozen task and parameter IDs.');

        FC_MODEL_REPRODUCED = fc02_run_epidemic_simulations('task', entry_root, FC_MODEL_REPRODUCE_SPEC);
        return

    case 'plot_completed_results'
        % Mode 1 is presentation only, including recovery after presentation failure.
        result_root = entry_root;
        if exist('FC_MODEL_RESULTS_ROOT', 'var') && ~isempty(FC_MODEL_RESULTS_ROOT)
            result_root = char(FC_MODEL_RESULTS_ROOT);
        end
        current_output = fullfile(result_root, 'output');
        if exist('FC_MODEL_PLOT_DEST', 'var') && ~isempty(FC_MODEL_PLOT_DEST)
            current_output = char(FC_MODEL_PLOT_DEST);
        end
        generate_saved_outputs(result_root, current_output);
        return

    case 'complete_local_results'
        % Advanced workflow: combine validated module outputs in a new result MAT.
        assert( ...
            exist('FC_MODEL_LOCAL_SOURCE', 'var') == 1 && exist('FC_MODEL_RELEASE_DEST', 'var') == 1, ...
            'FCModel:ExplicitRelease', ...
            'Provide the accepted source directory and a NEW staged MAT destination.');

        FC_MODEL_RELEASE = fc03_analyze_simulation_results( ...
            'fc_complete_local_release', entry_root, FC_MODEL_LOCAL_SOURCE, FC_MODEL_RELEASE_DEST);
        return

    case 'assemble_local_results'
        % Advanced workflow: process local Fig 3/Fig 4 outcomes and retain any
        % existing workbook. The postprocessor handles statistical calculations.
        assert( ...
            exist('FC_MODEL_LOCAL_SOURCE', 'var') == 1, ...
            'FCModel:ExplicitSource', ...
            'Provide the validated local result directory.');

        FC_MODEL_RELEASE = fc03_analyze_simulation_results('fc_build_local_release', entry_root, FC_MODEL_LOCAL_SOURCE);
        addpath(fullfile(entry_root, 'functions'));
        FC_MODEL_WORKBOOK = fullfile(entry_root, 'output', 'FC_model_final_results.xlsx');

        if ~isfile(FC_MODEL_WORKBOOK)
            FC_MODEL_WORKBOOK_REPORT = fc05_generate_tables( ...
                FC_MODEL_RELEASE.mat_file, ...
                fullfile(entry_root, 'output', 'FC_model_frozen_inputs.mat'), ...
                FC_MODEL_WORKBOOK);
        else
            fprintf('Existing workbook preserved: %s\n', FC_MODEL_WORKBOOK);
        end
        return

    case 'postprocess'
        % Advanced workflow: compute statistics from completed matched scenarios.
        % This branch reads existing simulation data and does not call the model.
        assert( ...
            exist('FC_MODEL_POSTPROCESS_SPEC', 'var') == 1, ...
            'FCModel:ExplicitSpec', ...
            'Provide the source/version/pair specification.');

        FC_MODEL_STATISTICS = fc03_analyze_simulation_results('fc_postprocess_quarter_day', FC_MODEL_POSTPROCESS_SPEC);
        return

    otherwise
        error('FCModel:Action', 'Unsupported explicit workflow action.');
end


%% Present accepted results without parameter draws, simulations or analysis
function generate_saved_outputs(result_root, output_folder)
    [root_ok, root_info] = fileattrib(result_root);
    assert(root_ok && isscalar(root_info) && root_info.directory, 'Invalid result project root.');
    result_root = root_info.Name;
    result_functions = fullfile(result_root, 'functions');
    assert(isfolder(result_functions), 'FCModel:ResultProject', ...
        'Use an independent reproduction project with its code/input snapshot.');
    original_path = path;
    restore_path = onCleanup(@()path(original_path));
    addpath(result_functions, '-begin');
    assert(strcmp(which('fc04_generate_figures'), ...
        fullfile(result_functions, 'fc04_generate_figures.m')), 'Wrong plotting snapshot.');
    current_mat = fullfile(result_root, 'output', 'FC_model_final_results.mat');
    assert(isfile(current_mat), 'FCModel:MissingCurrentResults', ...
        'Saved results are required; Mode 1 never falls back to simulation.');
    scope = load('-mat', current_mat, 'statistics', 'package_metadata');
    assert(scope.package_metadata.CI_processed && scope.statistics.CI_processed, ...
        'FCModel:MissingStatistics', 'Saved statistics are required; Mode 1 does not recalculate CIs.');
    if ~isfolder(output_folder)
        mkdir(output_folder);
    end
    [output_ok, output_info] = fileattrib(output_folder);
    assert(output_ok && isscalar(output_info) && output_info.directory);
    output_folder = output_info.Name;

    if isfield(scope.statistics, 'fig5_probability')
        assert(isfile(fullfile(result_root, 'output', 'FC_model_frozen_inputs.mat')), ...
            'FCModel:MissingReferenceInputs', 'Complete figure reproduction requires frozen references.');
    end
    if isfile(fullfile(result_root, 'output', 'FC_model_frozen_inputs.mat'))
        owned_figure = fc04_generate_figures('FigS1', output_folder, ...
            fullfile(result_root, 'output', 'FC_model_frozen_inputs.mat'));
        close(owned_figure);
    end
    fc04_generate_figures('Fig3', current_mat, output_folder);
    fc04_generate_figures('Fig4', current_mat, output_folder);
    fc04_generate_figures('FigS2', current_mat, output_folder);
    fc04_generate_figures('FigS3', current_mat, output_folder);
    if isfield(scope.statistics, 'fig5_probability')
        fc04_generate_figures('Fig5', current_mat, output_folder, 400);
        fc04_generate_figures('FigS4', result_root, output_folder);
        fc04_generate_figures('FigS5', result_root, 'current', output_folder);
    end
    % 05 follows 04; preserve an existing workbook rather than exporting it twice.
    workbook = fullfile(output_folder, 'FC_model_final_results.xlsx');
    if ~isfile(workbook)
        fc05_generate_tables(current_mat, fullfile(result_root, 'output', 'FC_model_frozen_inputs.mat'), workbook);
    else
        fprintf('Existing workbook preserved: %s\n', workbook);
    end

    record = struct('status', 'PRESENTATION_COMPLETE', 'mat_file', current_mat, ...
        'mat_sha256', fc_project_files('fc_final_digest', current_mat), ...
        'workbook', workbook, 'workbook_sha256', fc_project_files('fc_final_digest', workbook), ...
        'output_folder', output_folder, 'model_runs', 0, 'statistical_recomputations', 0);
    record_folder = fullfile(result_root, 'working', 'reproduction');
    if ~isfolder(record_folder)
        mkdir(record_folder);
    end
    f = fopen(fullfile(record_folder, 'presentation_complete.json'), 'w');
    assert(f >= 0);
    close_record = onCleanup(@()fclose(f));
    fprintf(f, '%s', jsonencode(record));
    fprintf('PRESENTATION_COMPLETE: %s\n', output_folder);
end
