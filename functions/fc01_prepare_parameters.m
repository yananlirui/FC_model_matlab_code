% FC01_PREPARE_PARAMETERS Load frozen parameters and dispatch preparation actions.
% Supporting code for the manuscript:
%   Exploring the impact of alternate care sites on hospital strain in the
%   early stages of future pandemics: a modeling study.
% See FC_model_main.m and README.md for the study workflow and usage.

%% S1. Select an explicit parameter action
function varargout = fc01_prepare_parameters(action, varargin)
    % Current frozen inputs, design and explicit preparation actions. No default draws.
    if nargin == 0
        action = 'current_run';
    end

    switch char(action)
        case 'reproduction_metadata'

            if isempty(varargin)
                root = fileparts(fileparts(mfilename('fullpath')));
            else
                root = varargin{1};
            end
            varargout{1} = jsondecode(fileread(fullfile(root, 'functions', ...
                'FC_model_reproducibility.json')));
        case 'source_view'
            varargout{1} = frozen_source_view(varargin{:});
        case 'current_run'
            [varargout{1:nargout}] = fc_load_current_run_inputs(varargin{:});
        case 'fc_load_current_parameter_inputs'
            [varargout{1:nargout}] = fc_load_current_parameter_inputs(varargin{:});
        case 'fc_occupancy_spec'
            [varargout{1:nargout}] = fc_occupancy_spec(varargin{:});
        case 'fc_sample_occupancy'
            [varargout{1:nargout}] = fc_sample_occupancy(varargin{:});
        case 'fc_future_fig5_design'
            [varargout{1:nargout}] = fc_future_fig5_design(varargin{:});
        case 'prepare_quarter_day_fig5_inputs'
            [varargout{1:nargout}] = prepare_quarter_day_fig5_inputs(varargin{:});
        otherwise
            error('FCEntry:Action', 'Unknown fc01_prepare_parameters action.');
    end
end

%% S2. Read the authoritative production view from the frozen bundle
function [bank, inputs, release] = fc_load_current_run_inputs()
    root = fileparts(fileparts(mfilename('fullpath')));
    [bundle, metadata] = read_frozen_bundle(root);
    bank = bundle.bank;
    inputs = bundle.inputs;
    release = bundle.reproduction_definition.parameter_release;
    original = frozen_source_view(root, 'corrected_frozen_parameter_samples.mat', bundle);
    assert(isequaln(bank.samples, original.bank.samples) && ...
        isequaln(bank.conditional, original.bank.conditional) && ...
        isequaln(bank.distribution_spec, original.bank.distribution_spec));
    design = fc_future_fig5_design();
    assert(isequal(bank.scenario_grid.R0, design.R0) && ...
        isequal(bank.scenario_grid.ps, design.ps) && bundle.run_release.time_step_days == .25);
    release.returned_bank_source_relative = metadata.frozen_bundle.relative;
    release.returned_bank_source_sha256 = metadata.frozen_bundle.sha256;
    release.returned_mapping_version = bundle.run_release.version;
    release.severity_grid_status = ...
        'Authoritative corrected production grid; historical source grid is audit-only.';
end

