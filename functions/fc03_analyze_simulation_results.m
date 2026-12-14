% FC03_ANALYZE_SIMULATION_RESULTS Validate saved outcomes and assemble result statistics.
% Supporting code for the manuscript:
%   Exploring the impact of alternate care sites on hospital strain in the
%   early stages of future pandemics: a modeling study.
% See FC_model_main.m and README.md for the study workflow and usage.

%% Select an explicit analysis operation
function varargout = fc03_analyze_simulation_results(action, varargin)
    % Explicit local post-processing and acceptance; never calls a model.
    assert(nargin >= 1, 'FCEntry:ExplicitAction', 'fc03_analyze_simulation_results requires an explicit action.');

    statistical_actions = {'policy', 'continuous', 'overload', 'infections', ...
        'outcome_distribution', 'paired', 'wilson_counts', 'paired_counts'};
    if ismember(char(action), statistical_actions)
        varargout{1} = calculate_statistics(action, varargin{:});
        return
    end

    switch char(action)
        case 'load_saved_results'
            varargout{1} = load_result_fields(varargin{:});
        case 'compact_saved_results'
            varargout{1} = compact_result_file(varargin{:});
        case 'collect_task'
            varargout{1} = read_task(varargin{:});
        case 'collect_step_arm'
            varargout{1} = read_step_arm(varargin{:});
        case 'assemble_full_run'
            varargout{1} = assemble_full_run(varargin{:});
        case 'fc_complete_local_release'
            [varargout{1:nargout}] = fc_complete_local_release(varargin{:});
        case 'fc_build_local_release'
            [varargout{1:nargout}] = fc_build_local_release(varargin{:});
        case 'fc_postprocess_quarter_day'
            [varargout{1:nargout}] = fc_postprocess_quarter_day(varargin{:});
        case 'fc_fig5_compare_statistics'
            [varargout{1:nargout}] = fc_fig5_compare_statistics(varargin{:});
        case 'fc_workflow_definition'
            [varargout{1:nargout}] = fc_workflow_definition(varargin{:});
        case 'fc_sensitivity_display'
            [varargout{1:nargout}] = fc_sensitivity_display(varargin{:});
        otherwise
            error('FCEntry:Action', 'Unknown fc03_analyze_simulation_results action.');
    end
end

