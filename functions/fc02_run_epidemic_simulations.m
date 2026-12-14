% FC02_RUN_EPIDEMIC_SIMULATIONS Coordinate frozen-input simulations and check model outcomes.
% Supporting code for the manuscript:
%   Exploring the impact of alternate care sites on hospital strain in the
%   early stages of future pandemics: a modeling study.
%
% Single model-execution entry; explicit actions keep planning, task replay,
% trajectory generation and deterministic checks separate.
%   fc02_run_epidemic_simulations('run', root, spec)             Plan or explicitly confirmed run.
%   fc02_run_epidemic_simulations('task', root, spec)            Replay named frozen parameter IDs.
%   [X, events, Q] = fc02_run_epidemic_simulations('trajectory', t, y0, dt, H, F, parameters)
%   metrics = fc02_run_epidemic_simulations('check', check_name, ...)  Existing state/outcome checks.
% Calling 'run' without confirm_full_run=true returns a plan only.
% No server connection or parameter redrawing is performed by this entry.

%% Select the model operation
function varargout = fc02_run_epidemic_simulations(action, varargin)
    action = validatestring(char(action), {'run', 'task', 'trajectory', 'check'});
    switch action
        case 'run'
            [varargout{1:nargout}] = run_simulations(varargin{:});
        case 'task'
            [varargout{1:nargout}] = run_frozen_task(varargin{:});
        case 'trajectory'
            [varargout{1:nargout}] = simulate_fc_model(varargin{:});
        case 'check'
            [varargout{1:nargout}] = fc_model_checks(varargin{:});
    end
end