%% S3. Preserve historical source views without using their old scenario grid
function [bank, inputs, release] = fc_load_current_parameter_inputs()
    root = fileparts(fileparts(mfilename('fullpath')));
    bundle = read_frozen_bundle(root);
    source = frozen_source_view(root, 'corrected_frozen_parameter_samples.mat', bundle);
    bank = source.bank;
    inputs = bundle.inputs;
    release = bundle.reproduction_definition.parameter_release;
    spec = fc_occupancy_spec();
    assert(isequal(inputs.occupancy, source.occupancy_inputs.occupancy));
    assert(inputs.NS == 10000 && height(bank.samples) == 10000 && ...
        isequal(bank.samples.Parameter_ID, (1:10000)'));
    assert(inputs.occupancy_spec.alpha == spec.alpha && inputs.occupancy_spec.beta == spec.beta);
end

function [bundle, metadata] = read_frozen_bundle(root)
    metadata = fc01_prepare_parameters('reproduction_metadata', root);
    record = metadata.frozen_bundle;
    file = fullfile(root, record.relative);
    assert(isfile(file) && strcmp(fc_project_files('fc_final_digest', file), record.sha256), ...
        'FCParameters:BundleHash', 'Frozen input bundle is missing or changed.');
    bundle = load('-mat', file);
    assert(strcmp(bundle.bundle_metadata.schema_version, 'fc_frozen_input_bundle_v1'));
    original = bundle.reproduction_definition;
    assert(isequaln(metadata.tasks, original.tasks) && ...
        isequaln(metadata.timestep_tasks, original.timestep_tasks) && ...
        isequaln(metadata.substitution_design, original.substitution_design));
    fields = {'process_seed', 'substream_base', 'dt_days', 'days'};
    for k = 1:numel(fields)
        assert(isequaln(metadata.run_config.(fields{k}), original.run_config.(fields{k})));
    end
    assert(bundle.bank.scenario_grid.ps(end) == 0.9046435015080864);
end

function view = frozen_source_view(root, name, bundle)
    % Exact original variables, reconstructed only for provenance verification.
    if nargin < 3
        bundle = read_frozen_bundle(root);
    end
    switch char(name)
        case 'Corrected_Fig5_Run_Inputs.mat'
            view = struct('bank', bundle.bank, 'inputs', bundle.inputs, ...
                'run_release', bundle.run_release);
        case 'job_inputs.mat'
            view = struct('bank', bundle.bank, 'group_matrices', {bundle.group_matrices}, ...
                'inputs', bundle.inputs, 'run_release', bundle.run_release);
        case 'corrected_frozen_parameter_samples.mat'
            bank = bundle.bank;
            bank.metadata = bundle.source_artifacts.bank_metadata;
            bank.scenario_grid = bundle.source_artifacts.bank_scenario_grid;
            view = struct('bank', bank, 'occupancy_inputs', bundle.source_artifacts.occupancy_inputs, ...
                'parameter_release', bundle.source_artifacts.parameter_release);
        case 'final_master_inputs.mat'
            view = struct('inputs', bundle.inputs, 'final_meta', bundle.source_artifacts.final_meta, ...
                'parameter_release', bundle.source_artifacts.parameter_release);
        case 'frozen_reference_baselines.mat'
            view = struct('reference_profile', bundle.reference_profile);
        otherwise
            error('FCParameters:SourceView', 'Unknown explicit historical source view.');
    end
end

%% S4. Define occupancy metadata and explicit sampling
function s = fc_occupancy_spec()
    % Current prospective prior. Historical results retain their original inputs.
    s = struct('version', 'occupancy_empirical_beta_20261210_v1', ...
        'distribution', 'Beta', 'alpha', 14.6364, 'beta', 5.8474, ...
        'seed', 271127, 'generator', 'Threefry', 'sample_count', 10000, ...
        'mean', 14.6364 / (14.6364 + 5.8474), ...
        'source', ...
            'OECD Health Statistics 2025 Figure 5.20; 30-country latest cross-section; MLE rounded as authorized');
end

function [occupancy, replay] = fc_sample_occupancy(n, s)
    % Dedicated stream: preserves caller RNG and all other parameter draws.
    if nargin < 2
        s = fc_occupancy_spec();
    end
    assert(n == s.sample_count && s.alpha == 14.6364 && s.beta == 5.8474);

    % Occupancy uses its own stream; restore the caller's stream on exit.
    old = RandStream.getGlobalStream;
    restore = onCleanup(@()RandStream.setGlobalStream(old));
    stream = RandStream(s.generator, 'Seed', s.seed);
    RandStream.setGlobalStream(stream);
    initial = stream.State;
    occupancy = betarnd(s.alpha, s.beta, n, 1); % Unscaled, untruncated Beta on (0,1).
    replay = struct('generator', s.generator, 'seed', s.seed, 'initial_state', initial, ...
        'final_state', stream.State, 'MATLAB_version', version, 'function', 'betarnd(alpha,beta,n,1)');
    assert(all(isfinite(occupancy) & occupancy > 0 & occupancy < 1));
end

%% S5. Define the approved future-pathogen grid
function design = fc_future_fig5_design()
    % Current intended Fig5 scenario design, revised 10 December 2026.
    % This is a prospective design, NOT coordinates for existing results.
    % Never use it to relabel historical results or modify a frozen bank.
    design.design_id = 'Fig5_ps_upper_corrected_20261210';
    design.R0 = linspace(1.25, 3.70, 10);
    design.ps = linspace(0.038, 0.9046435015080864, 10);
    design.hospital_beds_per_100k = [57 140 283 446 736];
    design.acs_capacity_proportion = [0 0.5];
    design.simulations_per_scenario = 10000;
    design.scenario_count = numel(design.R0) * numel(design.ps) * 5 * 2;
    design.total_simulations = design.scenario_count * 10000;
    design.automatic_simulation_start = false;
    assert(design.scenario_count == 1000 && design.total_simulations == 10000000);
    assert(all(diff(design.ps) > 0) && design.ps(end) < 1);
end

%% S6. Derive a new grid mapping without parameter draws
function report = prepare_quarter_day_fig5_inputs(root)
    % Deterministic prospective grid remapping; no draws or propagation model calls.
    if nargin == 0
        root = fileparts(fileparts(mfilename('fullpath')));
    end
    dest = fullfile(root, 'working', 'data', 'rerun_quarter_day_20261210');
    file = fullfile(dest, 'Corrected_Fig5_Run_Inputs.mat');
    assert(~isfile(file), 'No overwrite of an existing mapping');
    caller = rng;
    [bank, inputs, source_release] = fc_load_current_parameter_inputs();
    original = bank;
    design = fc_future_fig5_design();
    assert(design.ps(end) == 0.9046435015080864);
    S = bank.samples;
    N = height(S);
    assert(N == 10000 && isequal(S.Parameter_ID, (1:N)'));
    g = bank.scenario_grid;
    g.R0 = design.R0;
    g.ps = design.ps;
    g.P1 = S.q .* g.ps;
    g.P2 = (1 - S.q) .* g.ps;
    g.P3 = ones(N, 1) * (1 - g.ps);
    g.gamma_days = S.T1_days .* g.P1 + S.T2_days .* g.P2 + S.T3_days .* g.P3;
    g.gamma = 1 ./ g.gamma_days;
    assert(all(g.gamma_days > 0 & isfinite(g.gamma_days), 'all'));
    assert(all(g.P1 >= 0 & g.P2 >= 0 & g.P3 >= 0, 'all') && max(abs(g.P1 + g.P2 + g.P3 - 1), [], ...
        'all') < 8 * eps);
    g.rho_Funit_Vinv = zeros(N, 10);
    g.beta = zeros(N, 10, 10);
    g.R0_back = g.beta;
    g.max_R0_error_by_parameter_ps = zeros(N, 10);

    for j = 1:10
        for n = 1:N
            delta = 1 / S.incubation_days(n);
            gamma = g.gamma(n, j);
            pa = S.pa(n);
            F = [S.k(n), 1, 1; 0, 0, 0; 0, 0, 0];
            V = [delta, 0, 0; -(1 - pa) * delta, gamma, 0; -pa * delta, 0, gamma];
            rho = max(abs(eig(F / V)));
            assert(isfinite(rho) && rho > 0);
            g.rho_Funit_Vinv(n, j) = rho;

            for ir = 1:10
                beta = g.R0(ir) / rho;
                back = max(abs(eig((beta * F) / V)));
                g.beta(n, ir, j) = beta;
                g.R0_back(n, ir, j) = back;
            end
            g.max_R0_error_by_parameter_ps(n, j) = max(abs(reshape(g.R0_back(n, :, j), 1, 10) - g.R0));
        end
        fprintf('FULL_NGM_MAPPING_CHECK %d/10 severity levels\n', j);
    end
    assert(max(g.max_R0_error_by_parameter_ps, [], 'all') < 1e-12);
    bank.scenario_grid = g;
    bank.metadata.run_mapping_version = 'new_occupancy_corrected_ps_quarter_day_20261210';
    bank.metadata.run_mapping_note = ...
        'Same nine frozen basic inputs; only scenario-dependent probabilities, gamma and full-NGM beta remapped. Step length is a run configuration, not an extra random input.';
    assert(isequaln(bank.samples, original.samples) && isequaln(bank.conditional, ...
        original.conditional) && isequaln(bank.reproducibility, original.reproducibility) && ...
        isequaln(bank.distribution_spec, original.distribution_spec));
    assert(isequal(caller, rng));
    run_release = struct('version', 'new_occupancy_corrected_ps_quarter_day_20261210', ...
        'time_step_days', .25, 'horizon_days', 100, 'ps_grid', g.ps, 'R0_grid', g.R0, ...
        'occupancy_alpha', inputs.occupancy_spec.alpha, 'occupancy_beta', inputs.occupancy_spec.beta, ...
        'source_release', source_release, 'new_parameter_draws', 0, 'propagation_model_runs', 0, ...
        'status', 'INPUT_MAPPING_PASS_NOT_A_SIMULATION_LAUNCH');
    save(file, 'bank', 'inputs', 'run_release', '-v7.3');
    z = load(file);
    assert(isequaln(z.bank, bank) && isequaln(z.inputs, inputs));
    report = struct('status', 'PASS', 'rows', N, 'scenario_mappings', 1000000, 'max_R0_reverse_error', ...
        max(g.max_R0_error_by_parameter_ps, [], 'all'), ...
        'basic_parameter_rows_unchanged', true, 'random_state_unchanged', true, 'new_draws', 0, ...
        'source_bank_sha256', source_release.schemeB_bank_sha256, 'output_sha256', ...
            fc_project_files('fc_final_digest', ...
            file), ...
        'output_bytes', dir(file).bytes, 'simulations_submitted', 0, 'time_step_days', .25);
    f = fopen(fullfile(dest, 'Corrected_Input_Validation.json'), 'w');
    assert(f > 0);
    fprintf(f, '%s', jsonencode(report, PrettyPrint = true));
    fclose(f);
    fprintf('CORRECTED_QUARTER_DAY_INPUTS_PASS; max full-NGM error %.8g. No simulations started.\n', ...
        report.max_R0_reverse_error);
end