%% Validate matched scenarios and calculate statistics
function result = fc_postprocess_quarter_day(spec)
    % Explicit, independent post-processing of COMPLETE committed scenario pairs.
    % Reads a local task mirror; never connects to a server or calls the model.
    if ischar(spec) || isstring(spec)
        spec = jsondecode(fileread(spec));
    end
    required = {'task_root', 'destination', 'baseline_task_id', 'intervention_task_id', ...
        'expected_inputs_sha256', 'comparison_kind'};
    assert(isstruct(spec) && isscalar(spec) && all(isfield(spec, required)), ...
        'FCPostprocess:Spec', ...
            'An explicit task mirror, new destination, task IDs, input SHA and comparison kind are required.');
    source = canonical(spec.task_root);
    destination = canonical(spec.destination);
    assert(isfolder(source), 'FCPostprocess:MissingSource', ...
        'Supply a local mirror of completed committed task data.');
    assert(~isfolder(destination) && ~isfile(destination), 'FCPostprocess:ExistingOutput', ...
        'Never overwrite an existing statistics release.');
    assert(~within(destination, source) && ~within(source, destination), 'FCPostprocess:OutputOverlap', ...
        'Statistics output must be outside the source task tree.');
    project = fileparts(fileparts(mfilename('fullpath')));
    assert(~within(destination, fullfile(project, 'output')), 'FCPostprocess:FigureDirectory', ...
        'No statistical files under output/.');
    c = jsondecode(fileread(fullfile(source, 'inputs', 'config.json')));
    assert(c.dt_days == .25 && c.days == 100 && c.block_size == 1000, 'FCPostprocess:Release', ...
        'This reader is for the approved quarter-day, 100-day release.');
    assert(strcmp(c.inputs_sha256, spec.expected_inputs_sha256), 'FCPostprocess:InputVersion', ...
        'Explicit input SHA does not match the task release.');
    assert(strcmp(digest(fullfile(source, 'inputs', 'tasks.json')), c.tasks_sha256), ...
        'FCPostprocess:TaskHash', 'Task registry hash mismatch.');
    assert(strcmp(digest(snapshot_input_file(source)), c.inputs_sha256), ...
        'FCPostprocess:InputHash', 'Frozen input file hash mismatch.');
    frozen = load('-mat', snapshot_input_file(source), 'inputs', 'bank', 'group_matrices');
    assert(isfield(frozen, 'inputs') && isfield(frozen, 'bank') && frozen.inputs.NS == 10000 && ...
        frozen.inputs.occupancy_spec.alpha == 14.6364 && frozen.inputs.occupancy_spec.beta == 5.8474 && ...
        abs(frozen.bank.scenario_grid.ps(end) - .9046435015080864) < 1e-14, ...
        'FCPostprocess:InputRelease', 'The frozen input is not the approved occupancy/severity release.');
    manifest = jsondecode(fileread(fullfile(source, 'inputs', 'code_manifest.json')));

    for q = 1:numel(manifest)
        assert(~contains(manifest(q).path, '..') && startsWith(strrep(manifest(q).path, '\', '/'), ...
            'code/'), 'FCPostprocess:SourceCode', 'Invalid source code manifest path.');
        assert(strcmp(digest(fullfile(source, manifest(q).path)), manifest(q).sha256), ...
            'FCPostprocess:SourceCode', 'Original task code snapshot is missing or changed.');
    end
    registry = jsondecode(fileread(fullfile(source, 'inputs', 'tasks.json')));
    ib = find(strcmp({registry.id}, char(spec.baseline_task_id)));
    ii = find(strcmp({registry.id}, char(spec.intervention_task_id)));
    assert(isscalar(ib) && isscalar(ii) && ib ~= ii, 'FCPostprocess:TaskIDs', ...
        'Task IDs must identify two distinct scenarios.');
    bt = registry(ib);
    it = registry(ii);
    kind = validatestring(spec.comparison_kind, {'acs', 'parameter_substitution'});

    if strcmp(kind, 'acs')
        fields = {'module', 'mode', 'virus', 'matrix_index', 'hospital_beds', 'population', ...
            'initial_exposed', 'R0_index', 'ps_index', 'pair_id'};

        for f = fields
            assert(isequal(bt.(f{1}), it.(f{1})), 'FCPostprocess:ScenarioPair', ...
                'Non-ACS scenario dimensions differ.');
        end
        assert(bt.acs_ratio == 0 && it.acs_ratio > 0, 'FCPostprocess:ACS', ...
            'The first arm must be the matching zero-ACS baseline.');
    else
        assert(isfield(spec, 'pairing_manifest'), 'FCPostprocess:SubstitutionMapping', ...
            'Parameter-substitution contrasts require an explicit pairing manifest.');
        pairs = jsondecode(fileread(spec.pairing_manifest));
        assert(isfield(pairs, 'pairs'), 'FCPostprocess:SubstitutionMapping', 'Missing approved pairs list.');
        found = arrayfun(@(x)strcmp(x.baseline_task_id, bt.id) && strcmp(x.intervention_task_id, it.id), ...
            pairs.pairs);
        assert(nnz(found) == 1 && pairs.pairs(found).paired_by_frozen_row, ...
            'FCPostprocess:SubstitutionMapping', ...
            'No unique approved frozen-row pairing.');

        for f = {'hospital_beds', 'population', 'initial_exposed', 'acs_ratio'}
            assert(isequal(bt.(f{1}), it.(f{1})), 'FCPostprocess:ScenarioPair', ...
                'Substitution scenario environment differs.');
        end
    end
    b = read_scenario(source, c, bt, frozen);
    i = read_scenario(source, c, it, frozen);
    assert(isequal(b.ID, i.ID) && isequal(b.occupancy, i.occupancy) && isequal(b.KH, i.KH), ...
        'FCPostprocess:Pairing', 'IDs, occupancy or available beds do not match.');

    if strcmp(kind, 'acs')
        assert(isequal(b.parameters, i.parameters) && isequal(b.streams, i.streams), ...
            'FCPostprocess:Pairing', 'Frozen parameters or approved paired substreams differ.');
    end
    provenance = struct('source_root', source, 'input_sha256', c.inputs_sha256, 'task_sha256', ...
        c.tasks_sha256, ...
        'signature', c.signature, 'step_days', .25, 'horizon_days', 100, 'N', 10000, 'comparison_kind', ...
            kind, ...
        'baseline_task', bt, 'intervention_task', it, 'baseline_blocks', {b.blocks}, ...
            'intervention_blocks', {i.blocks}, ...
        'source_code_manifest', manifest, 'analysis_policy', calculate_statistics('policy'));
    analysis = {'fc03_analyze_simulation_results', 'fc_project_files', ...
        'fc01_prepare_parameters'};

    if isfield(c, 'technical_fixture') && isequal(c.technical_fixture, true)
        provenance.data_purpose = 'TECHNICAL FIXTURE: NOT SIMULATED DATA, NOT FOR PUBLICATION';
    end

    for q = 1:numel(analysis)
        provenance.analysis_code_sha256.(analysis{q}) = digest(which(analysis{q}));
    end

    if isfield(spec, 'pairing_manifest')
        provenance.pairing_manifest_sha256 = digest(spec.pairing_manifest);
    end
    result = struct('status', 'VALIDATED_NO_CI_COMPUTED', 'provenance', provenance, ...
        'validation_only', isfield(spec, 'validation_only') && logical(spec.validation_only));

    if result.validation_only
        return
    end

    % Same baseline always receives the same independent Bootstrap seed across arms.
    key = [c.inputs_sha256 ':' bt.id];
    seed = 20261210;

    for ch = double(key)
        seed = mod(31 * seed + ch, 2^32 - 1);
    end
    ids = [b.ID, i.ID];
    result.bootstrap_seed = seed;
    result.baseline_probability = calculate_statistics('overload', b.metrics(:, 1));
    result.intervention_probability = calculate_statistics('overload', i.metrics(:, 1));
    result.probability_reduction = calculate_statistics('paired', b.metrics(:, 1), i.metrics(:, 1), b.ID, i.ID);
    result.baseline_mean_days = calculate_statistics('continuous', b.metrics(:, 2), b.ID, 1, seed);
    result.intervention_mean_days = calculate_statistics('continuous', i.metrics(:, 2), i.ID, 1, seed);
    result.mean_days_reduction = calculate_statistics('continuous', [b.metrics(:, 2), i.metrics(:, 2)], ids, ...
        [1 -1], seed);
    result.baseline_mean_infections = calculate_statistics('continuous', b.metrics(:, 3), b.ID, 1, seed);
    result.intervention_mean_infections = calculate_statistics('continuous', i.metrics(:, 3), i.ID, 1, seed);
    result.mean_infections_reduction = calculate_statistics('continuous', [b.metrics(:, 3), i.metrics(:, 3)], ...
        ids, [1 -1], ...
        seed);
    result.relative_infections_reduction = calculate_statistics('continuous', [b.metrics(:, 3), i.metrics(:, 3)], ...
        ids, ...
        [1 -1], seed, [1 0]);
    result.status = 'PASS';

    if isfield(provenance, 'data_purpose')
        result.status = 'PASS_TECHNICAL_FIXTURE_NOT_SIMULATION';
    end
    mkdir(destination);
    save(fullfile(destination, 'statistics.mat'), 'result', '-v7.3');
    fid = fopen(fullfile(destination, 'statistics.json'), 'w');
    assert(fid > 0);
    cl = onCleanup(@()fclose(fid));
    fprintf(fid, '%s', jsonencode(result));
end

%% Read and verify committed simulation blocks
function out = read_scenario(root, c, t, frozen)
    N = 10000;
    out = struct('ID', zeros(N, 1), 'metrics', zeros(N, 25), 'parameters', zeros(N, 10), ...
        'occupancy', zeros(N, 1), 'KH', zeros(N, 1), 'streams', zeros(N, 1), 'blocks', {{}});
    seen = false(N, 1);

    for first = 1:1000:N
        stem = sprintf('%s_%05d', t.id, first);
        folder = fullfile(root, t.module, sprintf('capacity_%03d', t.hospital_beds));
        raw = fullfile(folder, 'raw', [stem '.mat']);
        receipt = fullfile(folder, 'metrics', [stem '.ready.json']);
        assert(isfile(raw) && isfile(receipt), 'FCPostprocess:Incomplete', ...
            'Missing committed block; incomplete scenarios are never published.');
        r = jsondecode(fileread(receipt));
        assert(strcmp(r.signature, c.signature) && strcmp(r.task_id, ...
            t.id) && r.first == first && r.N == 1000, ...
            'FCPostprocess:Receipt', 'Receipt does not match this block.');
        h = digest(raw);
        assert(strcmp(h, r.sha256), 'FCPostprocess:BlockHash', 'Committed block SHA mismatch.');
        required = {'Parameter_ID', 'Simulation_ID', 'metrics', 'parameters', 'occupancy', 'KH', 'KF', ...
            'stream_ids', 'metadata', 't'};
        info = whos('-file', raw);
        assert(all(ismember(required, {info.name})), 'FCPostprocess:Schema', ...
            'Result block is missing required variables.');
        x = load('-mat', raw, required{:});
        ids = (first:first + 999)';
        assert(isequal(x.Parameter_ID, ids) && isequal(x.Simulation_ID, ...
            (t.ordinal - 1) * N + ids) && ~any(seen(ids)), ...
            'FCPostprocess:RowIDs', 'Missing, duplicated or misplaced simulation IDs.');
        assert(isequaln(x.metadata.task, t) && strcmp(x.metadata.signature, ...
            c.signature) && strcmp(x.metadata.inputs_sha256, c.inputs_sha256) && x.metadata.dt_days == ...
                .25, ...
            'FCPostprocess:Metadata', 'Result belongs to another scenario/input release.');
        assert(x.metadata.process_seed == c.process_seed && isequal(x.stream_ids, ...
            c.substream_base + t.pair_id * 100000 + ids), 'FCPostprocess:Streams', ...
                'Random stream mapping mismatch.');
        assert(isequal(x.t, (0:400)' * .25) && isequal(size(x.metrics), ...
            [1000 25]) && all(isfinite(x.metrics), ...
            'all'), 'FCPostprocess:Metrics', 'Invalid outcome matrix/time grid.');
        assert(all(x.metrics(:, 1) == 0 | x.metrics(:, 1) == 1) && all(x.metrics(:, 2) >= 0 & x.metrics(:, ...
            2) <= 100) && all(x.metrics(:, 3) >= 0), 'FCPostprocess:Outcomes', 'Illegal outcomes.');
        assert(isequal(x.KH, ceil(t.hospital_beds * t.population / 100000 * (1 - x.occupancy))) && x.KF == ...
            ceil(t.hospital_beds * t.population / 100000 * t.acs_ratio), 'FCPostprocess:Capacity', ...
            'Bed threshold mismatch.');
        assert(isequal(size(x.parameters), [1000 10]) && all(isfinite(x.parameters), ...
            'all') && all(x.occupancy >= 0 & x.occupancy <= 1), 'FCPostprocess:Parameters', ...
                'Invalid frozen rows.');
        assert(isequal(x.parameters, expected_parameters(frozen, t, ids)) && isequal(x.occupancy, ...
            frozen.inputs.occupancy(ids)), ...
            'FCPostprocess:FrozenRows', 'Saved rows do not match their frozen input IDs.');
        seen(ids) = true;
        out.ID(ids) = ids;
        out.metrics(ids, :) = x.metrics;
        out.parameters(ids, :) = x.parameters;
        out.occupancy(ids) = x.occupancy;
        out.KH(ids) = x.KH;
        out.streams(ids) = x.stream_ids;
        out.blocks{end + 1} = struct('file', raw, 'sha256', h, 'Parameter_ID_range', [first first + 999]);
    end
    assert(all(seen) && isequal(out.ID, (1:N)'), 'FCPostprocess:Incomplete', ...
        'Not all 10,000 rows are complete.');
end

function p = expected_parameters(a, t, ids)
    % Match the actual deployed mapping, without drawing or altering parameters.
    switch t.mode
        case 'native'
            p = a.inputs.profiles{t.virus}.samples(ids, 1:10);
        case 'group'
            p = a.group_matrices{t.matrix_index}(ids, 1:10);
        case 'unknown'
            s = a.bank.samples(ids, :);
            g = a.bank.scenario_grid;
            rr = g.R0(t.R0_index);
            ps = g.ps(t.ps_index);
            p = [repmat(rr, numel(ids), 1), repmat(ps, numel(ids), 1), s.pa, s.k, s.incubation_days, ...
                g.gamma_days(ids, t.ps_index), s.onset_to_admission_days, s.mild_stage_days, ...
                    s.presevere_stage_days, ...
                s.severe_stage_days];
        otherwise
            error('FCPostprocess:ParameterMode', 'Unrecognised frozen parameter mapping.');
    end
end

function p = canonical(p)
    % Shared fail-closed path guard; no JVM is required.
    p = fc_project_files('canonical', p);
end


function ok = within(p, base)
    p = canonical(p);
    base = canonical(base);
    ok = strcmpi(p, base) || startsWith(lower(p), lower([base filesep]));
end

function h = digest(p)
    assert(isfile(p), 'FCPostprocess:MissingFile', 'Cannot read source file.');
    h = fc_project_files('fc_final_digest', p);
end

%% Compare saved statistics under explicit precision rules
function [passed, audit, policy] = fc_fig5_compare_statistics(A, B, kind, context)
    % Equality policy for Fig5 acceptance, never alters either input table.
    % exact: MAT caches/recomputed native results, including NaN locations.
    % legacy_probability / legacy_reduction: named historical decimal summaries.
    % Raw arrays, inputs, IDs, RNG streams and hashes MUST NOT use a legacy policy.
    if nargin < 4
        context = '';
    end
    kind = char(kind);
    assert(ismember(kind, {'exact', 'legacy_probability', 'legacy_reduction'}));
    assert(isequal(A.Properties.VariableNames, B.Properties.VariableNames) && height(A) == height(B), ...
        'FCFig5:ComparisonSchema', 'Incompatible statistics tables.');
    probability_fields = {'overload_mc_ci_lower', 'overload_mc_ci_upper', 'overload_mc_se', ...
        'full_at_day100_mc_ci_lower', 'full_at_day100_mc_ci_upper', 'A_person_days', ...
            'A_person_days_ui_lower', ...
        'A_person_days_ui_upper', 'full_capacity_days', 'full_capacity_days_ui_lower', ...
            'full_capacity_days_ui_upper'};
    reduction_fields = {'lower_pp', 'upper_pp', 'mcse_pp', 'duration_reduction_days', ...
        'duration_reduction_mean_mc_ci_lower_days', 'duration_reduction_mean_mc_ci_upper_days', ...
            'duration_reduction_mc_se_days'};
    allowed = {};

    if strcmp(kind, 'legacy_probability')
        allowed = probability_fields;
    elseif strcmp(kind, 'legacy_reduction')
        allowed = reduction_fields;
    end
    policy = struct('revision', 'Fig5_acceptance_precision_v2_06dec2026', 'kind', kind, ...
        'decimal_significant_digits', 15, ...
        'absolute_floor', 8 * eps(1), 'relative_tolerance', 5e-15, 'decimal_binary_guard_ulps', 2, ...
        'serialized_fields', {allowed}, 'machine_arithmetic_only_fields', {{'reduction_pp'}}, ...
        'rule', ...
            'Named serialized fields must pass absolute decimal-rounding, relative, and mixed bounds together. All other fields are exact except existing reduction_pp arithmetic allowance.');

    % Nearest 15-significant-digit export contributes at most 0.5*10^(e-14),
    % hence relative error <=5e-15. Two binary ulps cover decimal-to-double input.
    % absolute_floor only stabilizes the mixed test near zero; it never bypasses
    % the tighter decimal or relative tests. No rounded value is substituted.
    audit = table(strings(0, 1), strings(0, 1), zeros(0, 1), strings(0, 1), nan(0, 1), nan(0, 1), nan(0, ...
        1), nan(0, ...
        1), ...
        nan(0, 1), nan(0, 1), nan(0, 1), nan(0, 1), false(0, 1), strings(0, 1), ...
        'VariableNames', {'context', 'field', 'row', 'comparison_kind', 'reference_value', ...
            'observed_value', 'absolute_error', ...
        'relative_error', 'absolute_limit', 'relative_limit', 'mixed_limit', 'allowed_error', 'passed', ...
            'decision'});
    passed = true;

    for j = 1:width(A)
        name = A.Properties.VariableNames{j};
        a = A{:, j};
        b = B{:, j};

        if isnumeric(a) && isnumeric(b)
            assert(iscolumn(a) && iscolumn(b), 'Only scalar-column summary tables are supported.');

            for i = 1:numel(a)
                if isequaln(a(i), b(i))
                    continue
                end
                av = double(a(i));
                bv = double(b(i));
                err = abs(av - bv);
                scale = max(abs(av), abs(bv));
                rel = err / max(scale, realmin);
                abs_limit = 0;
                rel_limit = 0;
                mixed = 0;
                limit = 0;
                ok = false;
                decision = 'exact_mismatch';

                if ~strcmp(kind, 'exact') && ismember(name, allowed) && isfinite(av) && isfinite(bv) && ...
                    scale > 0
                    exponent = floor(log10(scale));
                    quantum = 10^(exponent - 14);
                    guard = 2 * eps(scale);
                    abs_limit = .5 * quantum + guard;
                    rel_limit = policy.relative_tolerance + guard / scale;
                    mixed = policy.absolute_floor + policy.relative_tolerance * scale;
                    limit = min([abs_limit, mixed, rel_limit * scale]);
                    ok = err <= abs_limit && rel <= rel_limit && err <= mixed;
                    decision = 'documented_15_digit_view';
                elseif ~strcmp(kind, 'exact') && strcmp(name, 'reduction_pp') && isfinite(av) && isfinite(bv)

                    % Retain the old arithmetic allowance for probability-difference * 100;
                    % do not extend the decimal policy to probability point estimates.
                    abs_limit = 8 * eps(max(1, scale));
                    rel_limit = abs_limit / max(scale, realmin);
                    mixed = abs_limit;
                    limit = abs_limit;
                    ok = err <= abs_limit;
                    decision = 'unchanged_8_ulp_arithmetic';
                end
                passed = passed && ok;
                audit(end + 1, :) = {string(context), string(name), i, string(kind), av, bv, err, rel, ...
                    abs_limit, ...
                    rel_limit, mixed, limit, ok, string(decision)}; %#ok<AGROW>
            end
        else
            same = isequal(string(a), string(b));
            passed = passed && same;

            if ~same
                audit(end + 1, :) = {string(context), string(name), 1, string(kind), NaN, NaN, NaN, NaN, ...
                    0, 0, 0, 0, ...
                    false, "exact_text_mismatch"}; %#ok<AGROW>
            end
        end
    end
end

%% Describe module dependencies
function workflow = fc_workflow_definition(root)
    % Explicit computation dependencies. No result schema is assumed here.
    if nargin == 0
        root = fileparts(fileparts(mfilename('fullpath')));
    end
    Module = ["Fig4"; "Fig3A"; "Fig3B_FigS2"; "Fig5"; "FigS5"];
    Upstream = ["Prepared and validated frozen parameters"; "Compatible Fig4 results"; ...
        "Prepared inputs; reviewed substitution design"; ...
            "Prepared unknown-pathogen inputs and approved scenario grid"; ...
        "Compatible Fig4 baselines plus sensitivity settings"];
    Outputs = ["Fig4, FigS3, TableS5, TableS6, reusable baselines"; ...
        "Fig3A: extract existing results, no repeat simulations"; ...
            "Fig3B and FigS2: additional computation"; ...
        "Fig5: independent scenario simulation"; "FigS5: baseline reuse plus additional sensitivity runs"];
    Migration_status = repmat("PENDING_DISPATCHER_REVIEW", 5, 1);
    workflow = struct('root', root, 'modules', table(Module, Upstream, Outputs, Migration_status), ...
        'stages', {{'parameter_preparation', 'model_execution', 'figures_and_tables'}}, ...
        'mat_excel_schema_status', 'PENDING_RESEARCHER_REVIEW', ...
        'automatic_simulation_start', false, 'server_access', false, ...
        'statistical_computation_stage', 'model_execution', ...
        'presentation_stage', 'figures_and_tables');
end

%% Validate and package local representative outcomes
function result = fc_build_local_release(root, source)
    % Explicit local statistics/MAT assembly; no server, sampling or propagation.
    assert(isfolder(source));
    target = fullfile(root, 'output', 'FC_model_final_results.mat');

    if isfile(target)
        a = load('-mat', target, 'package_metadata');
        assert(a.package_metadata.CI_processed && strcmp(a.package_metadata.source_directory, source), ...
            'FCRelease:ExistingFile', ...
                'An existing final release belongs to a different source or lacks accepted CIs.');
        assert(isequal(a.package_metadata.statistics_policy, calculate_statistics('policy')), ...
            'FCRelease:StatisticsVersion', ...
                'Existing intervals use a different statistics policy; preserve the file and create an explicit new release.');
        manifest = jsondecode(fileread(fullfile(source, 'transfer_manifest.json')));

        for k = 1:numel(manifest.files)
            assert(strcmp(digest(fullfile(source, manifest.files(k).name)), manifest.files(k).sha256), ...
                'FCRelease:SourceChanged', 'A validated local source file has changed.');
        end
        result = struct('status', 'PASS_EXISTING_RELEASE', 'mat_file', target, 'CI_processed', true);
        return
    end
    validate_local_fig3_fig4_export(source);
    package_fig3_fig4_local(root, source);
    compute_local_fig3_fig4_ci(root, source);
    finalize_local_fig3_fig4_statistics(root, source);
    result = struct('status', 'PASS', 'mat_file', target, 'CI_processed', true);
end

function validate_local_fig3_fig4_export(folder)
    % Validate local individual-outcome package without simulation/resampling.
    maxNumCompThreads(1);
    modules = {'Fig4', 'Fig3B_FigS2'};
    expected = [280 60];
    checks = struct;
    manifest = cell(340, 1);
    index = 0;

    for z = 1:2
        a = load('-mat', fullfile(folder, [modules{z} '_individual_outcomes.mat']));
        assert(numel(a.outcomes) == expected(z) && a.provenance.step_days == .25);
        ids = cellfun(@(o) o.task.id, a.outcomes, 'UniformOutput', false);
        assert(numel(unique(ids)) == expected(z));

        for j = 1:numel(a.outcomes)
            o = a.outcomes{j};
            assert(isequal(o.Parameter_ID, (1:10000)'));
            assert(isequal(size(o.metrics), [10000 25]) && all(isfinite(o.metrics), 'all'));
            assert(all(o.metrics(:, 1) == 0 | o.metrics(:, 1) == 1));
            assert(all(o.metrics(:, 2) >= 0 & o.metrics(:, 2) <= 100));
            assert(all(o.metrics(:, 3) >= 0 & o.metrics(:, 3) <= o.task.population));
            assert(isequal(o.KH, ceil(o.task.hospital_beds * o.task.population / 100000 * (1 - ...
                o.occupancy))));
            assert(o.KF == ceil(o.task.hospital_beds * o.task.population / 100000 * o.task.acs_ratio));
            assert(isequal(o.stream_ids, a.provenance.config.substream_base + o.task.pair_id * 100000 + ...
                o.Parameter_ID));
            base = find(cellfun(@(b)b.task.pair_id == o.task.pair_id && b.task.acs_ratio == 0, a.outcomes));
            assert(isscalar(base));
            b = a.outcomes{base};
            assert(isequal(b.parameters, o.parameters) && isequal(b.occupancy, ...
                o.occupancy) && isequal(b.Parameter_ID, o.Parameter_ID) && isequal(b.stream_ids, ...
                    o.stream_ids));
            index = index + 1;
            manifest{index} = struct('task_id', o.task.id, 'module', modules{z}, ...
                'virus', o.task.virus, 'beds', o.task.hospital_beds, 'acs_ratio', o.task.acs_ratio, ...
                'pair_id', o.task.pair_id, 'N', 10000, 'first_stream', o.stream_ids(1), 'last_stream', ...
                    o.stream_ids(end));
        end
        checks.(modules{z}) = struct('status', 'PASS', 'scenarios', expected(z), 'simulations', ...
            expected(z) * 10000, ...
            'pairing', 'PASS');
        clear a;
    end
    checks.status = 'PASS';
    checks.model_runs = 0;
    checks.bootstrap_runs = 0;
    checks.CI_status = 'Raw outcomes validated; final CI postprocessing pending, no server CI adopted';
    writejson(fullfile(folder, 'local_validation.json'), checks);
    writejson(fullfile(folder, 'scenario_index.json'), manifest);
    fprintf('LOCAL_VALIDATION_PASS: 340 scenarios, 3400000 outcomes; pairing and IDs checked.\n');
end

function writejson(p, v)
    f = fopen(p, 'w');
    assert(f > 0);
    c = onCleanup(@()fclose(f));
    fprintf(f, '%s', jsonencode(v));
end

function package_fig3_fig4_local(root, source)
    % Consolidate validated individual outcomes; no CI or model calculations.
    target = fullfile(root, 'output', 'Fig3_Fig4_results.mat');
    assert(~isfile(target));
    validation = jsondecode(fileread(fullfile(source, 'local_validation.json')));
    assert(strcmp(validation.status, 'PASS'));
    a = load('-mat', fullfile(source, 'Fig4_individual_outcomes.mat'));
    fig4_outcomes = a.outcomes;
    fig4_provenance = a.provenance;
    clear a;
    a = load('-mat', fullfile(source, 'Fig3B_FigS2_individual_outcomes.mat'));
    fig3b_figs2_outcomes = a.outcomes;
    fig3b_figs2_provenance = a.provenance;
    clear a;
    package_metadata = struct('schema_version', 'fig3_fig4_individual_outcomes_v1', ...
        'step_days', .25, 'observation_days', 100, 'N_per_scenario', 10000, ...
        'Fig4_scenarios', 280, 'Fig3B_FigS2_scenarios', 60, ...
        'CI_processed', false, 'CI_status', 'PENDING_LOCAL_UNIFIED_CI_POSTPROCESSING', ...
        'server_CI_included', false, 'full_trajectories_included', false, ...
        'source_directory', source, 'Fig3A_source', ...
            'Extract corresponding baseline results from fig4_outcomes', ...
        'created_beijing', char(datetime('now', 'TimeZone', 'Asia/Shanghai')));
    metric_dictionary = jsondecode(fileread(fullfile(source, 'metric_dictionary.json')));
    transfer_manifest = jsondecode(fileread(fullfile(source, 'transfer_manifest.json')));
    pending = fullfile(source, 'Fig3_Fig4_results.pending.mat');
    assert(~isfile(pending));
    save(pending, 'fig4_outcomes', 'fig3b_figs2_outcomes', 'fig4_provenance', ...
        'fig3b_figs2_provenance', 'package_metadata', 'validation', 'metric_dictionary', ...
            'transfer_manifest', '-v7.3');
    clear fig4_outcomes fig3b_figs2_outcomes;
    b = load('-mat', pending, 'package_metadata', 'fig4_outcomes', 'fig3b_figs2_outcomes');
    assert(~b.package_metadata.CI_processed && numel(b.fig4_outcomes) == 280 && ...
        numel(b.fig3b_figs2_outcomes) == 60);
    names = {'fig4_outcomes', 'fig3b_figs2_outcomes'};
    modules = {'Fig4', 'Fig3B_FigS2'};

    for k = 1:2
        original = load('-mat', fullfile(source, [modules{k} '_individual_outcomes.mat']), 'outcomes');
        assert(isequaln(b.(names{k}), original.outcomes));
        clear original;
    end
    clear b;
    movefile(pending, target);
    fprintf('PACKAGE_PASS: exact round-trip comparison, 340 scenarios; CI pending.\n%s\n', target);
end

%% Calculate continuous and binary intervals
function compute_local_fig3_fig4_ci(root, source)
    % Current-release local outcome statistics. Never runs a transmission model.
    addpath(fullfile(root, 'functions'));
    maxNumCompThreads(1);
    policy = calculate_statistics('policy');
    assert(policy.bootstrap_replicates == 10000);
    dest = fullfile(source, 'unified_ci');

    if ~isfolder(dest)
        mkdir(dest);
    end
    diary(fullfile(dest, 'processing.log'));
    timer = tic;
    before = rng;
    f = load('-mat', fullfile(source, 'Fig4_individual_outcomes.mat'));
    O = f.outcomes;
    names = {'Flu', 'Ebola', 'SARS-CoV-2', 'SARS-CoV-1'};
    beds = [57 140 283 446 736];
    groups = cell(20, 1);
    summary = cell(280, 1);
    benefits = cell(260, 1);
    ns = 0;
    nb = 0;
    g = 0;

    for v = 1:4
        for h = 1:5
            g = g + 1;
            ix = find(cellfun(@(o)o.task.virus == v && o.task.hospital_beds == beds(h), O));
            assert(numel(ix) == 14);
            ratios = cellfun(@(o)o.task.acs_ratio, O(ix));
            [ratios, order] = sort(ratios);
            ix = ix(order);
            assert(max(abs(ratios(:)' - [0:.04:.48 .5])) < 1e-14);
            base = O{ix(1)};
            D = zeros(10000, 14);
            I = D;

            for c = 1:14
                o = O{ix(c)};
                assert(isequal(base.Parameter_ID, o.Parameter_ID) && isequal(base.stream_ids, ...
                    o.stream_ids) && isequal(base.parameters, o.parameters) && isequal(base.occupancy, ...
                        o.occupancy));
                D(:, c) = o.metrics(:, 2);
                I(:, c) = o.metrics(:, 3);
            end
            seed = 20261210;
            key = [f.provenance.config.inputs_sha256 ':' base.task.id];

            for ch = double(key)
                seed = mod(31 * seed + ch, 2^32 - 1);
            end
            cp = fullfile(dest, sprintf('group_%02d.mat', g));

            if isfile(cp)
                q = load(cp, 'record');
                record = q.record;
                assert(record.seed == seed && isequal(record.task_ids, cellfun(@(o)o.task.id, O(ix), ...
                    'UniformOutput', false)));
            else
                t = tic;
                s = RandStream(policy.bootstrap_generator, 'Seed', seed);
                bd = zeros(10000, 14);
                bi = bd;

                % Use common bootstrap rows across ACS arms and both outcomes.
                for first = 1:100:10000
                    last = min(first + 99, 10000);
                    n = last - first + 1;
                    j = randi(s, 10000, 10000, n);

                    for c = 1:14
                        bd(first:last, c) = mean(reshape(D(j, c), 10000, n), 1)';
                        bi(first:last, c) = mean(reshape(I(j, c), 10000, n), 1)';
                    end
                end
                assert(all(bi(:, 1) > 0));
                record = struct('seed', seed, 'B', 10000, 'N', 10000, 'ratios', ratios, 'virus', v, ...
                    'hospital_beds', beds(h), ...
                    'task_ids', {cellfun(@(o)o.task.id, O(ix), 'UniformOutput', false)}, ...
                    'duration_mean', mean(D), 'infections_mean', mean(I), ...
                    'duration_mean_ci', prctile(bd, [2.5 97.5], 1), ...
                    'infections_mean_ci', prctile(bi, [2.5 97.5], 1), ...
                    'duration_reduction', mean(D(:, 1) - D(:, 2:end)), ...
                    'duration_reduction_ci', prctile(bd(:, 1) - bd(:, 2:end), [2.5 97.5], 1), ...
                    'infections_reduction', mean(I(:, 1) - I(:, 2:end)), ...
                    'infections_reduction_ci', prctile(bi(:, 1) - bi(:, 2:end), [2.5 97.5], 1), ...
                    'relative_infections_reduction', 100 * (mean(I(:, 1)) - mean(I(:, 2:end))) / mean(I(:, ...
                        1)), ...
                    'relative_infections_reduction_ci', prctile(100 * (bi(:, 1) - bi(:, 2:end)) ./ bi(:, ...
                        1), ...
                        [2.5 97.5], 1), ...
                    'bootstrap_duration_means', bd, 'bootstrap_infection_means', bi, 'policy', policy, ...
                    'elapsed_seconds', toc(t), 'shared_row_indices_across_all_arms_and_outcomes', true);

                % Full 10,000-resample equivalence checks against maintained formal API.
                if g == 1
                    z = calculate_statistics('continuous', D(:, 1), base.Parameter_ID, 1, seed);
                    assert(isequal(z.bootstrap_estimates, bd(:, 1)) && isequal(z.ci, ...
                        record.duration_mean_ci(:, 1)'));
                    z = calculate_statistics('continuous', I(:, 1), base.Parameter_ID, 1, seed);
                    assert(isequal(z.bootstrap_estimates, bi(:, 1)));
                    z = calculate_statistics('continuous', [D(:, 1), D(:, 14)], ...
                        [base.Parameter_ID base.Parameter_ID], ...
                        [1 -1], seed);
                    assert(isequal(z.bootstrap_estimates, bd(:, 1) - bd(:, 14)));
                    z = calculate_statistics('continuous', [I(:, 1), I(:, 14)], ...
                        [base.Parameter_ID base.Parameter_ID], ...
                        [1 -1], seed, [1 0]);
                    assert(max(abs(z.bootstrap_estimates - 100 * (bi(:, 1) - bi(:, 14)) ./ bi(:, ...
                        1))) < 1e-12);
                    record.formal_API_equivalence = ...
                        'PASS: full 10000 draws for baseline means, paired days, relative infections';
                end
                save(cp, 'record', '-v7.3');
            end
            groups{g} = record;

            for c = 1:14
                o = O{ix(c)};
                p = calculate_statistics('overload', o.metrics(:, 1));
                ns = ns + 1;
                assert(p.estimate == mean(o.metrics(:, 1)));
                summary{ns} = struct('condition_id', o.task.id, 'pathogen', names{v}, 'hospital_beds', ...
                    beds(h), ...
                    'acs_ratio', ratios(c), ...
                    'N', 10000, 'overload_probability', p.estimate, 'overload_mc_ci_lower', p.ci(1), ...
                        'overload_mc_ci_upper', p.ci(2), ...
                    'full_capacity_days', record.duration_mean(c), 'full_capacity_days_mean_ci_lower', ...
                        record.duration_mean_ci(1, c), ...
                    'full_capacity_days_mean_ci_upper', record.duration_mean_ci(2, c), ...
                        'cumulative_infections', record.infections_mean(c), ...
                    'cumulative_infections_mean_ci_lower', record.infections_mean_ci(1, c), ...
                        'cumulative_infections_mean_ci_upper', record.infections_mean_ci(2, c));

                if c > 1
                    z = calculate_statistics('paired', base.metrics(:, 1), o.metrics(:, 1), base.Parameter_ID, ...
                        o.Parameter_ID);
                    nb = nb + 1;
                    assert(abs(z.estimate - (mean(base.metrics(:, 1)) - mean(o.metrics(:, 1)))) < 1e-14);
                    benefits{nb} = struct('baseline_id', base.task.id, 'condition_id', o.task.id, ...
                        'pathogen', names{v}, 'hospital_beds', beds(h), ...
                        'acs_ratio', ratios(c), 'N', 10000, 'reduction_pp', 100 * z.estimate, 'lower_pp', ...
                            100 * z.ci(1), 'upper_pp', 100 * z.ci(2), ...
                        'duration_reduction_days', record.duration_reduction(c - 1), ...
                            'duration_reduction_ci_lower', record.duration_reduction_ci(1, c - 1), ...
                        'duration_reduction_ci_upper', record.duration_reduction_ci(2, c - 1), ...
                            'relative_infections_reduction_percent', record.relative_infections_reduction( ...
                                c - 1), ...
                        'relative_infections_reduction_ci_lower', record.relative_infections_reduction_ci( ...
                            1, c - 1), ...
                        'relative_infections_reduction_ci_upper', record.relative_infections_reduction_ci( ...
                            2, c - 1));
                end
            end
            fprintf('CI_GROUP_PASS %d/20 virus=%d beds=%d bootstrap_seconds=%.3f total_seconds=%.3f\n', g, ...
                v, ...
                beds(h), record.elapsed_seconds, toc(timer));
        end
    end
    representative_summary = struct2table(vertcat(summary{:}));
    representative_benefits = struct2table(vertcat(benefits{:}));
    assert(height(representative_summary) == 280 && height(representative_benefits) == 260);

    % Marginal Wilson intervals for the additional parameter-substitution scenarios.
    a = load('-mat', fullfile(source, 'Fig3B_FigS2_individual_outcomes.mat'));
    ss = cell(60, 1);

    for j = 1:60
        o = a.outcomes{j};
        p = calculate_statistics('overload', o.metrics(:, 1));
        ss{j} = struct('condition_id', o.task.id, 'matrix_index', o.task.matrix_index, ...
            'hospital_beds', o.task.hospital_beds, 'N', 10000, 'overload_probability', p.estimate, ...
                'ci_lower', p.ci(1), 'ci_upper', p.ci(2));
    end
    substitution_summary = struct2table(vertcat(ss{:}));
    statistics = struct('policy', policy, 'representative_summary', representative_summary, ...
        'representative_benefits', representative_benefits, 'bootstrap_groups', {groups}, ...
            'substitution_summary', substitution_summary, ...
        'point_estimates_recomputed_from_unchanged_outcomes', true, 'CI_processed', true, ...
        'scope', ...
            'Fig4 all 280 scenario mean CIs and 260 ACS contrasts; Fig3A baseline; Fig3B/FigS2 marginal Wilson CIs', ...
        'created_beijing', char(datetime('now', 'TimeZone', 'Asia/Shanghai')));
    assert(isequal(before, rng));
    save(fullfile(dest, 'unified_statistics.mat'), 'statistics', '-v7.3');
    target = fullfile(root, 'output', 'Fig3_Fig4_results.mat');
    pending = fullfile(dest, 'Fig3_Fig4_results.pending.mat');
    assert(isfile(target) && ~isfile(pending));
    copyfile(target, pending);
    b = load(target, 'package_metadata');
    package_metadata = b.package_metadata;
    package_metadata.CI_processed = true;
    package_metadata.CI_status = 'UNIFIED_LOCAL_CI_COMPUTED';
    package_metadata.statistics_policy = policy;
    package_metadata.statistics_scope = statistics.scope;
    save(pending, 'statistics', 'package_metadata', '-append');
    q = load(pending, 'statistics', 'package_metadata');
    assert(q.package_metadata.CI_processed && height(q.statistics.representative_benefits) == 260);
    backup = fullfile(dest, 'Fig3_Fig4_results.before_CI.mat');
    assert(~isfile(backup));
    movefile(target, backup);
    movefile(pending, target);
    validation = struct('status', 'PASS', 'policy', policy, 'groups', 20, 'mean_intervals', 560, ...
        'ACS_probability_contrasts', 260, ...
        'continuous_ACS_contrasts', 780, 'substitution_marginal_Wilson_intervals', 60, ...
        'formal_API_bootstrap_equivalence', 'PASS', 'model_runs', 0, 'global_RNG_unchanged', true, ...
            'elapsed_seconds', toc(timer));
    fid = fopen(fullfile(dest, 'validation.json'), 'w');
    fprintf(fid, '%s', jsonencode(validation));
    fclose(fid);
    fprintf('UNIFIED_CI_PASS total_seconds=%.3f\n', toc(timer));
    diary off;
end

%% Assemble parameter-substitution contrasts
function finalize_local_fig3_fig4_statistics(root, source)
    % Finish mapped binary contrasts and expose current statistics for the workbook.
    addpath(fullfile(root, 'functions'));
    maxNumCompThreads(1);
    old = fullfile(root, 'output', 'Fig3_Fig4_results.mat');
    target = fullfile(root, 'output', 'FC_model_final_results.mat');
    assert(isfile(old) && ~isfile(target));
    a = load_result_fields(old, 'statistics', 'package_metadata', 'fig4_outcomes', ...
        'fig3b_figs2_outcomes');
    assert(a.package_metadata.CI_processed);
    statistics = a.statistics;
    package_metadata = a.package_metadata;
    O = [a.fig4_outcomes; a.fig3b_figs2_outcomes];
    ids = cellfun(@(o)o.task.id, O, 'UniformOutput', false);
    map = containers.Map(ids, 1:numel(ids));
    design = jsondecode(fileread(fullfile(source, 'substitution_design.json')));
    chain = design.Fig3B;

    for j = 1:numel(chain)
        o = O{map(chain(j).condition_id)};
        assert(o.task.hospital_beds == chain(j).hospital_beds_per_100k);
        z = calculate_statistics('overload', o.metrics(:, 1));
        chain(j).n_simulations = 10000;
        chain(j).probability_percent = 100 * z.estimate;
        chain(j).wilson_lower_percent = 100 * z.ci(1);
        chain(j).wilson_upper_percent = 100 * z.ci(2);
    end
    contributions = design.Fig3_Contributions;

    for j = 1:numel(contributions)
        x = O{map(contributions(j).from_condition)};
        y = O{map(contributions(j).to_condition)};
        assert(isequal(x.Parameter_ID, y.Parameter_ID) && isequal(x.occupancy, ...
            y.occupancy) && isequal(x.KH, y.KH));
        z = calculate_statistics('paired', y.metrics(:, 1), x.metrics(:, 1), y.Parameter_ID, x.Parameter_ID);
        contributions(j).n_simulations = 10000;
        contributions(j).change_pp = 100 * z.estimate;
        contributions(j).ci_lower_pp = 100 * z.ci(1);
        contributions(j).ci_upper_pp = 100 * z.ci(2);
        contributions(j).pairing = ...
            'Matched frozen parameter and occupancy rows; different process substreams retained';
    end
    statistics.substitution_chain = struct2table(chain);
    statistics.substitution_contributions = struct2table(contributions);
    statistics.scope = ...
        'Fig3/Fig4 current quarter-day release; all scenario Wilson CIs, paired binary contrasts and continuous Bootstrap CIs recomputed locally';
    package_metadata.statistics_scope = statistics.scope;
    package_metadata.release_status = 'PARTIAL_MODULE_RELEASE_FIG3_FIG4';
    package_metadata.modules_available = {'Fig3A', 'Fig3B', 'Fig4', 'FigS2', 'FigS3', 'Table S5', 'Table S6'};
    package_metadata.modules_pending = {'Fig5', 'FigS4', 'FigS5'};
    save(old, 'statistics', 'package_metadata', '-append');
    movefile(old, target);
    data = struct('metadata', package_metadata, 'policy', statistics.policy, ...
        'representative_summary', table2struct(statistics.representative_summary), ...
        'representative_benefits', table2struct(statistics.representative_benefits), ...
        'substitution_chain', chain, 'substitution_contributions', contributions);

    for j = 1:numel(statistics.bootstrap_groups)
        g = statistics.bootstrap_groups{j};
        data.bootstrap_seeds(j) = struct('virus', g.virus, 'hospital_beds', g.hospital_beds, 'seed', ...
            g.seed, 'B', g.B);
    end
    fid = fopen(fullfile(source, 'unified_ci', 'workbook_statistics.json'), 'w');
    fprintf(fid, '%s', jsonencode(data));
    fclose(fid);
    fprintf( ...
        'FINAL_MAT_PASS: Fig3/Fig4 statistics, 120 chain points and 90 matched-row binary contrasts.\n%s\n', ...
        target);
end

%% Complete future-pathogen and sensitivity modules
function report = fc_complete_local_release(root, source, destination)
    % Complete current-release compact results from accepted immutable exports.
    assert(~isfile(destination));
    base = fullfile(root, 'output', 'FC_model_final_results.mat');
    a = load_result_fields(base, 'statistics', 'package_metadata', 'fig4_outcomes');
    statistics = a.statistics;
    package_metadata = a.package_metadata;
    previous = statistics;
    [bank, inputs, ~] = fc01_prepare_parameters('current_run');
    grid = bank.scenario_grid;
    assert(isequal(size(grid.beta), [10000, 10, 10]) || numel(grid.beta) == 1000000);
    reproduction_layout = fullfile(source, 'reproduction_layout.json');

    if isfile(reproduction_layout)
        layout = jsondecode(fileread(reproduction_layout));
        roles = cellstr(string(layout.roles));
    else
        roles = {'partition_A', 'partition_B', 'partition_B_transfer'};
    end
    remaining_outcomes = cell(numel(roles), 1);
    alltasks = [];
    binary = [];
    seenids = {};

    for k = 1:numel(roles)
        folder = fullfile(source, roles{k});
        m = jsondecode(fileread(fullfile(folder, 'transfer_manifest.json')));
        assert(m.all_transfer_hashes_pass);

        for j = 1:numel(m.files)
            assert(strcmp(fc_project_files('fc_final_digest', fullfile(folder, m.files(j).name)), ...
                m.files(j).sha256));
        end
        q = load(fullfile(folder, 'remaining_outcomes.mat'));
        assert(strcmp(q.provenance.acceptance.status, 'PASS') && ...
            q.provenance.acceptance.all_hashes_checked && ...
            q.provenance.step_days == .25);
        assert(isequal(q.Parameter_ID, (1:10000)') && isequal(q.occupancy, inputs.occupancy));
        assert(strcmp(q.provenance.config.inputs_sha256, a.fig4_outcomes{1}.metadata{1}.inputs_sha256));
        assert(size(q.overload, 2) == numel(q.tasks) && size(q.overload, ...
            1) == 10000 && all(isfinite(q.capacity_days), 'all'));

        for j = 1:numel(q.tasks)
            t = q.tasks(j);
            assert(~ismember(t.id, seenids));
            seenids{end + 1} = t.id;
            rr = q.receipts(j, :);
            assert(numel(rr) == 10 && all(cellfun(@(v)v.N == 1000, rr)));
        end
        remaining_outcomes{k} = q;
        alltasks = [alltasks; q.tasks(:)];
        binary = [binary, q.overload];
    end
    assert(numel(alltasks) == 1064 && numel(unique(string({alltasks.id}))) == 1064);
    idx = find(strcmp({alltasks.module}, 'Fig5'));
    assert(numel(idx) == 1000);
    pRows = cell(1000, 1);
    bRows = cell(500, 1);
    n = 0;
    ids = (1:10000)';

    for j = 1:1000
        col = idx(j);
        t = alltasks(col);
        z = calculate_statistics('overload', binary(:, col));
        pRows{j} = struct('condition_id', string(t.id), 'hospital_beds_per_100k', t.hospital_beds, ...
            'basic_reproduction_number', grid.R0(t.R0_index), 'severe_case_proportion', ...
                grid.ps(t.ps_index), ...
            'acs_capacity_proportion', t.acs_ratio, 'N', 10000, 'events', z.events, ...
                'overload_probability', ...
            z.estimate, 'lower', z.ci(1), 'upper', z.ci(2), 'R0_index', t.R0_index, 'ps_index', ...
                t.ps_index, ...
            'pair_id', t.pair_id);

        if t.acs_ratio == .5
            b = find(strcmp({alltasks.module}, 'Fig5') & [alltasks.pair_id] == t.pair_id & ...
                [alltasks.acs_ratio] == 0);
            assert(isscalar(b));
            bt = alltasks(b);
            assert(bt.hospital_beds == t.hospital_beds && bt.R0_index == t.R0_index && bt.ps_index == ...
                t.ps_index);
            z = calculate_statistics('paired', binary(:, b), binary(:, col), ids, ids);
            n = n + 1;
            bRows{n} = struct('baseline_condition_id', string(bt.id), 'condition_id', string(t.id), ...
                'hospital_beds_per_100k', t.hospital_beds, 'basic_reproduction_number', ...
                    grid.R0(t.R0_index), ...
                'severe_case_proportion', grid.ps(t.ps_index), 'reduction_pp', 100 * z.estimate, ...
                    'lower_pp', ...
                100 * z.ci(1), 'upper_pp', 100 * z.ci(2), 'n11', z.counts(1, 1), 'n10', z.counts(1, 2), ...
                    'n01', z.counts(2, 1), 'n00', z.counts(2, 2), 'N', 10000);
        end
    end
    assert(n == 500);
    statistics.fig5_probability = struct2table(vertcat(pRows{:}));
    statistics.fig5_reduction = struct2table(vertcat(bRows{:}));
    assert(all(statistics.fig5_probability.overload_probability >= 0 & ...
        statistics.fig5_probability.overload_probability <= 1));

    % New A/B nonreference settings plus exact reused Fig4 reference settings.
    beds = [57, 57, 736, 140];
    names = ["H1N1pdm09", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
    rows = {};

    for panel = 1:2
        module = ['FigS5' char('A' + panel - 1)];

        for v = 1:4
            cols = find(strcmp({alltasks.module}, module) & [alltasks.virus] == v & ...
                [alltasks.acs_ratio] == 0);

            for col = cols
                t = alltasks(col);
                i = find(strcmp({alltasks.module}, module) & [alltasks.pair_id] == t.pair_id & ...
                    [alltasks.acs_ratio] == .5);
                assert(isscalar(i));
                it = alltasks(i);
                assert(it.population == t.population && it.initial_exposed == t.initial_exposed && ...
                    it.virus == ...
                    t.virus && it.hospital_beds == t.hospital_beds);
                z = calculate_statistics('paired', binary(:, col), binary(:, i), ids, ids);
                x = t.initial_exposed;

                if panel == 2
                    x = t.population;
                end
                rows{end + 1} = sensrow(char('A' + panel - 1), v, names(v), beds(v), x, z, t.population, ...
                    t.initial_exposed, string(t.id), string(it.id), 'new computation');
            end
            b = find(cellfun(@(o)o.task.virus == v && o.task.hospital_beds == beds(v) && ...
                o.task.acs_ratio == 0, ...
                a.fig4_outcomes));
            i = find(cellfun(@(o)o.task.virus == v && o.task.hospital_beds == beds(v) && ...
                o.task.acs_ratio == .5, ...
                a.fig4_outcomes));
            assert(isscalar(b) && isscalar(i));
            ob = a.fig4_outcomes{b};
            oi = a.fig4_outcomes{i};
            assert(isequal(ob.stream_ids, oi.stream_ids) && isequal(ob.parameters, oi.parameters));
            z = calculate_statistics('paired', ob.metrics(:, 1), oi.metrics(:, 1), ids, ids);
            x = 20;

            if panel == 2
                x = 100000;
            end
            rows{end + 1} = sensrow(char('A' + panel - 1), v, names(v), beds(v), x, z, 100000, 20, ...
                string(ob.task.id), string(oi.task.id), 'reused Fig4 reference');
        end
    end

    % Five-step validation: counts are sufficient for exact maintained paired CI.
    if isfile(reproduction_layout)
        croot = fullfile(source, 'timestep');
    else
        croot = fullfile(root, 'working/data/timestep_validation/FigS5C_five_steps_20261210/summary_export');
    end
    accept = jsondecode(fileread(fullfile(croot, 'results/acceptance.json')));
    assert(strcmp(accept.status, 'PASS') && accept.simulations == 400000 && accept.all_hashes_checked);
    cm = jsondecode(fileread(fullfile(croot, 'transfer_manifest.json')));

    for j = 1:numel(cm)
        assert(strcmp(fc_project_files('fc_final_digest', fullfile(croot, cm(j).relative)), cm(j).sha256));
    end
    maxref = 0;
    maxci = 0;

    for k = 1:20
        c = jsondecode(fileread(fullfile(croot, 'results', sprintf('scenario_pair_%02d.json', k))));
        v = c.task.pathogen_index;
        step = c.task.dt_hours / 24;
        z = calculate_statistics('paired_counts', c.stats.counts);
        maxci = max(maxci, max(abs(z.ci - c.stats.ci(:)')));
        assert(abs(z.estimate - c.stats.estimate) < 1e-14);
        rows{end + 1} = sensrow('C', v, names(v), beds(v), step, z, 100000, 20, ...
            "timestep_pair_" + k + "_ACS0", ...
            "timestep_pair_" + k + "_ACS50", 'accepted five-step current-model validation');

        if step == .25
            b = find(cellfun(@(o)o.task.virus == v && o.task.hospital_beds == beds(v) && ...
                o.task.acs_ratio == 0, ...
                a.fig4_outcomes));
            i = find(cellfun(@(o)o.task.virus == v && o.task.hospital_beds == beds(v) && ...
                o.task.acs_ratio == .5, ...
                a.fig4_outcomes));
            ref = calculate_statistics('paired', a.fig4_outcomes{b}.metrics(:, 1), a.fig4_outcomes{i}.metrics(:, ...
                1), ids, ids);
            maxref = max(maxref, max(abs([ref.estimate - z.estimate, ref.ci - z.ci])));
            assert(isequal(ref.counts, z.counts));
        end
    end
    assert(maxref < 1e-14 && maxci < 1e-14);
    statistics.sensitivity = struct2table(vertcat(rows{:}));
    assert(height(statistics.sensitivity) == 60);
    statistics.sensitivity_display = fc_sensitivity_display(statistics.sensitivity);
    statistics.completed_modules_scope = ...
        'Current Fig3/Fig4/Fig5 and FigS2/S3/S4/S5; current occupancy and corrected severity grid';
    statistics.additional_CI_policy = calculate_statistics('policy');
    statistics.final_reference_check = struct('PASS', true, 'FigS5C_quarter_day_vs_Fig4_max_error', ...
        maxref, ...
        'five_step_saved_vs_current_CI_max_error', maxci, 'reference_source', ...
        'Fig4 reference outcomes reused exactly; no independent replicate claim');

    % Preserve every accepted earlier result and full-precision CI unchanged.
    fields = fieldnames(previous);

    for j = 1:numel(fields)
        assert(isequaln(previous.(fields{j}), statistics.(fields{j})));
    end
    statistics.scope = statistics.completed_modules_scope;
    package_metadata.schema_version = 'fc_model_compact_results_v2';
    package_metadata.release_status = 'COMPLETE_REQUESTED_RESULT_MODULES';
    package_metadata.modules_available = {'Fig3A', 'Fig3B', 'Fig4', 'Fig5', 'FigS2', 'FigS3', 'FigS4', ...
        'FigS5', 'Table S5', 'Table S6'};
    package_metadata.modules_pending = {};
    package_metadata.statistics_scope = statistics.completed_modules_scope;
    package_metadata.new_modules_source = source;
    package_metadata.new_CIs_recomputed_locally = true;
    package_metadata.full_trajectories_retained_on_servers = true;

    if isfile(reproduction_layout)
        package_metadata.full_trajectories_retained_on_servers = false;
        package_metadata.simulation_origin = 'Independent local frozen-input reproduction';
        package_metadata.raw_outcome_blocks = fileparts(source);
    end
    copyfile(base, destination);
    save(destination, 'statistics', 'package_metadata', 'remaining_outcomes', '-append');
    report = struct('status', 'PASS', 'new_scenarios', 1064, 'Fig5_scenarios', 1000, 'Fig5_pairs', 500, ...
        'sensitivity_points', 60, 'previous_statistics_unchanged', true, 'reference_checks', ...
        statistics.final_reference_check, 'model_runs', 0, 'parameter_redraws', 0);
    f = fopen(fullfile(source, 'release_validation.json'), 'w');
    fprintf(f, '%s', jsonencode(report, PrettyPrint = true));
    fclose(f);
    disp(report);
end

function r = sensrow(panel, v, name, beds, x, z, pop, exposed, base, intervention, source)
    r = struct('Panel', string(panel), 'Pathogen_index', v, 'Pathogen', name, 'Hospital_beds', beds, ...
        'X_value', x, ...
        'Reduction_pp', 100 * z.estimate, 'CI_lower_pp', 100 * z.ci(1), 'CI_upper_pp', 100 * z.ci(2), ...
        'Baseline_probability', z.baseline_probability, 'ACS50_probability', z.intervention_probability, ...
        'Population', pop, 'Initial_exposed', exposed, 'N', 10000, 'n11', z.counts(1, 1), 'n10', ...
            z.counts(1, 2), ...
        'n01', z.counts(2, 1), 'n00', z.counts(2, 2), 'Baseline_task_ID', base, 'ACS50_task_ID', ...
            intervention, ...
        'Source', string(source));
end

%% Map sensitivity results to publication panels
function T = fc_sensitivity_display(original)
    % Publication mapping only. Original sampling/task identifiers remain immutable.
    assert(istable(original) && height(original) == 60);

    if ismember('Original_design_panel', original.Properties.VariableNames)
        original.Panel = original.Original_design_panel;
        original.X_value = original.Original_X_value;
        original = sortrows(original, 'Original_row_index');
        original = removevars(original, {'Original_design_panel', 'Original_X_value', ...
            'Original_row_index', 'X_unit', 'Panel_title', 'Reference_X_value'});
    end
    T = original;
    T.Original_design_panel = original.Panel;
    T.Original_X_value = original.X_value;
    T.Original_row_index = (1:height(T))';
    T.X_unit = strings(height(T), 1);
    T.Panel_title = strings(height(T), 1);
    T.Reference_X_value = zeros(height(T), 1);
    exposed = original.Panel == "A";
    population = original.Panel == "B";
    steps = original.Panel == "C";
    assert(nnz(exposed) == 20 && nnz(population) == 20 && nnz(steps) == 20);
    assert(all(original.Population(exposed) == 100000) && isequal(original.X_value(exposed), ...
        original.Initial_exposed(exposed)));
    T.Panel(population) = "A";
    T.X_unit(population) = "persons";
    T.Panel_title(population) = "A. Impact of population size";
    T.Reference_X_value(population) = 100000;
    T.Panel(exposed) = "B";
    T.X_value(exposed) = 100 * original.Initial_exposed(exposed) ./ original.Population(exposed);
    T.X_unit(exposed) = "%";
    T.Panel_title(exposed) = "B. Impact of initial exposed proportion";
    T.Reference_X_value(exposed) = .02;
    T.X_unit(steps) = "days";
    T.Panel_title(steps) = "C. Impact of simulation time step";
    T.Reference_X_value(steps) = .25;
    T = sortrows(T, {'Panel', 'Pathogen_index', 'X_value'});

    for name = original.Properties.VariableNames
        if ismember(name{1}, {'Panel', 'X_value'})
            continue
        end
        assert(isequaln(T.(name{1}), original.(name{1})(T.Original_row_index, :)), ...
            'Display mapping changed scientific data.');
    end
end


%% Statistical formulas and explicit interval policy
function out = calculate_statistics(action, varargin)
    % Shared outcome statistics; all intervals are 95%.
    % overload(states): Wilson Monte Carlo CI for a binary outcome.
    % outcome_distribution(counts): descriptive outcome percentiles, NEVER a mean CI.
    % infections is retired: use an explicit distribution or Bootstrap action.
    % paired(B,I,B_ids,I_ids): Newcombe paired method 10 for mean(B)-mean(I).
    % wilson_counts(k,n), paired_counts([n11,n10;n01,n00]): count-based validation.
    % Pair IDs identify common parameter rows, not individual patients.
    if strcmp(action, 'policy')
        out = fc_ci_policy();
        return
    end

    if strcmp(action, 'continuous')
        out = fc_continuous_bootstrap_ci(varargin{:});
        return
    end
    action = validatestring(action, {'overload', 'infections', 'outcome_distribution', 'paired', ...
        'wilson_counts', 'paired_counts'});

    switch action
        case 'overload'
            assert(isscalar(varargin), 'FCStatistics:Arguments', 'Expected one binary vector.');
            x = validate_binary(varargin{1});
            out = wilson_summary(sum(x), numel(x));
        case 'infections'
            error('FCStatistics:AmbiguousLegacyAction', ...
                'Retired ambiguous infections action. Use outcome_distribution for descriptive UI, or fc_continuous_bootstrap_ci for mean/effect CI.');
        case 'outcome_distribution'
            assert(isscalar(varargin), 'FCStatistics:Arguments', 'Expected one infection-count vector.');
            validateattributes(varargin{1}, {'numeric'}, {'real', 'vector', 'nonempty', 'finite', ...
                'nonnegative'}, mfilename, 'infections');
            x = double(varargin{1}(:));
            out = struct('estimate', mean(x), 'ui', prctile(x, [2.5, 97.5]), 'N', numel(x), ...
                'method', 'Mean and empirical 2.5/97.5 percentiles', 'interval_label', ...
                    '95% uncertainty interval');
        case 'paired'
            assert(numel(varargin) == 4, 'FCStatistics:Arguments', ...
                'Expected two binary vectors and their parameter-row IDs.');
            b = validate_binary(varargin{1});
            i = validate_binary(varargin{2});
            n = numel(b);
            assert(numel(i) == n, 'FCStatistics:PairCount', 'Paired vectors must have equal lengths.');
            ids1 = validate_ids(varargin{3}, n);
            ids2 = validate_ids(varargin{4}, n);
            assert(isequal(ids1, ids2), 'FCStatistics:PairOrder', ...
                'Parameter-row IDs must match in the same order.');
            table = [sum(b & i), sum(b & ~i); sum(~b & i), sum(~b & ~i)];
            out = newcombe_summary(table);
            out.pairing_checked = true;
        case 'wilson_counts'
            assert(numel(varargin) == 2, 'FCStatistics:Arguments', 'Expected event count and total count.');
            out = wilson_summary(varargin{1}, varargin{2});
        case 'paired_counts'
            assert(isscalar(varargin), 'FCStatistics:Arguments', 'Expected a 2-by-2 paired count table.');
            out = newcombe_summary(varargin{1});
            out.pairing_checked = false;
    end
    policy = fc_ci_policy();
    out.statistics_revision = policy.version;

    if strcmp(action, 'outcome_distribution')
        out.central_coverage = .95;
        out.interval_kind = 'outcome_distribution_uncertainty';
    else
        out.confidence_level = .95;
        out.interval_kind = 'monte_carlo_confidence';
    end
end

%% Validate outcomes and matched identifiers
function x = validate_binary(x)
    validateattributes(x, {'numeric', 'logical'}, {'real', 'vector', 'nonempty', 'finite'}, mfilename, ...
        'states');
    assert(all(x == 0 | x == 1), 'FCStatistics:Binary', ...
        'States must be binary; missing pairs are not dropped.');
    x = logical(x(:));
end

function ids = validate_ids(ids, n)
    validateattributes(ids, {'numeric'}, {'real', 'vector', 'finite', 'integer', 'positive', 'numel', n}, ...
        mfilename, ...
        'pair_ids');
    ids = double(ids(:));
    assert(numel(unique(ids)) == n, 'FCStatistics:PairIDs', 'Parameter-row IDs must be unique.');
end

%% Wilson intervals for single probabilities
function out = wilson_summary(k, n)
    validateattributes(n, {'numeric'}, {'real', 'scalar', 'finite', 'integer', 'positive', '<=', ...
        flintmax}, ...
        mfilename, 'n');
    validateattributes(k, {'numeric'}, {'real', 'scalar', 'finite', 'integer', 'nonnegative', '<=', ...
        double(n)}, ...
        mfilename, 'k');
    n = double(n);
    k = double(k);
    p = k / n;
    z = norminv(.975);
    den = 1 + z^2 / n;
    center = (p + z^2 / (2 * n)) / den;
    half = z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / den;
    ci = [max(0, center - half), min(1, center + half)];

    if k == 0
        ci(1) = 0;
    elseif k == n
        ci(2) = 1;
    end
    out = struct('estimate', p, 'ci', ci, 'N', n, 'events', k, 'mcse', sqrt(p * (1 - p) / n), ...
        'method', 'Wilson score, no continuity correction', 'interval_label', ...
            '95% Monte Carlo confidence interval');
end

%% Newcombe intervals for paired probability differences
function out = newcombe_summary(table)
    % Newcombe 1998, paired method 10; rows B=1/0, columns I=1/0.
    validateattributes(table, {'numeric'}, {'real', 'finite', 'integer', 'nonnegative', 'size', [2, 2]}, ...
        mfilename, ...
        'paired_table');
    table = double(table);
    a = table(1, 1);
    b = table(1, 2);
    c = table(2, 1);
    d = table(2, 2);
    n = sum(table, 'all');
    assert(n > 0 && n <= flintmax, 'FCStatistics:PairCount', ...
        'A positive exactly representable pair count is required.');
    s1 = wilson_summary(a + b, n);
    s2 = wilson_summary(a + c, n);
    p1 = s1.estimate;
    p2 = s2.estimate;
    delta = (b - c) / n;
    den = sqrt((a + b) * (c + d) * (a + c) * (b + d));
    covariance = a * d - b * c;

    if den == 0
        phi = 0;
    elseif covariance > 0
        phi = max(covariance - n / 2, 0) / den;
    else
        phi = covariance / den;
    end
    assert(abs(phi) <= 1 + 64 * eps, 'FCStatistics:Correlation', 'Invalid paired correlation.');
    phi = max(-1, min(1, phi));
    dl1 = max(0, p1 - s1.ci(1));
    du1 = max(0, s1.ci(2) - p1);
    dl2 = max(0, p2 - s2.ci(1));
    du2 = max(0, s2.ci(2) - p2);

    % Algebraically equivalent form avoids subtracting nearly equal square terms.
    lower = delta - sqrt((dl1 - du2)^2 + 2 * (1 - phi) * dl1 * du2);
    upper = delta + sqrt((du1 - dl2)^2 + 2 * (1 - phi) * du1 * dl2);
    assert(lower >= -1 - 64 * eps && upper <= 1 + 64 * eps && lower <= delta && upper >= delta, ...
        'FCStatistics:InvalidInterval', 'Invalid paired interval.');
    ci = [max(-1, lower), min(1, upper)];

    if n == 1
        mcse = 0;
    else
        mcse = sqrt(max(0, (b + c - (b - c)^2 / n) / (n * (n - 1))));
    end
    out = struct('estimate', delta, 'ci', ci, 'N', n, 'counts', table, 'phi', phi, 'mcse', mcse, ...
        'baseline_probability', p1, 'intervention_probability', p2, ...
        'baseline_ci', s1.ci, 'intervention_ci', s2.ci, ...
        'method', 'Newcombe paired method 10; positive-phi continuity correction', ...
        'interval_label', '95% Monte Carlo confidence interval');
end

%% Shared confidence-interval policy
function p = fc_ci_policy()
    % Single reporting policy; simulation configuration is intentionally separate.
    p = struct('version', 'ci_policy_20261210_v2', 'confidence_level', .95, ...
        'probability', 'Wilson score, no continuity correction', ...
        'probability_difference', 'Newcombe paired method10; positive-phi correction', ...
        'continuous', 'Percentile Bootstrap', 'bootstrap_replicates', 10000, ...
        'bootstrap_generator', 'mt19937ar', 'percentiles', [2.5 97.5], ...
        'paired_ids_required', true, 'outcome_UI_is_not_mean_CI', true);
end

%% Percentile bootstrap for continuous outcomes
function out = fc_continuous_bootstrap_ci(values, ids, weights, seed, denominator_weights)
    % Explicit matched-row percentile Bootstrap. Never calls a propagation model.
    % Columns are jointly resampled. IDs must be supplied for EVERY column.
    % Linear contrast: mean(values*weights'). Relative: 100*(mean*weights')/(mean*denominator').
    if nargin < 5
        denominator_weights = [];
    end
    validateattributes(values, {'numeric'}, {'2d', 'real', 'finite', 'nonempty'});
    values = double(values);
    [N, K] = size(values);
    assert(N >= 2, 'FCBootstrap:SampleSize', 'At least two matched rows required.');
    validateattributes(ids, {'numeric'}, {'2d', 'real', 'finite', 'integer', 'positive', 'size', [N K]});

    for k = 1:K
        assert(numel(unique(ids(:, k))) == N && isequal(ids(:, 1), ids(:, k)), ...
            'FCBootstrap:Pairing', 'Each column must contain the same unique IDs in the same order.');
    end
    validateattributes(weights, {'numeric'}, {'real', 'finite', 'row', 'numel', K});
    validateattributes(seed, {'numeric'}, {'real', 'finite', 'scalar', 'integer', 'nonnegative', '<=', ...
        2^32 - 1});
    relative = ~isempty(denominator_weights);

    if relative
        validateattributes(denominator_weights, {'numeric'}, {'real', 'finite', 'row', 'numel', K});
    end
    before = rng;
    policy = fc_ci_policy();
    B = policy.bootstrap_replicates;
    s = RandStream(policy.bootstrap_generator, 'Seed', seed);
    means = mean(values, 1);

    if relative
        denominator = means * denominator_weights';
        assert(denominator > 0, 'FCBootstrap:ZeroDenominator', ...
            'Relative contrast requires a positive baseline mean.');
        point = 100 * (means * weights') / denominator;
    else
        point = mean(values * weights');
    end
    draws = zeros(B, 1);

    % Share resampled row indices across all columns of the paired outcome.
    for first = 1:100:B
        last = min(first + 99, B);
        nb = last - first + 1;
        j = randi(s, N, N, nb);
        bm = zeros(nb, K);

        for k = 1:K
            bm(:, k) = mean(reshape(values(j, k), N, nb), 1)';
        end
        t = bm * weights';

        if relative
            den = bm * denominator_weights';
            assert(all(den > 0), 'FCBootstrap:ZeroBootstrapDenominator', ...
                'A resampled denominator is not positive. No draws are discarded or replaced.');
            t = 100 * t ./ den;
        end
        draws(first:last) = t;
    end
    assert(isequal(before, rng), 'FCBootstrap:GlobalRNG', 'Global model RNG was changed.');
    out = struct('estimate', point, 'ci', prctile(draws, [2.5 97.5]), 'N', N, 'B', B, ...
        'seed', double(seed), 'generator', 'mt19937ar', 'method', 'Percentile Bootstrap', ...
        'confidence_level', .95, 'interval_label', '95% Monte Carlo confidence interval', ...
        'paired', K > 1, 'column_means', means, 'contrast_weights', weights, ...
        'denominator_weights', denominator_weights, 'bootstrap_estimates', draws, ...
        'global_rng_unchanged', true, 'statistics_revision', policy.version, 'interval_kind', ...
            'monte_carlo_confidence');
end


%% Read committed reproduction exports
function o = read_task(raw, t, meta)
    o = struct('task', t, 'Parameter_ID', (1:10000)', 'Simulation_ID', ...
        (t.ordinal - 1) * 10000 + (1:10000)', ...
        'metrics', zeros(10000, 25), 'parameters', zeros(10000, 10), 'occupancy', zeros(10000, 1), ...
        'KH', zeros(10000, 1), 'KF', [], 'stream_ids', zeros(10000, 1), 'metadata', {cell(1, 10)});

    for k = 1:10
        first = (k - 1) * 1000 + 1;
        ids = first:first + 999;
        arm = 1;

        if t.reuse_task > 0
            file = fullfile(raw, sprintf('step_%02d_%05d.mat', t.reuse_task, first));
            arm = t.reuse_arm;
        else
            file = fullfile(raw, sprintf('%s_%05d.mat', t.id, first));
        end
        receipt = jsondecode(fileread([file '.ready.json']));
        assert(receipt.first == first && receipt.N == 1000 && strcmp(receipt.sha256, ...
            fc_project_files('fc_final_digest', file)));
        a = load('-mat', file, 'result');
        z = a.result;
        assert(isequal(z.Parameter_ID, ids'));

        for n = 1:1000
            v = z.results{n, arm};
            assert(v.Parameter_ID == ids(n));
            o.metrics(ids(n), :) = v.metrics;
            o.parameters(ids(n), :) = v.parameters;
            o.occupancy(ids(n)) = v.occupancy;
            o.KH(ids(n)) = v.KH;
            o.KF = v.KF;
            o.stream_ids(ids(n)) = v.stream_id;
        end
        receipt.inputs_sha256 = meta.run_config.inputs_sha256;
        o.metadata{k} = receipt;
    end
    assert(isequal(o.stream_ids, meta.run_config.substream_base + t.pair_id * 100000 + o.Parameter_ID));
end

function M = read_step_arm(raw, k, arm)
    M = zeros(10000, 25);

    for first = 1:1000:10000
        file = fullfile(raw, sprintf('step_%02d_%05d.mat', k, first));
        r = jsondecode(fileread([file '.ready.json']));
        assert(strcmp(r.sha256, fc_project_files('fc_final_digest', file)));
        a = load('-mat', file, 'result');

        for n = 1:1000
            M(first + n - 1, :) = a.result.results{n, arm}.metrics;
        end
    end
end

%% Assemble a complete independent run without repeating finished statistics
function report = assemble_full_run(root, source)
    target = fullfile(root, 'output', 'FC_model_final_results.mat');
    record_file = fullfile(root, 'working', 'reproduction', 'analysis_complete.json');
    if isfile(record_file)
        report = jsondecode(fileread(record_file));
        assert(strcmp(report.source, source) && strcmp(report.mat_file, target) && ...
            strcmp(digest(target), report.mat_sha256), 'FCRelease:ResumeHash', ...
            'Completed analysis changed; preserve it and inspect before continuing.');
        return
    end

    staged = fullfile(root, 'working', 'reproduction', 'completed_results.mat');
    backup = fullfile(root, 'working', 'reproduction', 'Fig3_Fig4_results.mat');
    % Recover only the interruption between the two verified promotion moves.
    if ~isfile(target) && isfile(backup) && isfile(staged)
        v = load('-mat', staged, 'package_metadata');
        assert(strcmp(v.package_metadata.release_status, 'COMPLETE_REQUESTED_RESULT_MODULES') && ...
            strcmp(v.package_metadata.new_modules_source, source));
        movefile(staged, target);
    end
    complete = false;
    if isfile(target)
        v = load('-mat', target, 'package_metadata');
        complete = strcmp(v.package_metadata.release_status, 'COMPLETE_REQUESTED_RESULT_MODULES');
        if complete
            assert(strcmp(v.package_metadata.new_modules_source, source));
        end
    end
    if ~complete
        fc_build_local_release(root, source);
        if ~isfile(staged)
            fc_complete_local_release(root, source, staged);
        end
        v = load('-mat', staged, 'package_metadata');
        assert(strcmp(v.package_metadata.release_status, 'COMPLETE_REQUESTED_RESULT_MODULES') && ...
            strcmp(v.package_metadata.new_modules_source, source));
        assert(~isfile(backup), 'FCRelease:ExistingBackup', ...
            'Preserve an existing promotion backup; inspect before continuing.');
        movefile(target, backup);
        movefile(staged, target);
    end
    report = struct('status', 'ANALYSIS_COMPLETE', 'source', source, ...
        'mat_file', target, 'mat_sha256', digest(target));
    writejson(record_file, report);
end

%% Read shared-storage results through the original scientific field interface
function value = load_result_fields(file, varargin)
    if isempty(varargin)
        value = load('-mat', file);
    else
        value = load('-mat', file, varargin{:});
    end
    names = {'fig4_outcomes', 'fig3b_figs2_outcomes'};
    dictionary = [];
    for k = 1:numel(names)
        field = names{k};
        if ~isfield(value, field)
            continue
        end
        cells = value.(field);
        for j = 1:numel(cells)
            if ~isfield(cells{j}, 'shared_ref')
                continue
            end
            if isempty(dictionary)
                extra = load('-mat', file, 'shared_data');
                dictionary = extra.shared_data;
                assert(strcmp(dictionary.schema_version, 'fc_shared_outcomes_v1'));
            end
            ref = cells{j}.shared_ref;
            item = rmfield(cells{j}, 'shared_ref');
            item.parameters = dictionary.parameters{ref.parameter_index};
            item.occupancy = dictionary.occupancy;
            item.Parameter_ID = dictionary.Parameter_ID;
            cells{j} = orderfields(item, ref.original_fields);
        end
        value.(field) = cells;
    end
    if isempty(varargin)
        internal = intersect(fieldnames(value), {'shared_data', 'storage_metadata'});
        value = rmfield(value, internal);
    end
end

function report = compact_result_file(source, destination, frozen_inputs)
    % Change representation only. Do not recompute any statistics or parameters.
    assert(isfile(source) && isfile(frozen_inputs) && ~isfile(destination));
    caller_rng = rng;
    value = load('-mat', source);
    assert(~isfield(value, 'shared_data'), 'Source is already compact.');
    frozen = load('-mat', frozen_inputs, 'inputs', 'group_matrices');
    shared_data = struct('schema_version', 'fc_shared_outcomes_v1', ...
        'parameters', {{}}, 'parameter_sources', {{}}, 'occupancy', [], 'Parameter_ID', []);
    fields = {'fig4_outcomes', 'fig3b_figs2_outcomes'};
    count = 0;
    for k = 1:numel(fields)
        cells = value.(fields{k});
        for j = 1:numel(cells)
            item = cells{j};
            if item.task.matrix_index == 0
                expected = frozen.inputs.profiles{item.task.virus}.samples(:, 1:10);
                label = sprintf('inputs.profiles{%d}.samples(:,1:10)', item.task.virus);
            else
                expected = frozen.group_matrices{item.task.matrix_index};
                label = sprintf('group_matrices{%d}', item.task.matrix_index);
            end
            assert(isequaln(item.parameters, expected));
            index = find(strcmp(shared_data.parameter_sources, label));
            if isempty(index)
                index = numel(shared_data.parameters) + 1;
                shared_data.parameters{index} = item.parameters;
                shared_data.parameter_sources{index} = label;
            else
                assert(isequaln(shared_data.parameters{index}, item.parameters));
            end
            if count == 0
                shared_data.occupancy = item.occupancy;
                shared_data.Parameter_ID = item.Parameter_ID;
            end
            assert(isequaln(item.occupancy, shared_data.occupancy) && ...
                isequaln(item.Parameter_ID, shared_data.Parameter_ID));
            assert(isequaln(item.occupancy, frozen.inputs.occupancy));
            ref = struct('parameter_index', index, 'original_fields', {fieldnames(item)});
            cells{j} = rmfield(item, {'parameters', 'occupancy', 'Parameter_ID'});
            cells{j}.shared_ref = ref;
            count = count + 1;
        end
        value.(fields{k}) = cells;
    end
    assert(count == 340 && numel(shared_data.parameters) == 16);
    value.shared_data = shared_data;
    value.storage_metadata = struct('schema_version', 'fc_shared_results_v1', ...
        'source_sha256', digest(source), 'frozen_inputs_sha256', digest(frozen_inputs), ...
        'scenarios', count, 'parameter_sets', numel(shared_data.parameters), ...
        'statistics_recomputed', false, 'parameters_redrawn', false);
    save(destination, '-struct', 'value', '-v7.3');
    assert(isequal(caller_rng, rng));
    info = dir(destination);
    report = struct('status', 'PASS_CANDIDATE_WRITTEN', 'bytes', info.bytes, ...
        'scenarios', count, 'parameter_sets', numel(shared_data.parameters), ...
        'source_sha256', value.storage_metadata.source_sha256, ...
        'statistics_recomputed', false);
end

function file = snapshot_input_file(source)
    % Read an explicit run snapshot; old snapshots keep their original hash.
    file = fullfile(source, 'inputs', 'FC_model_frozen_inputs.mat');
    if ~isfile(file)
        file = fullfile(source, 'inputs', 'job_inputs.mat');
    end
    assert(isfile(file), 'No frozen input in the selected run snapshot.');
end