%% Plan, schedule and save independent blocks
function report = run_simulations(root, spec)
    % Explicit full reproduction from frozen inputs. No implicit remote access.
    % Without confirm_full_run=true, return a plan and perform no computation.
    if nargin < 2
        spec = struct;
    end
    meta = fc01_prepare_parameters('reproduction_metadata', root);
    tasks = meta.tasks;
    ct = meta.timestep_tasks;
    reuse = [tasks.reuse_task] > 0;
    assert(numel(unique(string({tasks.id}))) == numel(tasks) && all([tasks.target] == 10000));

    for k = find(reuse)
        t = tasks(k);
        c = ct(t.reuse_task);
        assert(c.dt_hours / 24 == .25 && c.pathogen_index == t.virus && c.beds == t.hospital_beds && ...
            c.pair_id == t.pair_id && c.ACS(t.reuse_arm) == t.acs_ratio, ...
            'FCReproduce:ReuseMapping', 'A reused timestep arm does not match its Fig4 scenario.');
    end
    report = struct('status', 'PLAN_ONLY', 'registry_scenarios', numel(tasks), ...
        'registry_simulations', sum([tasks.target]), 'timestep_simulations', 400000, ...
        'reused_registry_simulations', sum([tasks(reuse).target]), ...
        'new_simulations', sum([tasks(~reuse).target]) + 400000, ...
        'time_steps_days', [1 .5 .25 .125 1 / 24], 'parameter_redraws', 0, ...
        'default_step_days', .25, 'automatic_server_access', false);
    assert(report.registry_scenarios == 1404 && report.new_simulations == 14360000);
    disp(report);

    if ~isfield(spec, 'confirm_full_run') || ~isequal(spec.confirm_full_run, true)
        fprintf('PLAN ONLY. To run, provide a new destination and confirm_full_run=true.\n');
        return
    end
    assert(isfield(spec, 'destination'), 'FCReproduce:Destination', ...
        'An independent destination is required.');
    dest = char(spec.destination);
    assert(~isempty(regexp(dest, '^([A-Za-z]:[\\/]|/)', 'once')), 'Use an absolute destination path.');
    % Preserve fail-closed source/output guards without requiring a JVM.
    dest = fc_project_files('canonical', dest);
    root = fc_project_files('canonical', root);
    assert(~strcmpi(dest, root) && ~startsWith(lower(dest), lower([root filesep 'output' filesep])) && ...
        ~strcmpi(dest, fullfile(root, 'output')) && ~startsWith(lower(dest), ...
            lower([root filesep 'functions' filesep])), ...
        'FCReproduce:ProtectedOutput', ...
            'Do not use the project, formal output or function tree as the run destination.');
    workers = 0;

    if isfield(spec, 'workers')
        workers = spec.workers;
    end
    validateattributes(workers, {'numeric'}, {'scalar', 'integer', 'nonnegative'});
    resume = isfield(spec, 'resume') && isequal(spec.resume, true);
    raw = fullfile(dest, 'working', 'reproduction', 'blocks');
    source = fullfile(dest, 'working', 'reproduction', 'exports');
    receipt_file = fullfile(dest, 'working', 'reproduction', 'run.json');
    meta_file = fullfile(root, 'functions', 'FC_model_reproducibility.json');
    meta_sha = fc_project_files('fc_final_digest', meta_file);

    if isfolder(dest)
        assert(resume && isfile(receipt_file), 'FCReproduce:ExistingRun', ...
            'An existing run requires resume=true and its run record.');
        old = jsondecode(fileread(receipt_file));
        assert(strcmp(old.metadata_sha256, meta_sha), 'FCReproduce:Version', ...
            'Cannot resume with changed code or frozen inputs.');
        complete = fullfile(dest, 'working', 'reproduction', 'simulation_complete.json');

        if isfile(complete)
            report = jsondecode(fileread(complete));
            ready = jsondecode(fileread(fullfile(report.source, 'exports_complete.json')));
            assert(strcmp(ready.metadata_sha256, meta_sha) && ready.all_blocks_checked);
            report.status = 'PASS_EXISTING_SIMULATIONS';
            return
        end
    else
        mkdir(dest);
        mkdir(fullfile(dest, 'output'));
        mkdir(raw);
        mkdir(source);

        % An independent replay project; never copy old result MAT/Excel as new data.
        copyfile(fullfile(root, 'FC_model_main.m'), fullfile(dest, 'FC_model_main.m'));
        copyfile(fullfile(root, 'README.md'), fullfile(dest, 'README.md'));
        copyfile(fullfile(root, 'functions'), fullfile(dest, 'functions'));

        for k = 1:numel(meta.input_files)
            e = meta.input_files(k);
            p = fullfile(dest, e.relative);
            folder = fileparts(p);

            if ~isfolder(folder)
                mkdir(folder);
            end

            if ~isfile(p)
                copyfile(fullfile(root, e.relative), p);
            end
            assert(strcmp(fc_project_files('fc_final_digest', p), e.sha256));
        end
        old = struct('metadata_sha256', meta_sha, 'inputs_sha256', meta.run_config.inputs_sha256, ...
            'expected_new_simulations', report.new_simulations, 'parameters_redrawn', false, 'workers', ...
                workers);
        write_record(receipt_file, old);
    end

    % Validate code, inputs and mappings without entering a model loop.
    run_frozen_task(dest, struct('task_id', tasks(1).id, 'parameter_ids', zeros(0, 1)));
    pool = [];
    owned = false;

    if workers > 0
        assert(license('test', 'Distrib_Computing_Toolbox'), 'Parallel Computing Toolbox is required.');
        pool = gcp('nocreate');

        if isempty(pool)
            pool = parpool('Processes', workers);
            owned = true;
        else
            assert(pool.NumWorkers == workers, 'Do not resize an existing parallel pool automatically.');
        end
    end
    cleanup = onCleanup(@()close_owned_pool(pool, owned)); %#ok<NASGU>

    % First compute five-step pairs. The quarter-day records feed Fig4 baselines.
    jobs = cell(0, 1);

    for k = 1:numel(ct)
        for first = 1:1000:10000
            jobs{end + 1, 1} = struct('task_id', sprintf('FigS5C:%d', k), 'first', first, ...
                'file', fullfile(raw, sprintf('step_%02d_%05d.mat', k, first))); %#ok<AGROW>
        end
    end
    execute_jobs(dest, jobs, workers);
    jobs = cell(0, 1);

    for k = find(~reuse)
        for first = 1:1000:10000
            jobs{end + 1, 1} = struct('task_id', tasks(k).id, 'first', first, ...
                'file', fullfile(raw, sprintf('%s_%05d.mat', tasks(k).id, first))); %#ok<AGROW>
        end
    end
    execute_jobs(dest, jobs, workers);
    exports_ready = fullfile(source, 'exports_complete.json');

    if ~isfile(exports_ready)
        cfg = meta.run_config;
        cfg.task_id = 'FC_model_independent_reproduction';
        cfg.role = 'local';
        cfg.workers = workers;
        cfg.remote_root = dest;
        cfg.reuse_root = raw;
        provenance = struct('step_days', .25, 'config', cfg, 'source', ...
            'Independent frozen-input reproduction', ...
            'acceptance', struct('status', 'PASS', 'all_hashes_checked', true));

        % Assemble the same individual-outcome interfaces used by validated statistics.
        for module = {'Fig4', 'Fig3B_FigS2'}
            ix = find(strcmp({tasks.module}, module{1}));
            outcomes = cell(numel(ix), 1);

            for k = 1:numel(ix)
                outcomes{k} = fc03_analyze_simulation_results( ...
                    'collect_task', raw, tasks(ix(k)), meta);
            end
            save(fullfile(source, [module{1} '_individual_outcomes.mat']), 'outcomes', 'provenance', '-v7.3');
        end
        metric_dictionary = fc_model_checks('fc_final_bulk_dictionary');
        write_record(fullfile(source, 'metric_dictionary.json'), metric_dictionary);
        write_record(fullfile(source, 'substitution_design.json'), meta.substitution_design);
        write_manifest(source, {'Fig4_individual_outcomes.mat', 'Fig3B_FigS2_individual_outcomes.mat', ...
            'metric_dictionary.json', 'substitution_design.json'});

        % Endpoint-only remaining modules, with block hashes retained in receipts.
        ix = find(~ismember({tasks.module}, {'Fig4', 'Fig3B_FigS2'}));
        q = struct('tasks', tasks(ix), 'Parameter_ID', (1:10000)', 'occupancy', [], 'provenance', ...
            provenance, ...
            'overload', false(10000, numel(ix)), 'capacity_days', zeros(10000, numel(ix)), ...
            'cumulative_infections', zeros(10000, numel(ix)), 'receipts', {cell(numel(ix), 10)});

        for k = 1:numel(ix)
            o = fc03_analyze_simulation_results( ...
                'collect_task', raw, tasks(ix(k)), meta);
            q.occupancy = o.occupancy;
            q.overload(:, k) = logical(o.metrics(:, 1));
            q.capacity_days(:, k) = o.metrics(:, 2);
            q.cumulative_infections(:, k) = o.metrics(:, 3);
            q.receipts(k, :) = o.metadata;
        end
        remaining = fullfile(source, 'remaining');
        mkdir_if_missing(remaining);
        save(fullfile(remaining, 'remaining_outcomes.mat'), '-struct', 'q', '-v7.3');
        write_manifest(remaining, {'remaining_outcomes.mat'});
        write_record(fullfile(source, 'reproduction_layout.json'), struct('roles', {{'remaining'}}));

        % Current five-step counts; no historical result substitution.
        croot = fullfile(source, 'timestep');
        mkdir_if_missing(fullfile(croot, 'results'));
        cfiles = {};

        for k = 1:numel(ct)
            t = ct(k);
            left = fc03_analyze_simulation_results('collect_step_arm', raw, k, 1);
            right = fc03_analyze_simulation_results('collect_step_arm', raw, k, 2);
            z = fc03_analyze_simulation_results('paired', left(:, 1), right(:, 1), (1:10000)', (1:10000)');
            c = struct('task', t, 'stats', z);
            rel = fullfile('results', sprintf('scenario_pair_%02d.json', k));
            write_record(fullfile(croot, rel), c);
            cfiles{end + 1} = rel; %#ok<AGROW>
        end
        write_record(fullfile(croot, 'results', 'acceptance.json'), struct('status', 'PASS', ...
            'simulations', 400000, 'all_hashes_checked', true));
        entries = cell(numel(cfiles), 1);

        for k = 1:numel(cfiles)
            entries{k} = struct('relative', cfiles{k}, 'sha256', fc_project_files('fc_final_digest', ...
                fullfile(croot, ...
                cfiles{k})));
        end
        write_record(fullfile(croot, 'transfer_manifest.json'), vertcat(entries{:}));
        write_record(exports_ready, struct('metadata_sha256', meta_sha, 'all_blocks_checked', true));
    else
        e = jsondecode(fileread(exports_ready));
        assert(strcmp(e.metadata_sha256, meta_sha) && e.all_blocks_checked);
    end

    % Return committed exports to the main workflow. Analysis and presentation
    % are separate stages, so a presentation failure never restarts simulations.
    report.status = 'SIMULATIONS_COMPLETE';
    report.destination = dest;
    report.source = source;
    write_record(fullfile(dest, 'working', 'reproduction', 'simulation_complete.json'), report);
    fprintf('SIMULATIONS_COMPLETE: %s\n', source);
end

% Execute and commit independent blocks
function execute_jobs(root, jobs, workers)
    if workers > 0
        parfor k = 1:numel(jobs)
            execute_block(root, jobs{k});
        end
    else
        for k = 1:numel(jobs)
            execute_block(root, jobs{k});
        end
    end
end

function execute_block(root, j)
    receipt = [j.file '.ready.json'];

    if isfile(receipt)
        r = jsondecode(fileread(receipt));
        assert(isfile(j.file) && strcmp(fc_project_files('fc_final_digest', j.file), r.sha256));
        return
    end
    assert(~isfile(j.file), 'FCReproduce:UncommittedBlock', ...
        'Preserve and inspect a result lacking its commit record; do not overwrite it.');
    spec = struct('task_id', j.task_id, 'parameter_ids', (j.first:j.first + 999)', ...
        'allow_large_run', true, 'retain_trajectories', false, 'output_file', [j.file '.pending.mat']);
    assert(~isfile(spec.output_file), 'Inspect an interrupted pending block before resuming.');
    r = run_frozen_task(root, spec);
    assert(size(r.results, 1) == 1000); %#ok<NASGU>
    movefile(spec.output_file, j.file);
    write_record(receipt, struct('task_id', j.task_id, 'first', j.first, 'N', 1000, ...
        'sha256', fc_project_files('fc_final_digest', j.file)));
    fprintf('COMMITTED %s rows %d-%d\n', j.task_id, j.first, j.first + 999);
end


% Save integrity records and manage owned resources
function write_manifest(folder, names)
    entries = cell(numel(names), 1);

    for k = 1:numel(names)
        entries{k} = struct('name', names{k}, 'sha256', fc_project_files('fc_final_digest', ...
            fullfile(folder, ...
            names{k})));
    end
    write_record(fullfile(folder, 'transfer_manifest.json'), struct('all_transfer_hashes_pass', true, ...
        'files', vertcat(entries{:})));
end

function write_record(file, value)
    f = fopen(file, 'w');
    assert(f >= 0);
    guard = onCleanup(@()fclose(f));
    fprintf(f, '%s', jsonencode(value));
end

function mkdir_if_missing(folder)
    if ~isfolder(folder)
        mkdir(folder);
    end
end

function close_owned_pool(pool, owned)
    if owned && ~isempty(pool)
        delete(pool);
    end
end

%% Replay frozen tasks with paired random streams
function result = run_frozen_task(root, spec)
    % Reproduce named current-release tasks from immutable frozen rows.
    % Never samples parameters. Default maximum 100 trajectories; large runs require
    % a separate explicit allow_large_run flag and caller-specified independent output.
    if nargin < 1 || isempty(root)
        root = fileparts(fileparts(mfilename('fullpath')));
    end
    assert(nargin == 2 && isstruct(spec) && isfield(spec, 'task_id') && isfield(spec, 'parameter_ids'));
    metadata = fc01_prepare_parameters('reproduction_metadata', root);

    for n = 1:numel(metadata.code_files)
        e = metadata.code_files(n);
        assert(strcmp(fc_project_files('fc_final_digest', fullfile(root, e.relative)), e.sha256), ...
            'FCReproduce:CodeHash', 'Maintained reproduction code changed; review and version the release.');
    end

    for j = 1:numel(metadata.input_files)
        f = metadata.input_files(j);
        assert(strcmp(fc_project_files('fc_final_digest', fullfile(root, f.relative)), f.sha256), ...
            'FCReproduce:InputHash', 'Frozen input changed.');
    end
    cfg = metadata.run_config;
    a = load('-mat', fullfile(root, 'output', 'FC_model_frozen_inputs.mat'));
    ids = double(spec.parameter_ids(:));
    assert(all(ids >= 1 & ids <= 10000 & ids == round(ids)) && numel(unique(ids)) == numel(ids));

    if numel(ids) > 100
        assert(isfield(spec, 'allow_large_run') && isequal(spec.allow_large_run, true), ...
            'FCReproduce:LargeRunDisabled', 'Large runs require explicit authorization.');
    end

    if isfield(spec, 'output_file')
        assert(~isfile(spec.output_file), 'Protect existing results');
    end
    assert(strcmp(fc_project_files('fc_final_digest', fullfile(root, 'output', 'FC_model_frozen_inputs.mat')), ...
        cfg.inputs_sha256));

    if startsWith(string(spec.task_id), 'FigS5C:')
        ordinal = str2double(extractAfter(string(spec.task_id), ':'));
        tasks = metadata.timestep_tasks;
        ct = tasks(ordinal);
        assert(ordinal >= 1 && ordinal <= 20);
        dt = ct.dt_hours / 24;
        arms = ct.ACS;
        task = struct('ordinal', ct.ordinal, 'id', char(spec.task_id), 'mode', 'native', 'virus', ...
            ct.pathogen_index, ...
            'hospital_beds', ct.beds, 'population', 100000, 'initial_exposed', 20, 'pair_id', ct.pair_id);
        p = a.inputs.profiles{task.virus}.samples(ids, 1:10);
    else
        tasks = metadata.tasks;
        ix = find(strcmp({tasks.id}, spec.task_id));
        assert(isscalar(ix), 'Unique registered task ID required');
        task = tasks(ix);
        dt = .25;
        arms = task.acs_ratio;

        switch task.mode
            case 'native'
                p = a.inputs.profiles{task.virus}.samples(ids, 1:10);
            case 'group'
                p = a.group_matrices{task.matrix_index}(ids, 1:10);
            case 'unknown'
                S = a.bank.samples(ids, :);
                g = a.bank.scenario_grid;
                R = g.R0(task.R0_index);
                ps = g.ps(task.ps_index);
                p = [repmat(R, numel(ids), 1), repmat(ps, numel(ids), 1), S.pa, S.k, S.incubation_days, ...
                    g.gamma_days(ids, task.ps_index), S.onset_to_admission_days, S.mild_stage_days, ...
                    S.presevere_stage_days, S.severe_stage_days];
                assert(all(abs(R ./ (p(:, 4) .* p(:, 5) + p(:, 6)) - g.beta(ids, task.R0_index, ...
                    task.ps_index)) < 1e-11));
            otherwise
                error('Unsupported frozen task mode');
        end
    end
    assert(cfg.process_seed == 192 && cfg.substream_base == 51000000000);
    initial = RandStream.getGlobalStream;
    guard = onCleanup(@()RandStream.setGlobalStream(initial));
    t = (0:round(100 / dt))' * dt;
    results = cell(numel(ids), numel(arms));

    for k = 1:numel(ids)
        for j = 1:numel(arms)

            % Pair/row identifiers fix the stream independently of worker order.
            stream = cfg.substream_base + task.pair_id * 100000 + ids(k);
            s = RandStream('Threefry', 'Seed', cfg.process_seed);
            s.Substream = stream;
            RandStream.setGlobalStream(s);
            H = ceil(task.hospital_beds * task.population / 100000 * (1 - a.inputs.occupancy(ids(k))));
            F = ceil(task.hospital_beds * task.population / 100000 * arms(j));
            y0 = [task.population - task.initial_exposed, task.initial_exposed, zeros(1, 9)];
            [X, E, Q] = simulate_fc_model(t, y0, dt, H, F, p(k, :));
            metrics = fc_model_checks('timestep_audit', X, E, Q, H, F, dt, p(k, :));
            simulation_id = (task.ordinal - 1) * 10000 + ids(k);

            if startsWith(string(spec.task_id), 'FigS5C:')
                simulation_id = (2 * task.ordinal + j - 3) * 10000 + ids(k);
            end
            results{k, j} = struct('Simulation_ID', simulation_id, 'Parameter_ID', ids(k), 'stream_id', ...
                stream, ...
                'parameters', p(k, :), 'occupancy', a.inputs.occupancy(ids(k)), 'KH', H, 'KF', F, 'X', ...
                    uint32(X), ...
                'events', E, 'Q', Q, 'metrics', metrics);

            if isfield(spec, 'retain_trajectories') && ~spec.retain_trajectories
                results{k, j} = rmfield(results{k, j}, {'X', 'events', 'Q'});
            end
        end
    end
    result = struct('task', task, 'step_days', dt, 'ACS', arms, 'Parameter_ID', ids, 'results', {results}, ...
        'parameters_redrawn', false, 'process_seed', cfg.process_seed, 'substream_base', ...
            cfg.substream_base, ...
        'matlab_version', version);

    if isfield(spec, 'output_file')
        save(spec.output_file, 'result', '-v7.3');
    end
end

%% Simulate transmission and clinical-state transitions
function [X, events, Q] = simulate_fc_model(t_range, y0, dt, H_cap, F_cap, Known_par)
    % Unified eleven-state core: strict integer beds and current-step care accessibility.
    % All events use step-start cohorts. Newly entered patients cannot move twice.
    % q=B/C for admission candidates; C=0 uses remaining beds after allocation.
    % This is a population approximation, not a record of individual waiting history.
    validateattributes(Known_par, {'numeric'}, {'real', 'vector', 'numel', 10, 'finite'}, mfilename, ...
        'Known_par');

    if Known_par(1) < 0 || any(Known_par(2:3) < 0 | Known_par(2:3) > 1) || ...
            Known_par(4) < 0 || any(Known_par(5:10) <= 0)
        error('FCModel:InvalidParameters', ...
            'R0 and k must be nonnegative, ps and pa in [0,1], and durations positive.');
    end
    validateattributes(dt, {'numeric'}, {'real', 'scalar', 'finite', 'positive'}, mfilename, 'dt');
    validateattributes(t_range, {'numeric'}, {'real', 'vector', 'nonempty', 'finite'}, mfilename, 't_range');

    if numel(t_range) > 1 && any(abs(diff(t_range) - dt) > 1e-10 * max(1, abs(dt)))
        error('FCModel:InvalidTimeGrid', 't_range must increase uniformly in steps of dt.');
    end
    validateattributes(y0, {'numeric'}, {'real', 'vector', 'numel', 11, 'finite', 'nonnegative', ...
        'integer'}, mfilename, 'y0');

    if sum(y0) <= 0
        error('FCModel:InvalidPopulation', 'Initial total population must be positive.');
    end
    validateattributes(H_cap, {'numeric'}, {'real', 'scalar', 'finite', 'nonnegative'}, mfilename, 'H_cap');
    validateattributes(F_cap, {'numeric'}, {'real', 'scalar', 'finite', 'nonnegative'}, mfilename, 'F_cap');
    KH = ceil(H_cap);
    KF = ceil(F_cap);
    assert(sum(y0(8:10)) <= KH && sum(y0(5:7)) <= KF, 'FCModel:InitialCapacity', ...
        'Initial occupancy exceeds capacity.');
    delta = 1 / Known_par(5);
    gamma = 1 / Known_par(6);
    phi = 1 / Known_par(7);
    beta = Known_par(1) / (Known_par(4) / delta + 1 / gamma);

    % Convert transition rates to probabilities for the specified time step.
    pe = -expm1(-delta * dt);
    pr = -expm1(-gamma * dt);
    pa = -expm1(-phi * dt);
    pm = -expm1(-dt / Known_par(8));
    pp = -expm1(-dt / Known_par(9));
    ph = -expm1(-dt / Known_par(10));
    X = zeros(numel(t_range), 11);
    X(1, :) = reshape(y0, 1, []);
    events = zeros(numel(t_range), 25, 'uint32');
    Q = nan(numel(t_range), 1);

    for j = 2:numel(t_range)
        x = X(j - 1, :);
        d = zeros(1, 12);
        d(1) = binornd(x(1), -expm1(-beta * (Known_par(4) * x(2) + x(3) + x(4)) / sum(x) * dt));
        z = mnrnd(x(2), [(1 - Known_par(3)) * pe, Known_par(3) * pe, 1 - pe]);
        d(2:3) = z(1:2);
        d(4) = binornd(x(3), pr);
        d(5) = binornd(x(5), pm);
        d(6) = binornd(x(6), pp);
        d(7) = binornd(x(7), ph);
        d(8) = binornd(x(8), pm);
        d(9) = binornd(x(9), pp);
        d(10) = binornd(x(10), ph);
        z = mnrnd(x(4), [(1 - Known_par(2)) * pa, Known_par(2) * pa, 1 - pa]);
        d(11:12) = z(1:2);
        [X(j, :), ev, Q(j)] = advance_care_states(x, d, KH, KF, pr);
        events(j, :) = uint32(ev);
        assert(all(ev(1:16) * (-min(fc_model_checks('care_transition_matrix'), 0)) <= x), ...
            'FCModel:RepeatedTransition', 'Outflows exceed step-start counts.');
    end
end

% Allocate beds and update clinical states
function [next, ev, q] = advance_care_states(x, d, KH, KF, pr)
    % d: SE,EU,EA,UR,F1R,F2progress,F3R,H1R,H2progress,H3R,Am,As.
    assert(numel(x) == 11 && numel(d) == 12 && all(d >= 0) && all(d == floor(d)));
    assert(sum(x(8:10)) <= KH && sum(x(5:7)) <= KF);
    assert(d(1) <= x(1) && sum(d(2:3)) <= x(2) && d(4) <= x(3));
    assert(all(d(5:10) <= x(5:10)) && sum(d(11:12)) <= x(4));
    freeH = KH - sum(x(8:10)) + d(8) + d(10);
    freeF = KF - sum(x(5:7)) + d(5) + d(7);
    candidates = d(11:12);
    firstF = allocate_care_beds(candidates, freeF);
    remaining = candidates - firstF;
    hospital = allocate_care_beds([d(6), remaining], freeH);
    remaining = remaining - hospital(2:3);
    secondF = allocate_care_beds(remaining, freeF - sum(firstF) + hospital(1));
    rejected = remaining - secondF;
    B = sum(firstF) + sum(secondF) + sum(hospital(2:3));
    C = sum(candidates);
    leftH = freeH - sum(hospital);
    leftF = freeF - sum(firstF) + hospital(1) - sum(secondF);
    [q, rd, rn, k] = resolve_unserved_cases(x(4), C, B, pr, leftH + leftF > 0);
    ev = zeros(1, 25);
    ev(1:4) = d(1:4);
    ev(5) = rd + rn;
    ev(6:7) = firstF + secondF;
    ev(8:9) = hospital(2:3);
    ev(10) = d(5);
    ev(11) = hospital(1);
    ev(12) = d(6) - hospital(1);
    ev(13:16) = [d(7), d(8), d(9), d(10)];
    ev(17) = sum(rejected);
    ev(18) = C - B + k;
    ev(19) = C;
    ev(20) = sum(secondF);
    ev(21) = ev(18) > 0;
    ev(22:25) = [rd, rn, k, freeH + freeF];
    next = x + ev(1:16) * fc_model_checks('care_transition_matrix');
    assert(all(next >= 0) && all(next == floor(next)) && sum(next) == sum(x));
    assert(sum(next(8:10)) <= KH && sum(next(5:7)) <= KF);
    assert(B + ev(17) == C && B + ev(5) <= x(4) && ev(11) + ev(12) == d(6));
    assert(ev(22) <= ev(17) && ev(23) <= k && ev(5) == ev(22) + ev(23));
end

% Allocate limited slots without group priority
function selected = allocate_care_beds(counts, slots)
    % Uniform patient-level sampling without replacement, with no group priority.
    assert(all(counts >= 0) && all(counts == floor(counts)) && slots >= 0 && slots == floor(slots));
    selected = zeros(size(counts));
    total = sum(counts);
    take = min(total, slots);

    if take == 0
        return
    end

    if take == total
        selected = counts;
        return
    end

    for j = 1:numel(counts) - 1
        if take == 0
            break
        end

        if counts(j) == 0
            draw = 0;
        elseif take == total
            draw = counts(j);
        else
            draw = hygernd(total, counts(j), take);
        end
        selected(j) = draw;
        total = total - counts(j);
        take = take - draw;
    end
    selected(end) = take;
    assert(all(selected <= counts) && sum(selected) == min(sum(counts), slots));
end

% Resolve cases without access to a bed
function [q, rd, rn, k] = resolve_unserved_cases(A, C, B, pr, has_bed)
    % Within-step grouping, not chronological event times or persistent waiting identity.
    assert(A >= C && C >= B && B >= 0 && all([A, C, B] == floor([A, C, B])) && pr >= 0 && pr <= 1);

    if C > 0
        q = B / C;
    else
        q = double(has_bed);
    end
    denied = C - B;
    other = A - C;

    if q == 0
        k = other;
    elseif q == 1 || other == 0
        k = 0;
    else
        k = binornd(other, 1 - q);
    end

    if denied == 0 || pr == 0
        rd = 0;
    elseif pr == 1
        rd = denied;
    else
        rd = binornd(denied, pr);
    end

    if k == 0 || pr == 0
        rn = 0;
    elseif pr == 1
        rn = k;
    else
        rn = binornd(k, pr);
    end
    assert(rd <= denied && rn <= k && B + rd + rn <= A);
end

%% Validate state flows and summarize outcomes
function varargout = fc_model_checks(action, varargin)
    % State-flow definitions and outcome checks; no implicit simulation.
    assert(nargin >= 1, 'FCEntry:ExplicitAction', 'fc_model_checks requires an explicit action.');

    switch char(action)
        case 'care_transition_matrix'
            [varargout{1:nargout}] = care_transition_matrix(varargin{:});
        case 'timestep_audit'
            [varargout{1:nargout}] = timestep_audit(varargin{:});
        case 'summarize_care_events'
            [varargout{1:nargout}] = summarize_care_events(varargin{:});
        case 'fc_final_bulk_dictionary'
            [varargout{1:nargout}] = fc_final_bulk_dictionary(varargin{:});
        otherwise
            error('FCEntry:Action', 'Unknown fc_model_checks action.');
    end
end

% Define permitted compartment flows
function M = care_transition_matrix()
    % Rows: SE,EU,EA,UR,AR,AF1,AF2,AH1,AH2,F1R,F2H3,F2F3,F3R,H1R,H2H3,H3R.
    persistent flow

    if isempty(flow)
        edges = [1, 2; 2, 3; 2, 4; 3, 11; 4, 11; 4, 5; 4, 6; 4, 8; 4, 9; 5, 11; 6, 10; 6, 7; 7, 11; 8, 11; ...
            9, 10; ...
            10, 11];
        flow = zeros(16, 11);

        for j = 1:16
            flow(j, edges(j, 1)) = -1;
            flow(j, edges(j, 2)) = 1;
        end
    end
    M = flow;
end

% Check conservation, care access, and outcomes
function metrics = timestep_audit(X, events, Q, KH, KF, dt, p)
    M = care_transition_matrix;
    flow = double(events(2:end, 1:16));
    x = X(1:end - 1, :);
    A = x(:, 4);
    assert(all(X >= 0, 'all') && all(X == floor(X), 'all') && all(sum(X, 2) == sum(X(1, :))));
    assert(all(diff(X) == flow * M, 'all'));
    assert(all(flow * (-min(M, 0)) <= x, 'all'));
    assert(all(sum(X(:, 8:10), 2) <= KH) && all(sum(X(:, 5:7), 2) <= KF));
    C = double(events(2:end, 19));
    B = sum(flow(:, 6:9), 2);
    J = double(events(2:end, 17));
    K = double(events(2:end, 24));
    G = double(events(2:end, 18));
    q = Q(2:end);
    assert(all(B + J == C) && all(C <= A) && all(B + flow(:, 5) <= A));
    assert(all(K <= A - C) && all(G == J + K));
    assert(all(double(events(2:end, 22)) <= J) && all(double(events(2:end, 23)) <= K));
    assert(all(flow(:, 5) == sum(double(events(2:end, 22:23)), 2)));
    assert(all(q >= 0 & q <= 1) && all(abs(q(C > 0) - B(C > 0) ./ C(C > 0)) < 1e-12));
    has_remaining = (KH - sum(X(2:end, 8:10), 2) + KF - sum(X(2:end, 5:7), 2)) > 0;
    assert(all(q(C == 0) == double(has_remaining(C == 0))));
    assert(all(flow(q == 1, 5) == 0) && all(G(q == 0) == A(q == 0)));
    H = sum(X(:, 8:10), 2);
    F = sum(X(:, 5:7), 2);
    metrics = [any(H >= KH), sum(H(1:end - 1) >= KH) * dt, sum(X(1, :)) - X(end, 1), ...
        sum(flow(:, 8) + flow(:, 9)), sum(flow(:, 11)), sum(flow(:, 6) + flow(:, 7)), ...
        max(H), max(F), sum(A) * dt, sum(flow(:, 5)), X(end, 4), sum(J), sum(G) * dt, ...
        sum(C), sum(double(events(:, 20))), sum(H(1:end - 1)) * dt, sum(F(1:end - 1)) * dt, ...
        sum(double(events(:, 21))) * dt];
    assert(sum(flow(:, 3)) + X(1, 4) == sum(flow(:, 5:9), 'all') + X(end, 4));
    pr = -expm1(-dt / p(6));
    metrics = [metrics, sum(A .* (1 - q)) * dt, sum(A .* (1 - q)) * pr, ...
        sum(flow(:, 5) - G * pr), sum(flow(:, 5) - A .* (1 - q) * pr), sum(B), ...
        sum(double(events(:, 22))), sum(double(events(:, 23)))];
end

% Summarize care-related events
function metrics = summarize_care_events(X, events, Q, dt)
    % Admissions count first A-to-facility entries; hospital admissions also include transfers.
    ev = double(events);
    A = X(1:end - 1, 4);
    q = Q(2:end);
    metrics = [sum(A) * dt, sum(ev(:, 3)), sum(ev(:, 6:9), 'all'), ...
        sum(ev(:, 8:9), 'all') + sum(ev(:, 11)), sum(ev(:, 5)), sum(ev(:, 17)), ...
        sum(ev(:, 19)), sum(A .* q) / max(eps, sum(A)), sum(ev(:, 22)), sum(ev(:, 23))];
    assert(X(1, 4) + metrics(2) == X(end, 4) + metrics(3) + metrics(5));
end

% Define saved metric and array fields
function dictionary = fc_final_bulk_dictionary()
    % Column definitions copied from the final timestep_audit/summarize_care_events.
    metric = {'hospital_full_ever', 'hospital_full_days', 'cumulative_infections', ...
        'direct_hospital_admissions', ...
        'ACS_to_hospital_transfers', 'first_ACS_admissions', 'peak_hospital_occupancy', ...
            'peak_ACS_occupancy', ...
        'A_person_days', 'A_to_R', 'terminal_A', 'rejected_admission_candidates', ...
        'unserved_eligibility_person_days', 'admission_candidates', 'second_pass_ACS_admissions', ...
        'hospital_bed_days', 'ACS_bed_days', 'any_unserved_time_days', ...
            'A_weighted_inaccessibility_person_days', ...
        'expected_A_to_R_inaccessible', 'A_to_R_minus_eligible_expectation', ...
            'A_to_R_minus_weighted_expectation', ...
        'first_facility_admissions', 'A_to_R_rejected_candidates', 'A_to_R_non_candidates'};
    units = {'indicator', 'days', 'persons', 'persons', 'persons', 'persons', 'persons', 'persons', ...
        'person_days', ...
        'persons', 'persons', 'persons', 'person_days', 'persons', 'persons', 'bed_days', 'bed_days', ...
            'days', 'person_days', 'persons', 'persons', 'persons', 'persons', 'persons', 'persons'};
    care = {'A_person_days', 'cumulative_care_demand', 'first_facility_admissions', ...
        'all_hospital_admissions_including_transfers', 'A_to_R', 'rejected_candidates', ...
            'admission_candidates', ...
        'A_weighted_mean_accessibility', 'A_to_R_rejected_candidates', 'A_to_R_non_candidates'};
    cu = {'person_days', 'persons', 'persons', 'persons', 'persons', 'persons', 'persons', 'proportion', ...
        'persons', 'persons'};
    dictionary = struct('metrics', table((1:25)', string(metric(:)), string(units(:)), 'VariableNames', ...
        {'column', ...
        'name', 'unit'}), 'care', table((1:10)', string(care(:)), string(cu(:)), 'VariableNames', ...
            {'column', 'name', ...
        'unit'}), ...
        'states', {{'S', 'E', 'U', 'A', 'F_mild', 'F_presevere', 'F_severe', 'H_mild', 'H_presevere', ...
            'H_severe', 'R'}}, ...
        'event_columns', {{'S_to_E', 'E_to_U', 'E_to_A', 'U_to_R', 'A_to_R', 'A_to_F_mild', ...
            'A_to_F_presevere', ...
            'A_to_H_mild', 'A_to_H_presevere', 'F_mild_to_R', 'F_presevere_to_H_severe', ...
                'F_presevere_to_F_severe', ...
            'F_severe_to_R', 'H_mild_to_R', 'H_presevere_to_H_severe', 'H_severe_to_R', ...
                'rejected_candidates', ...
            'eligible_unserved_A', 'admission_candidates', 'second_pass_F_admissions', ...
                'any_eligible_unserved_A', ...
            'resolved_rejected_candidates', 'resolved_non_candidates', 'eligible_non_candidates', ...
            'released_and_initial_free_beds'}}, ...
        'daily_raw_columns', {{'S_at_day_boundary', 'H_occupancy_at_day_boundary', ...
            'new_daily_care_demand', 'new_daily_first_facility_admissions'}}, ...
        'array_axes', ...
            'replicate_metrics[replicate,metric,scenario]; replicate_care_metrics[replicate,care,scenario]; daily_raw[day,field,replicate,daily_index]; native Xall/Eall[time,state_or_event,replicate]; Qall[time,replicate]');
end
