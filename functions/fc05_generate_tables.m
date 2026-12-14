% FC05_GENERATE_TABLES Create the publication workbook from saved MAT inputs.
% Supporting code for Exploring the impact of alternate care sites on hospital
% strain in the early stages of future pandemics: a modeling study.
% All values come from accepted saved statistics; this file does not calculate
% confidence intervals, sample parameters or run a transmission model.
% Usage: fc05_generate_tables(result_mat, frozen_input_mat, new_workbook)
% No Python, workbook template, Excel automation, .NET or network is required.

%% S1. Check the current frozen inputs and write saved result values
function report = fc05_generate_tables(mat_file, frozen_input_file, destination)
    assert(isfile(mat_file) && isfile(frozen_input_file) && ~isfile(destination));
    caller_rng = rng;
    a = load('-mat', mat_file, 'statistics', 'package_metadata');
    s = a.statistics;
    assert(a.package_metadata.CI_processed && s.CI_processed);
    frozen = load('-mat', frozen_input_file, 'bank', 'inputs', 'bundle_metadata');
    assert(all(isfield(frozen, {'bank', 'inputs', 'bundle_metadata'})), ...
        'FCWorkbook:FrozenBundle', 'Use the approved consolidated frozen-input MAT.');
    assert(strcmp(frozen.bundle_metadata.schema_version, 'fc_frozen_input_bundle_v1'));
    assert(frozen.inputs.NS == 10000 && height(frozen.bank.samples) == 10000);
    assert(isequal(frozen.bank.samples.Parameter_ID, (1:10000)'));
    assert(frozen.bank.scenario_grid.ps(end) == 0.9046435015080864);
    assert(isequal(unique(s.fig5_probability.severe_case_proportion), ...
        frozen.bank.scenario_grid.ps(:)));
    assert(isequal(unique(s.fig5_probability.basic_reproduction_number), ...
        frozen.bank.scenario_grid.R0(:)));
    assert(all(s.fig5_probability.N == frozen.inputs.NS));
    root = fileparts(fileparts(mfilename('fullpath')));
    work = fullfile(root, 'working');
    if ~isfolder(work)
        mkdir(work);
    end
    staged = [tempname(work) '.xlsx'];
    assert(~isfile(staged));
    info = { ...
        'FC_model current results', 'PARTIAL: Fig3 and Fig4 modules'; ...
        'Simulation time step (days)', .25; 'Observation period (days)', 100; ...
        'Simulations per scenario', 10000; 'Fig4 scenarios', 280; ...
        'Additional Fig3B / FigS2 scenarios', 60; ...
        'Available modules', 'Fig3A, Fig3B, Fig4, FigS2, FigS3, Table S5, Table S6'; ...
        'Not included yet', 'Fig5, FigS4 and FigS5'; ...
        'Hospital overload probability CI', s.policy.probability; ...
        'Paired probability difference CI', s.policy.probability_difference; ...
        'Continuous mean / effect CI', '10000 percentile Bootstrap resamples; paired rows for effects'; ...
        'Statistics revision', s.policy.version; ...
        'Background occupancy', 'Beta(14.6364, 5.8474)'; ...
        'Historical results', 'Preserved separately; no historical outcomes included in this workbook'; ...
        'Detailed individual outcomes', 'output/FC_model_final_results.mat'};
    writecell(info, staged, 'Sheet', 'README', 'Range', 'A1', 'UseExcel', false);
    writecell(paper_heading_cells(5), staged, 'Sheet', 'Table S5', 'UseExcel', false);
    writecell(paper_heading_cells(6), staged, 'Sheet', 'Table S6', 'UseExcel', false);
    T = s.representative_summary;
    B = s.representative_benefits;
    base = T(T.acs_ratio == 0, :);
    assert(height(base) == 20);
    writetable(T, staged, 'Sheet', 'Representative_Outcome_Means', 'UseExcel', false);
    writetable(B, staged, 'Sheet', 'ACS_Intervention_Effects', 'UseExcel', false);
    writetable(s.substitution_chain, staged, 'Sheet', 'Substitution_Sequence', 'UseExcel', false);
    writetable(s.substitution_contributions, staged, 'Sheet', ...
        'Substitution_Contributions', 'UseExcel', false);

    % Join the saved avoidance columns by unique condition IDs, never by position.
    probability = s.fig5_probability;
    avoidance = probability;
    avoidance.avoiding_probability = 1 - avoidance.overload_probability;
    avoidance.avoiding_CI_lower = 1 - avoidance.upper;
    avoidance.avoiding_CI_upper = 1 - avoidance.lower;
    assert(height(probability) == 1000 && numel(unique(probability.condition_id)) == 1000);
    assert(numel(unique(avoidance.condition_id)) == 1000);
    [matched, order] = ismember(probability.condition_id, avoidance.condition_id);
    assert(all(matched) && numel(unique(order)) == 1000);
    for name = {'avoiding_probability', 'avoiding_CI_lower', 'avoiding_CI_upper'}
        probability.(name{1}) = avoidance.(name{1})(order);
    end
    writetable(probability, staged, 'Sheet', 'Future_Pathogen_Probabilities', 'UseExcel', false);
    assert(height(s.fig5_reduction) == 500);
    writetable(s.fig5_reduction, staged, 'Sheet', 'Future_Pathogen_Effects', 'UseExcel', false);
    display = s.sensitivity_display;
    assert(height(display) == 60);
    panels = [display(display.Panel == "A", :); display(display.Panel == "B", :); ...
        display(display.Panel == "C", :)];
    assert(height(panels) == 60 && all(ismember({'Panel', 'X_unit', ...
        'Reference_X_value', 'Baseline_task_ID', 'ACS50_task_ID'}, panels.Properties.VariableNames)));
    writetable(panels, staged, 'Sheet', 'Sensitivity_Analysis', 'UseExcel', false);
    names = {'H1N1pdm09', 'Ebola', 'SARS-CoV-2', 'SARS-CoV-1'};
    source_names = {'Flu', 'Ebola', 'SARS-CoV-2', 'SARS-CoV-1'};
    beds = [57 140 283 446 736];
    acs = [.08 .16 .32 .5];
    rows5 = cell(80, 16);
    rows6 = cell(80, 15);
    n = 0;

    for h = 1:5
        for v = 1:4
            b = T(strcmp(T.pathogen, source_names{v}) & T.hospital_beds == beds(h) & T.acs_ratio == 0, :);
            assert(height(b) == 1);
            row = 7 + (h - 1) * 6 + v - 1;
            display5 = cell(1, 5);
            display6 = cell(1, 5);
            display5{1} = table_days_text(b.full_capacity_days, b.full_capacity_days_mean_ci_lower, ...
                b.full_capacity_days_mean_ci_upper);
            display6{1} = table_infections_text(b.cumulative_infections, ...
                b.cumulative_infections_mean_ci_lower, ...
                b.cumulative_infections_mean_ci_upper, true);

            for c = 1:4
                z = B(strcmp(B.pathogen, source_names{v}) & B.hospital_beds == beds(h) & abs(B.acs_ratio - ...
                    acs(c)) < ...
                    1e-12, :);
                assert(height(z) == 1);
                i = T(strcmp(T.condition_id, z.condition_id), :);
                assert(height(i) == 1);
                n = n + 1;
                display5{c + 1} = table_days_text(z.duration_reduction_days, ...
                    z.duration_reduction_ci_lower, ...
                    z.duration_reduction_ci_upper);
                display6{c + 1} = table_infections_text(z.relative_infections_reduction_percent, ...
                    z.relative_infections_reduction_ci_lower, z.relative_infections_reduction_ci_upper, ...
                        false);
                seed = s.bootstrap_groups{find(cellfun(@(g)g.virus == v && g.hospital_beds == beds(h), ...
                    s.bootstrap_groups))}.seed;
                rows5(n, :) = {beds(h), names{v}, acs(c), char(b.condition_id), char(z.condition_id), ...
                    b.full_capacity_days, i.full_capacity_days, ...
                    z.duration_reduction_days, z.duration_reduction_ci_lower, ...
                        z.duration_reduction_ci_upper, 10000, ...
                        'Current quarter-day individual outcomes', ...
                    'Matched Parameter_ID and process substream', ...
                        sprintf('Paired percentile Bootstrap; B=10000; seed=%.0f', seed), ...
                    b.full_capacity_days_mean_ci_lower, b.full_capacity_days_mean_ci_upper};
                rows6(n, :) = {beds(h), names{v}, acs(c), char(b.condition_id), char(z.condition_id), ...
                    b.cumulative_infections, i.cumulative_infections, ...
                    z.relative_infections_reduction_percent, z.relative_infections_reduction_ci_lower, ...
                        z.relative_infections_reduction_ci_upper, ...
                    10000, 10000, seed, b.cumulative_infections_mean_ci_lower, ...
                        b.cumulative_infections_mean_ci_upper};
            end
            writecell([{names{v}}, display5], staged, 'Sheet', 'Table S5', 'Range', sprintf('A%d', row), ...
                'UseExcel', false);
            writecell([{names{v}}, display6], staged, 'Sheet', 'Table S6', 'Range', sprintf('A%d', row), ...
                'UseExcel', false);
        end
    end
    headers5 = {'hospital_beds_per_100000', 'pathogen', 'acs_capacity_proportion', ...
        'baseline_condition_ID', 'intervention_condition_ID', ...
        'baseline_mean_days', 'intervention_mean_days', 'paired_mean_reduction_days', 'MC95_lower_days', ...
            'MC95_upper_days', 'N_paired', ...
        'baseline_source', 'paired_source', 'CI_method', 'baseline_mean_MC95_lower_days', ...
            'baseline_mean_MC95_upper_days'};
    headers6 = {'hospital_beds_per_100k', 'pathogen', 'acs_capacity_proportion', 'baseline_condition_id', ...
        'acs_condition_id', 'baseline_mean_cumulative_infections', 'acs_mean_cumulative_infections', ...
            'relative_reduction_percent', ...
        'relative_reduction_CI_lower_percent', 'relative_reduction_CI_upper_percent', 'n_simulations', ...
            'bootstrap_replicates', ...
        'bootstrap_seed', 'baseline_mean_MC95_lower_infections', 'baseline_mean_MC95_upper_infections'};
    writecell([headers5; rows5], staged, 'Sheet', 'Table S5', 'Range', 'A44', 'UseExcel', false);
    writecell([headers6; rows6], staged, 'Sheet', 'Table S6', 'Range', 'A44', 'UseExcel', false);
    writecell({ ...
        'Table S5. Cumulative time at or above hospital capacity and reductions associated with ACS activation across four representative PHEIC-level pathogens and five traditional hospital capacity levels.'}, ...
        staged, 'Sheet', 'Table S5', 'Range', 'A1', 'UseExcel', false);
    writecell({ ...
        'Table S6. Effects of ACSs on cumulative infections across different traditional hospital capacity levels and representative PHEIC-level pathogens.'}, ...
        staged, 'Sheet', 'Table S6', 'Range', 'A1', 'UseExcel', false);
    note5 = [ ...
        'Note: Cumulative days at hospital capacity are counted over 100 days when traditional hospital occupancy reached or exceeded available capacity. Means include all 10,000 simulations, including zero days. Parentheses show 95% Monte Carlo CIs from 10,000 percentile Bootstrap resamples. Reductions use paired simulation IDs relative to 0% ACS. Positive values indicate fewer days. ACS capacity is relative to total traditional hospital beds. ' ...
        char(8224) ...
            ' The estimate and both confidence limits have absolute values below 0.1 days. Full-precision values are below.'];
    note6 = ...
        'Note: Cumulative infections are counted over 100 days per 100,000 population. Parentheses show 95% Monte Carlo CIs from 10,000 percentile Bootstrap resamples. Baseline means use ordinary resampling; relative reductions use paired IDs and equal 100 x (baseline mean - ACS mean) / baseline mean. Positive values indicate reductions. ACS capacity is relative to total traditional hospital beds. Full-precision values are below.';
    writecell({note5}, staged, 'Sheet', 'Table S5', 'Range', 'A36', 'UseExcel', false);
    writecell({note6}, staged, 'Sheet', 'Table S6', 'Range', 'A36', 'UseExcel', false);

    % Explain the approved old-to-new mapping inside the workbook itself.
    writecell({'FC_model current results', 'COMPLETE: current result modules'; ...
        'Available modules', 'Fig3-5, FigS1-S5, Table S5 and Table S6'; ...
        'Time step (days)', .25; 'Observation period (days)', 100; ...
        'Scope', 'Empirical-Beta occupancy and corrected severity grid'; ...
        'Sensitivity reference', 'Matched Fig4 reference results'; ...
        'Fig5 scenario count', 1000; 'Fig5 ACS pairs', 500; ...
        'Continuous CIs', 'Saved 10000 percentile Bootstrap results; paired effects'; ...
        'Binary CIs', 'Wilson score; Newcombe paired method 10'; ...
        'Background occupancy', 'Beta(14.6364, 5.8474)'; ...
        'Complete raw trajectories', 'Retained in the original research archive'; ...
        'Detailed individual outcomes', 'output/FC_model_final_results.mat'; ...
        'Historical results', 'Not mixed with the current parameter release'; ...
        'Statistics revision', s.policy.version; ...
        'Sensitivity A', 'Population size; X_value in persons'; ...
        'Sensitivity B', 'Initial exposed proportion; X_value in percent'; ...
        'Sensitivity C', 'Simulation time step; X_value in days'; ...
        'Provenance', 'Original panels, task IDs, raw X and reference settings retained'}, ...
        staged, 'Sheet', 'README', 'UseExcel', false);
    mapping = {
        'Previous sheet', 'Current sheet', 'Mapping / manuscript use';
        'README', 'README', 'Workbook guide and this mapping';
        'Fig3A', 'Representative_Outcome_Means', 'Filter acs_ratio = 0; 20 baseline rows';
        'Fig3B', 'Substitution_Sequence', 'All 120 sequential-substitution rows; Fig3B';
        'Fig3_Contributions', 'Substitution_Contributions', 'All 90 contribution rows; FigS2';
        'Fig4_Overload', 'Representative_Outcome_Means', 'All 280 scenarios and three outcome means';
        'Fig4_Infections', 'ACS_Intervention_Effects', 'All 260 paired effects; three outcomes; Fig4/S3';
        'Fig5_Probability', 'Future_Pathogen_Probabilities', 'All 1000 scenarios and original columns';
        'FigS4_Probability', 'Future_Pathogen_Probabilities', 'Add three avoidance columns by condition_id';
        'Fig5_Reduction', 'Future_Pathogen_Effects', 'All 500 saved paired effects and CIs; Fig5';
        'FigS5A', 'Sensitivity_Analysis', '20 rows; Panel A; population size';
        'FigS5B', 'Sensitivity_Analysis', '20 rows; Panel B; initial exposed proportion';
        'FigS5C', 'Sensitivity_Analysis', '20 rows; Panel C; time step';
        'Table S5', 'Table S5', 'Manuscript table and full-precision details unchanged';
        'Table S6', 'Table S6', 'Manuscript table and full-precision details unchanged'};
    writecell(mapping, staged, 'Sheet', 'README', 'Range', 'A22', 'UseExcel', false);

    % Restore the same published display properties after MATLAB value writes.
    % Cell values and numeric XML text remain untouched by the native formatter.
    apply_publication_format(staged, root);

    % Reopen and compare every full-precision table entry against the source.
    q5 = readcell(staged, 'Sheet', 'Table S5', 'Range', 'A45:P124', 'UseExcel', false);
    q6 = readcell(staged, 'Sheet', 'Table S6', 'Range', 'A45:O124', 'UseExcel', false);
    compare_workbook_cells(q5, rows5);
    compare_workbook_cells(q6, rows6);
    baseline_check = readtable(staged, 'Sheet', 'Representative_Outcome_Means', 'UseExcel', false);
    assert(nnz(baseline_check.acs_ratio == 0) == 20);
    assert(height(readtable(staged, 'Sheet', 'Representative_Outcome_Means', 'UseExcel', false)) == 280);
    assert(isequal(caller_rng, rng), 'Presentation changed the global random stream.');
    movefile(staged, destination);
    report = struct('status', 'PASS', 'workbook', destination, 'scope', ...
        string(a.package_metadata.release_status), ...
        'frozen_inputs', frozen_input_file, 'external_template_required', false, ...
        'TableS5_baselines', 20, 'TableS5_effects', 80, 'TableS6_baselines', ...
            20, ...
            'TableS6_effects', 80, ...
        'CI_policy', s.policy, 'external_Python_required', false, 'external_R_or_Excel_required', false, ...
            'full_precision_cell_checks', 'PASS');
    fprintf('WORKBOOK_PASS: %s\n', destination);
end


%% S2. Apply the explicit publication format to a newly written workbook
function apply_publication_format(book, root)
    folder = tempname(fullfile(root, 'working'));
    mkdir(folder);
    cleanup = onCleanup(@()cleanup_folders({folder}));
    unzip(book, folder);
    sheets = sheet_map(folder);
    definition = publication_definition();
    assert(isequal({sheets.name}, {definition.sheets.name}));
    before = workbook_values(folder, sheets);
    write_style_catalog(folder, definition);
    workbook = xml_document(fullfile(folder, 'xl', 'workbook.xml'));
    for k = 1:numel(sheets)
        schema = definition.sheets(k);
        d = xml_document(sheets(k).file);
        sheet = d.getDocumentElement();
        remove_tables(folder, sheets(k).file, sheet);
        xml_remove(sheet, {'sheetPr','sheetViews','sheetFormatPr','pageSetup', ...
            'pageMargins','printOptions','headerFooter','sheetProtection', ...
            'dataValidations','rowBreaks','colBreaks','autoFilter'});
        [~, row_nodes] = ensure_grid(d, 1, schema.rows, schema.columns);
        index = cell_index(d);
        row_index = containers.Map('KeyType', 'double', 'ValueType', 'any');
        for j = 1:numel(row_nodes)
            clear_attributes_except(row_nodes{j}, {'r'});
            row_index(str2double(row_nodes{j}.getAttribute('r'))) = row_nodes{j};
        end
        for j = 1:size(schema.regions, 1)
            range = schema.regions{j, 1};
            points = strsplit(range, ':');
            [first_row, first_col] = cell_position(points{1});
            [last_row, last_col] = cell_position(points{end});
            style = sprintf('%d', schema.regions{j, 2});
            for row = first_row:last_row
                for col = first_col:last_col
                    cell_node = index(sprintf('%s%d', column_name(col), row));
                    cell_node.setAttribute('s', style);
                end
            end
        end
        % Row/column declarations include approved style-only blank regions.
        for j = 1:size(schema.row_formats, 1)
            span = schema.row_formats{j, 1};
            for row = span(1):span(2)
                n = row_index(row);
                copy_literal_attributes(n, schema.row_formats{j, 2});
                n.setAttribute('s', sprintf('%d', schema.row_formats{j, 3}));
            end
        end
        xml_remove(sheet, {'cols'});
        cols = ensure_section(d, sheet, 'cols');
        for j = 1:size(schema.column_formats, 1)
            n = d.createElementNS(spreadsheet_ns(), 'col');
            copy_literal_attributes(n, schema.column_formats{j, 2});
            n.setAttribute('style', sprintf('%d', schema.column_formats{j, 3}));
            cols.appendChild(n);
        end
        for j = 1:size(schema.parts, 1)
            replace_sheet_fragment(d, sheet, schema.parts{j, 1}, schema.parts{j, 2});
        end
        xml_remove(sheet, {'mergeCells'});
        if ~isempty(schema.merges)
            merges = ensure_section(d, sheet, 'mergeCells');
            merges.setAttribute('count', sprintf('%d', numel(schema.merges)));
            for j = 1:numel(schema.merges)
                n = d.createElementNS(spreadsheet_ns(), 'mergeCell');
                n.setAttribute('ref', schema.merges{j});
                merges.appendChild(n);
            end
        end
        dimension = ensure_section(d, sheet, 'dimension');
        dimension.setAttribute('ref', sprintf('A1:%s%d', ...
            column_name(schema.columns), schema.rows));
        set_print_names(workbook, k - 1, schema.name, schema.print_area, schema.print_title_rows);
        save_xml(d, sheets(k).file);
        fprintf('PUBLICATION_SHEET_PASS %s\n', schema.name);
    end
    % Workbook-wide view, calculation and theme definitions contain no data.
    for k = 1:size(definition.workbook_parts, 1)
        name = definition.workbook_parts{k, 1};
        old = first_child(workbook.getDocumentElement(), name);
        replacement = literal_node(workbook, definition.workbook_parts{k, 2});
        if isempty(old)
            workbook.getDocumentElement().appendChild(replacement);
        else
            workbook.getDocumentElement().replaceChild(replacement, old);
        end
    end
    save_xml(workbook, fullfile(folder, 'xl', 'workbook.xml'));
    install_theme(folder, definition.theme);
    remove_unused_table_parts(folder);
    after = workbook_values(folder, sheets);
    assert(isequal(before.keys, after.keys) && isequal(before.values, after.values), ...
        'FCWorkbook:ValuesChanged', 'Formatting changed a value, formula or numeric XML literal.');
    repaired = [tempname(fullfile(root, 'working')) '.xlsx'];
    zip_workbook_package(folder, repaired);
    movefile(repaired, book, 'f');
end

function write_style_catalog(folder, definition)
    parser = matlab.io.xml.dom.Parser;
    d = parser.parseString(['<styleSheet xmlns="' spreadsheet_ns() '"></styleSheet>']);
    root = d.getDocumentElement();
    num = d.createElementNS(spreadsheet_ns(), 'numFmts');
    root.appendChild(num);
    format_ids = definition.format_builtin_ids;
    custom_count = 0;
    for k = 1:numel(format_ids)
        if format_ids(k) < 0
            format_ids(k) = 164 + custom_count;
            n = d.createElementNS(spreadsheet_ns(), 'numFmt');
            n.setAttribute('numFmtId', sprintf('%d', format_ids(k)));
            n.setAttribute('formatCode', definition.formats{k});
            num.appendChild(n);
            custom_count = custom_count + 1;
        end
    end
    num.setAttribute('count', sprintf('%d', custom_count));
    for kind = {'fonts', 'fills', 'borders'}
        name = kind{1};
        n = d.createElementNS(spreadsheet_ns(), name);
        values = definition.(name);
        n.setAttribute('count', sprintf('%d', numel(values)));
        for k = 1:numel(values)
            n.appendChild(literal_node(d, values{k}));
        end
        root.appendChild(n);
    end
    base = d.createElementNS(spreadsheet_ns(), 'cellStyleXfs');
    base.setAttribute('count', '1');
    base.appendChild(make_style(d, definition, format_ids, definition.normal_style + 1, false));
    root.appendChild(base);
    xfs = d.createElementNS(spreadsheet_ns(), 'cellXfs');
    xfs.setAttribute('count', sprintf('%d', size(definition.styles, 1)));
    for k = 1:size(definition.styles, 1)
        xfs.appendChild(make_style(d, definition, format_ids, k, true));
    end
    root.appendChild(xfs);
    named = literal_node(d, ['<cellStyles count="1">' ...
        '<cellStyle name="Normal" xfId="0" builtinId="0" hidden="0"/></cellStyles>']);
    root.appendChild(named);
    if ~isempty(definition.table_styles)
        root.appendChild(literal_node(d, definition.table_styles));
    end
    if ~isempty(definition.colors)
        root.appendChild(literal_node(d, definition.colors));
    end
    save_xml(d, fullfile(folder, 'xl', 'styles.xml'));
end

function n = make_style(d, definition, format_ids, index, cell_style)
    row = definition.styles(index, :);
    n = d.createElementNS(spreadsheet_ns(), 'xf');
    n.setAttribute('fontId', sprintf('%d', row(1)));
    n.setAttribute('fillId', sprintf('%d', row(2)));
    n.setAttribute('borderId', sprintf('%d', row(3)));
    n.setAttribute('numFmtId', sprintf('%d', format_ids(row(6) + 1)));
    if cell_style
        n.setAttribute('xfId', sprintf('%d', row(9)));
        n.setAttribute('quotePrefix', sprintf('%d', row(7)));
        n.setAttribute('pivotButton', sprintf('%d', row(8)));
    end
    for key = {'applyFont','applyFill','applyBorder','applyNumberFormat','applyAlignment','applyProtection'}
        n.setAttribute(key{1}, '1');
    end
    n.appendChild(literal_node(d, definition.alignments{row(4) + 1}));
    n.appendChild(literal_node(d, definition.protections{row(5) + 1}));
end

function n = literal_node(doc, text)
    parser = matlab.io.xml.dom.Parser;
    source = parser.parseString(['<root xmlns="' spreadsheet_ns() '">' text '</root>']);
    children = child_elements(source.getDocumentElement());
    assert(numel(children) == 1);
    n = doc.importNode(children{1}, true);
end

function copy_literal_attributes(target, text)
    parser = matlab.io.xml.dom.Parser;
    d = parser.parseString(['<n ' text '/>']);
    attributes = d.getDocumentElement().getAttributes();
    for k = 0:attributes.Length - 1
        item = attributes.item(k);
        target.setAttribute(char(item.getNodeName()), char(item.getNodeValue()));
    end
end

function clear_attributes_except(n, keep)
    attributes = n.getAttributes();
    for k = attributes.Length - 1:-1:0
        name = char(attributes.item(k).getNodeName());
        if ~ismember(name, keep)
            n.removeAttribute(name);
        end
    end
end

function replace_sheet_fragment(doc, parent, name, text)
    old = ensure_section(doc, parent, name);
    parent.replaceChild(literal_node(doc, text), old);
end

function install_theme(folder, text)
    directory = fullfile(folder, 'xl', 'theme');
    mkdir(directory);
    file = fopen(fullfile(directory, 'theme1.xml'), 'w', 'n', 'UTF-8');
    assert(file >= 0);
    fprintf(file, '%s', text);
    fclose(file);
    relfile = fullfile(folder, 'xl', '_rels', 'workbook.xml.rels');
    d = xml_document(relfile);
    ns = 'http://schemas.openxmlformats.org/package/2006/relationships';
    old = child_elements(d.getDocumentElement());
    maximum_id = 0;
    for k = 1:numel(old)
        id = char(old{k}.getAttribute('Id'));
        number = str2double(regexprep(id, '^rId', ''));
        if isfinite(number)
            maximum_id = max(maximum_id, number);
        end
        if endsWith(char(old{k}.getAttribute('Type')), '/theme')
            d.getDocumentElement().removeChild(old{k});
        end
    end
    n = d.createElementNS(ns, 'Relationship');
    n.setAttribute('Id', sprintf('rId%d', maximum_id + 1));
    n.setAttribute('Type', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme');
    n.setAttribute('Target', 'theme/theme1.xml');
    d.getDocumentElement().appendChild(n);
    save_xml(d, relfile);
    file = fullfile(folder, '[Content_Types].xml');
    d = xml_document(file);
    remove_content_type(d, '/xl/theme/theme1.xml');
    n = d.createElementNS('http://schemas.openxmlformats.org/package/2006/content-types', 'Override');
    n.setAttribute('PartName', '/xl/theme/theme1.xml');
    n.setAttribute('ContentType', 'application/vnd.openxmlformats-officedocument.theme+xml');
    d.getDocumentElement().appendChild(n);
    save_xml(d, file);
end


%% S3. Native XML/ZIP primitives and unchanged display rules
function d = xml_document(file)
    parser = matlab.io.xml.dom.Parser;
    d = parseFile(parser, file);
end

function save_xml(d, file)
    writer = matlab.io.xml.dom.DOMWriter;
    writeToFile(writer, d, file);
end

function zip_workbook_package(folder, destination)
    assert(~isfile(destination));
    files = dir(fullfile(folder, '**', '*'));
    files = files(~[files.isdir]);
    relative = cell(numel(files), 1);
    for k = 1:numel(files)
        p = fullfile(files(k).folder, files(k).name);
        relative{k} = p(numel(folder) + 2:end);
    end
    archive = [destination '.zip'];
    assert(~isfile(archive));
    zip(archive, relative, folder);
    movefile(archive, destination);
end

function cleanup_folders(folders)
    for k = 1:numel(folders)
        if isfolder(folders{k})
            rmdir(folders{k}, 's');
        end
    end
end

function ns = spreadsheet_ns()
    ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
end

function ns = relationship_ns()
    ns = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
end

function values = xml_nodes(parent, name)
    list = parent.getElementsByTagNameNS('*', name);
    values = cell(1, list.Length);
    for k = 1:list.Length
        values{k} = list.item(k - 1);
    end
end

function values = child_elements(parent)
    list = parent.getChildNodes(); values = {};
    for k = 0:list.Length - 1
        n = list.item(k);
        if isa(n, 'matlab.io.xml.dom.Element')
            values{end + 1} = n; %#ok<AGROW>
        end
    end
end

function node = first_child(parent, name)
    values = child_elements(parent); node = [];
    for k = 1:numel(values)
        if strcmp(char(values{k}.getLocalName()), name)
            node = values{k}; return
        end
    end
end

function xml_remove(parent, names)
    children = child_elements(parent);
    for k = 1:numel(children)
        if ismember(char(children{k}.getLocalName()), names)
            parent.removeChild(children{k});
        end
    end
end

function relative = package_target(owner, target)
    target = strrep(target, '\', '/');
    if startsWith(target, '/')
        relative = target(2:end);
    else
        relative = strrep(fullfile(fileparts(owner), target), '\', '/');
    end
    parts = split(relative, '/'); result = {};
    for k = 1:numel(parts)
        p = char(parts{k});
        if strcmp(p, '..')
            assert(~isempty(result)); result(end) = [];
        elseif ~strcmp(p, '.') && ~isempty(p)
            result{end + 1} = p; %#ok<AGROW>
        end
    end
    relative = strjoin(result, '/');
end

function sheets = sheet_map(folder)
    wb = xml_document(fullfile(folder, 'xl', 'workbook.xml'));
    rel = xml_document(fullfile(folder, 'xl', '_rels', 'workbook.xml.rels'));
    relationships = child_elements(rel.getDocumentElement());
    nodes = xml_nodes(wb, 'sheet');
    sheets = repmat(struct('name', '', 'file', ''), numel(nodes), 1);
    for k = 1:numel(nodes)
        rid = char(nodes{k}.getAttributeNS(relationship_ns(), 'id'));
        j = find(cellfun(@(r)strcmp(char(r.getAttribute('Id')), rid), relationships));
        assert(isscalar(j));
        part = package_target('xl/workbook.xml', char(relationships{j}.getAttribute('Target')));
        sheets(k).name = char(nodes{k}.getAttribute('name'));
        sheets(k).file = fullfile(folder, strrep(part, '/', filesep));
    end
end

function remove_content_type(types, name)
    entries = child_elements(types.getDocumentElement());
    for k = 1:numel(entries)
        if strcmp(char(entries{k}.getAttribute('PartName')), name)
            entries{k}.getParentNode().removeChild(entries{k});
        end
    end
end

function remove_tables(folder, file, sheet)
    xml_remove(sheet, {'tableParts'});
    [parent, name, ext] = fileparts(file);
    relfile = fullfile(parent, '_rels', [name ext '.rels']);
    if ~isfile(relfile)
        return
    end
    rels = xml_document(relfile); entries = child_elements(rels.getDocumentElement());
    types = xml_document(fullfile(folder, '[Content_Types].xml'));
    owner = strrep(file(numel(folder) + 2:end), '\', '/');
    for k = 1:numel(entries)
        if endsWith(char(entries{k}.getAttribute('Type')), '/table')
            part = package_target(owner, char(entries{k}.getAttribute('Target')));
            p = fullfile(folder, strrep(part, '/', filesep));
            if isfile(p)
                delete(p);
            end
            remove_content_type(types, ['/' part]);
            entries{k}.getParentNode().removeChild(entries{k});
        end
    end
    save_xml(rels, relfile); save_xml(types, fullfile(folder, '[Content_Types].xml'));
end

function remove_unused_table_parts(folder)
    % All worksheet Table objects were removed above. Drop orphan definitions
    % retained from historical sheets, exactly as the reference writer does.
    types_file = fullfile(folder, '[Content_Types].xml');
    types = xml_document(types_file);
    files = dir(fullfile(folder, 'xl', 'tables', '*.xml'));
    for k = 1:numel(files)
        delete(fullfile(files(k).folder, files(k).name));
        remove_content_type(types, ['/xl/tables/' files(k).name]);
    end
    save_xml(types, types_file);
    files = dir(fullfile(folder, 'xl', 'worksheets', '_rels', '*.rels'));
    for k = 1:numel(files)
        owner = erase(files(k).name, '.rels');
        if ~isfile(fullfile(folder, 'xl', 'worksheets', owner))
            delete(fullfile(files(k).folder, files(k).name));
        end
    end
end

%% S3a. Preserve values while applying explicit style definitions

function [row, col] = cell_position(address)
    name = regexp(address, '^[A-Z]+', 'match', 'once');
    col = 0;
    for c = double(name)
        col = 26 * col + c - double('A') + 1;
    end
    row = str2double(address(numel(name) + 1:end));
end

function name = column_name(col)
    name = '';
    while col > 0
        n = mod(col - 1, 26);
        name = [char(double('A') + n) name]; %#ok<AGROW>
        col = floor((col - 1) / 26);
    end
end

function [index, rows] = cell_index(doc)
    index = containers.Map('KeyType', 'char', 'ValueType', 'any');
    nodes = xml_nodes(doc, 'c');
    for k = 1:numel(nodes)
        index(char(nodes{k}.getAttribute('r'))) = nodes{k};
    end
    rows = xml_nodes(doc, 'row');
end

function [cells, rows] = ensure_grid(doc, first, last, width)
    cells = cell((last - first + 1) * width, 1); n = 0;
    existing = xml_nodes(doc, 'row');
    index = containers.Map('KeyType', 'double', 'ValueType', 'any');
    for k = 1:numel(existing)
        index(str2double(existing{k}.getAttribute('r'))) = existing{k};
    end
    for row = first:last
        if isKey(index, row)
            r = index(row);
        else
            r = ensure_row(doc, row);
            index(row) = r;
        end
        old = child_elements(r);
        slots = cell(1, width);
        for k = 1:numel(old)
            [~, c] = cell_position(char(old{k}.getAttribute('r')));
            if c <= width
                slots{c} = old{k};
            end
        end
        for col = 1:width
            if isempty(slots{col})
                c = doc.createElementNS(spreadsheet_ns(), 'c');
                c.setAttribute('r', sprintf('%s%d', column_name(col), row));
                r.appendChild(c); slots{col} = c;
            end
            n = n + 1; cells{n} = slots{col};
        end
        old = child_elements(r); columns = zeros(1, numel(old));
        for k = 1:numel(old)
            [~, columns(k)] = cell_position(char(old{k}.getAttribute('r')));
        end
        [~, order] = sort(columns);
        for k = order
            r.appendChild(old{k});
        end
    end
    rows = xml_nodes(doc, 'row');
end

function r = ensure_row(doc, number)
    data = first_child(doc.getDocumentElement(), 'sheetData');
    rows = child_elements(data);
    for k = 1:numel(rows)
        value = str2double(rows{k}.getAttribute('r'));
        if value == number
            r = rows{k}; return
        elseif value > number
            r = doc.createElementNS(spreadsheet_ns(), 'row');
            r.setAttribute('r', sprintf('%d', number)); data.insertBefore(r, rows{k}); return
        end
    end
    r = doc.createElementNS(spreadsheet_ns(), 'row');
    r.setAttribute('r', sprintf('%d', number)); data.appendChild(r);
end

function n = ensure_section(doc, parent, name)
    n = first_child(parent, name);
    if ~isempty(n)
        return
    end
    n = doc.createElementNS(spreadsheet_ns(), name);
    order = {'sheetPr', 'dimension', 'sheetViews', 'sheetFormatPr', 'cols', 'sheetData', ...
        'sheetCalcPr', 'sheetProtection', 'protectedRanges', 'scenarios', 'autoFilter', ...
        'sortState', 'dataConsolidate', 'customSheetViews', 'mergeCells', 'phoneticPr', ...
        'conditionalFormatting', 'dataValidations', 'hyperlinks', 'printOptions', ...
        'pageMargins', 'pageSetup', 'headerFooter', 'rowBreaks', 'colBreaks', ...
        'customProperties', 'cellWatches', 'ignoredErrors', 'smartTags', 'drawing', ...
        'legacyDrawing', 'legacyDrawingHF', 'picture', 'oleObjects', 'controls', ...
        'webPublishItems', 'tableParts', 'extLst'};
    position = find(strcmp(order, name));
    children = child_elements(parent);
    for k = 1:numel(children)
        i = find(strcmp(order, char(children{k}.getLocalName())));
        if ~isempty(i) && ~isempty(position) && i > position
            parent.insertBefore(n, children{k}); return
        end
    end
    parent.appendChild(n);
end

function set_print_names(doc, index, name, area, rows)
    root = doc.getDocumentElement(); collection = first_child(root, 'definedNames');
    if isempty(collection)
        collection = doc.createElementNS(spreadsheet_ns(), 'definedNames');
        calc = first_child(root, 'calcPr');
        if isempty(calc)
            root.appendChild(collection);
        else
            root.insertBefore(collection, calc);
        end
    end
    existing = child_elements(collection);
    for k = numel(existing):-1:1
        if strcmp(char(existing{k}.getAttribute('localSheetId')), sprintf('%d', index)) && ...
                ismember(char(existing{k}.getAttribute('name')), {'_xlnm.Print_Area', '_xlnm.Print_Titles'})
            collection.removeChild(existing{k});
        end
    end
    values = {'_xlnm.Print_Area', area; '_xlnm.Print_Titles', rows};
    for k = 1:2
        if isempty(values{k, 2})
            continue
        end
        n = doc.createElementNS(spreadsheet_ns(), 'definedName');
        n.setAttribute('name', values{k, 1}); n.setAttribute('localSheetId', sprintf('%d', index));
        n.setTextContent(['''' strrep(name, '''', '''''') '''!' values{k, 2}]);
        collection.appendChild(n);
    end
end

function values = workbook_values(folder, sheets)
    values = containers.Map('KeyType', 'char', 'ValueType', 'char');
    shared = {};
    p = fullfile(folder, 'xl', 'sharedStrings.xml');
    if isfile(p)
        d = xml_document(p); items = xml_nodes(d, 'si');
        shared = cellfun(@(n)char(n.getTextContent()), items, 'UniformOutput', false);
    end
    for k = 1:numel(sheets)
        d = xml_document(sheets(k).file); cells = xml_nodes(d, 'c');
        for j = 1:numel(cells)
            c = cells{j}; type = char(c.getAttribute('t'));
            v = first_child(c, 'v'); is = first_child(c, 'is'); f = first_child(c, 'f');
            if isempty(v) && isempty(is) && isempty(f)
                continue
            end
            if strcmp(type, 's')
                text = shared{str2double(v.getTextContent()) + 1}; type = 'string';
            elseif strcmp(type, 'inlineStr')
                text = char(is.getTextContent()); type = 'string';
            elseif ~isempty(v)
                text = char(v.getTextContent());
                if isempty(type)
                    type = 'n';
                end
            else
                text = '';
            end
            if ~isempty(f)
                text = [text '|FORMULA:' char(f.getTextContent())];
            end
            key = [sheets(k).name '!' char(c.getAttribute('r'))];
            values(key) = [type ':' text];
        end
    end
end


%% S4. Format estimates without changing their stored precision

function t = table_days_text(p, l, u)
    % Reuse the approved previous S5 display rule, without changing precision.
    if p == 0 && l == 0 && u == 0
        t = '0';
        return
    end

    if max(abs([p l u])) < .1
        t = ['<0.1' char(8224)];
        return
    end
    t = sprintf('%s (%s, %s)', one_decimal_text(p), one_decimal_text(l), one_decimal_text(u));
end

function t = table_infections_text(p, l, u, baseline)
    if baseline
        t = sprintf('%s (%s%s%s)', comma_integer(p), comma_integer(l), char(8211), comma_integer(u));
    elseif p == 0 && l == 0 && u == 0
        t = '0';
    else
        t = sprintf('%s%% (%s, %s)', one_decimal_text(p), one_decimal_text(l), one_decimal_text(u));
    end
end

function t = one_decimal_text(v)
    v = round(v, 1);

    if v == 0
        v = 0;
    end
    t = strrep(sprintf('%.1f', v), '-', char(8722));
end

function t = comma_integer(v)
    t = regexprep(sprintf('%.0f', round(v)), '(?<=\d)(?=(\d{3})+$)', ',');
end

function compare_workbook_cells(actual, expected)
    assert(isequal(size(actual), size(expected)));

    for k = 1:numel(expected)
        if isnumeric(expected{k})
            assert(isnumeric(actual{k}) && abs(actual{k} - expected{k}) <= 16 * eps(max(1, ...
                abs(expected{k}))));
        else
            assert(strcmp(string(actual{k}), string(expected{k})));
        end
    end
end

%% S4. Explicit publication formatting, independent of workbook files
function d = publication_definition()
    % Presentation-only declarations: no estimates, CIs, samples or workbook payloads.
    % Resource IDs are zero-based. Style columns:
    % font, fill, border, alignment, protection, number format, quote, pivot, base style.
    d.fonts = {
        '<font><name val="Arial" /><sz val="10" /></font>';
        '<font><name val="Arial" /><sz val="11" /></font>';
        '<font><name val="Arial" /><b val="1" /><sz val="14" /></font>';
        ['<font><name val="Arial" /><b val="1" /><color rgb="00233B50" /><sz val="11" /></font>'];
        '<font><name val="Arial" /><color rgb="00000000" /><sz val="10" /></font>';
        ['<font><name val="Arial" /><b val="1" /><color rgb="00000000" /><sz val="10" /></font>'];
        ['<font><name val="Arial" /><b val="1" /><color rgb="FF233B50" /><sz val="10" /></font>'];
        '<font><name val="Arial" /><color rgb="FF202C35" /><sz val="10" /></font>';
        ['<font><name val="Arial" /><b val="1" /><color rgb="FF202020" /><sz val="11" /></font>'];
        '<font><name val="Arial" /><color rgb="FF202020" /><sz val="10" /></font>';
        ['<font><name val="Arial" /><b val="1" /><color rgb="FF202020" /><sz val="10" /></font>'];
        '<font><name val="Arial" /><b val="1" /><sz val="10" /></font>';
    };
    d.fills = {
        '<fill><patternFill /></fill>';
        ['<fill><patternFill patternType="solid"><fgColor rgb="FFE8EEF2" /></patternFill>' ...
            '</fill>'];
        ['<fill><patternFill patternType="solid"><fgColor rgb="00F2F2F2" /></patternFill>' ...
            '</fill>'];
        ['<fill><patternFill patternType="solid"><fgColor rgb="FFF2F2F2" /></patternFill>' ...
            '</fill>'];
        ['<fill><patternFill patternType="solid"><fgColor rgb="FFF7F7F7" /></patternFill>' ...
            '</fill>'];
    };
    d.borders = {
        '<border><left /><right /><top /><bottom /><diagonal /></border>';
        ['<border><left /><right /><top /><bottom style="thin"><color rgb="FFA8BAC8" />' ...
            '</bottom><diagonal /></border>'];
        '<border><bottom style="thin"><color rgb="00B8C4CE" /></bottom></border>';
        '<border />';
        ['<border><left /><right /><top /><bottom style="thin"><color rgb="FF9A9A9A" />' ...
            '</bottom><diagonal /></border>'];
        ['<border><left /><right /><top /><bottom style="thin"><color rgb="FFD0D0D0" />' ...
            '</bottom><diagonal /></border>'];
    };
    d.alignments = {
        '<alignment />';
        '<alignment vertical="center" />';
        '<alignment vertical="center" wrapText="1" />';
        '<alignment horizontal="center" vertical="center" wrapText="1" />';
        '<alignment horizontal="left" vertical="center" />';
        '<alignment horizontal="right" vertical="center" />';
        '<alignment horizontal="left" vertical="center" wrapText="1" />';
        '<alignment vertical="top" wrapText="1" />';
    };
    d.protections = {
        '<protection locked="1" hidden="0" />';
    };
    d.formats = {
        'General';
        '#,##0';
        '0.00##%';
        '#,##0.0#####';
        '#,##0.00####';
        '0.00####"%"';
        '0.00####" pp"';
        '0.0###"%"';
        'm/d/yy h:mm';
        '0.0;−0.0;0';
        '0';
    };
    d.format_builtin_ids = [0 3 -1 -1 -1 -1 -1 -1 22 -1 1];
    d.styles = [
        1 0 0 1 0 0 0 0 0;
        2 1 1 2 0 0 0 0 0;
        3 1 1 2 0 0 0 0 0;
        4 1 1 2 0 0 0 0 0;
        4 0 0 2 0 0 0 0 0;
        0 0 0 0 0 0 0 0 0;
        5 2 2 3 0 0 0 0 0;
        6 1 1 3 0 0 0 0 0;
        4 0 3 4 0 0 0 0 0;
        4 0 3 5 0 1 0 0 0;
        4 0 3 5 0 2 0 0 0;
        4 0 3 5 0 3 0 0 0;
        7 0 0 5 0 4 0 0 0;
        7 0 0 5 0 2 0 0 0;
        7 0 0 6 0 0 0 0 0;
        7 0 0 5 0 1 0 0 0;
        7 0 0 5 0 5 0 0 0;
        7 0 0 5 0 6 0 0 0;
        7 0 0 4 0 0 0 0 0;
        4 0 3 5 0 7 0 0 0;
        8 0 0 2 0 0 0 0 0;
        9 0 0 1 0 0 0 0 0;
        10 3 4 3 0 0 0 0 0;
        10 3 0 3 0 0 0 0 0;
        0 0 4 0 0 0 0 0 0;
        10 4 5 1 0 0 0 0 0;
        0 0 5 0 0 0 0 0 0;
        9 0 0 5 0 0 0 0 0;
        9 0 0 7 0 0 0 0 0;
        0 0 3 0 0 8 0 0 0;
        10 0 0 2 0 0 0 0 0;
        11 3 0 3 0 0 0 0 0;
        9 0 0 5 0 1 0 0 0;
        9 0 0 5 0 9 0 0 0;
        9 0 0 5 0 10 0 0 0;
    ];
    d.normal_style = 0;
    d.theme = ['<?xml version="1.0" encoding="UTF-8"?>' ...
        '<a:theme xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships' ...
        '" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="ChatGPT">' ...
        '<a:themeElements><a:clrScheme name="ChatGPT"><a:dk1>' ...
        '<a:sysClr val="windowText" lastClr="000000"/></a:dk1><a:lt1>' ...
        '<a:sysClr val="window" lastClr="FFFFFF"/></a:lt1><a:dk2><a:srgbClr val="0E2841"/>' ...
        '</a:dk2><a:lt2><a:srgbClr val="E8E8E8"/></a:lt2><a:accent1><a:srgbClr val="156082"/>' ...
        '</a:accent1><a:accent2><a:srgbClr val="E97132"/></a:accent2><a:accent3>' ...
        '<a:srgbClr val="196B24"/></a:accent3><a:accent4><a:srgbClr val="0F9ED5"/></a:accent4>' ...
        '<a:accent5><a:srgbClr val="A02B93"/></a:accent5><a:accent6><a:srgbClr val="4EA72E"/>' ...
        '</a:accent6><a:hlink><a:srgbClr val="467886"/></a:hlink><a:folHlink>' ...
        '<a:srgbClr val="96607D"/></a:folHlink></a:clrScheme><a:fontScheme name="Office">' ...
        '<a:majorFont><a:latin typeface="Arial"/><a:ea typeface="Calibri Light"/>' ...
        '<a:cs typeface="Calibri Light"/></a:majorFont><a:minorFont>' ...
        '<a:latin typeface="Arial"/><a:ea typeface="Calibri"/><a:cs typeface="Calibri"/>' ...
        '</a:minorFont></a:fontScheme><a:fmtScheme name="ChatGPT"><a:fillStyleLst>' ...
        '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:gradFill><a:gsLst>' ...
        '<a:gs pos="0"><a:schemeClr val="phClr"><a:tint val="67000"/><a:lumMod val="110000"/>' ...
        '<a:satMod val="105000"/></a:schemeClr></a:gs><a:gs pos="50000">' ...
        '<a:schemeClr val="phClr"><a:tint val="73000"/><a:lumMod val="105000"/>' ...
        '<a:satMod val="103000"/></a:schemeClr></a:gs><a:gs pos="100000">' ...
        '<a:schemeClr val="phClr"><a:tint val="81000"/><a:lumMod val="105000"/>' ...
        '<a:satMod val="109000"/></a:schemeClr></a:gs></a:gsLst>' ...
        '<a:lin ang="5400000" scaled="false"/></a:gradFill><a:gradFill><a:gsLst><a:gs pos="0">' ...
        '<a:schemeClr val="phClr"><a:tint val="94000"/><a:lumMod val="102000"/>' ...
        '<a:satMod val="103000"/></a:schemeClr></a:gs><a:gs pos="50000">' ...
        '<a:schemeClr val="phClr"><a:shade val="100000"/><a:lumMod val="100000"/>' ...
        '<a:satMod val="110000"/></a:schemeClr></a:gs><a:gs pos="100000">' ...
        '<a:schemeClr val="phClr"><a:shade val="78000"/><a:lumMod val="99000"/>' ...
        '<a:satMod val="120000"/></a:schemeClr></a:gs></a:gsLst>' ...
        '<a:lin ang="5400000" scaled="false"/></a:gradFill></a:fillStyleLst><a:lnStyleLst>' ...
        '<a:ln w="12700"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill>' ...
        '<a:prstDash val="solid"/></a:ln><a:ln w="19050"><a:solidFill>' ...
        '<a:schemeClr val="phClr"/></a:solidFill><a:prstDash val="solid"/></a:ln>' ...
        '<a:ln w="25400"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill>' ...
        '<a:prstDash val="solid"/></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle>' ...
        '<a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle>' ...
        '<a:effectStyle><a:effectLst><a:outerShdw blurRad="57150" dist="19050" dir="5400000">' ...
        '<a:srgbClr val="000000"><a:alpha val="63000"/></a:srgbClr></a:outerShdw>' ...
        '</a:effectLst></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill>' ...
        '<a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr">' ...
        '<a:tint val="95000"/><a:satMod val="170000"/></a:schemeClr></a:solidFill><a:gradFill>' ...
        '<a:gsLst><a:gs pos="0"><a:schemeClr val="phClr"><a:tint val="93000"/>' ...
        '<a:shade val="98000"/><a:lumMod val="102000"/><a:satMod val="150000"/></a:schemeClr>' ...
        '</a:gs><a:gs pos="50000"><a:schemeClr val="phClr"><a:tint val="98000"/>' ...
        '<a:shade val="90000"/><a:lumMod val="103000"/><a:satMod val="130000"/></a:schemeClr>' ...
        '</a:gs><a:gs pos="100000"><a:schemeClr val="phClr"><a:shade val="63000"/>' ...
        '<a:satMod val="120000"/></a:schemeClr></a:gs></a:gsLst>' ...
        '<a:lin ang="5400000" scaled="false"/></a:gradFill></a:bgFillStyleLst></a:fmtScheme>' ...
        '</a:themeElements></a:theme>'];
    d.colors = '';
    d.table_styles = '';
    d.workbook_parts = {
        'calcPr', ['<calcPr calcMode="autoNoTable" fullCalcOnLoad="true" iterate="1" iterateCount="100" i' ...
            'terateDelta="0.001" />'];
    };
    % README: approved dimensions, data-format regions and print layout.
    s.name = 'README';
    s.rows = 87;
    s.columns = 6;
    s.regions = {
        'A1:A1', 1;
        'B1:B1', 2;
        'C1:F1', 3;
        'A2:F87', 4;
    };
    s.row_formats = {
        [1 1], 'ht="38" customHeight="1"', 5;
        [2 15], 'ht="30" customHeight="1"', 5;
        [16 16], 'ht="15" customHeight="1"', 5;
        [17 17], 'ht="24" customHeight="1"', 5;
        [18 18], 'ht="15" customHeight="1"', 5;
        [19 20], 'ht="24" customHeight="1"', 5;
        [21 23], 'ht="15" customHeight="1"', 5;
        [24 24], 'ht="24" customHeight="1"', 5;
        [25 25], 'ht="36" customHeight="1"', 5;
        [26 27], 'ht="24" customHeight="1"', 5;
        [28 28], 'ht="36" customHeight="1"', 5;
        [29 29], 'ht="24" customHeight="1"', 5;
        [30 31], 'ht="36" customHeight="1"', 5;
        [32 38], 'ht="24" customHeight="1"', 5;
        [39 39], 'ht="36" customHeight="1"', 5;
        [40 40], 'ht="24" customHeight="1"', 5;
        [41 41], 'ht="36" customHeight="1"', 5;
        [42 43], 'ht="24" customHeight="1"', 5;
        [44 85], 'ht="15" customHeight="1"', 5;
        [86 87], 'ht="24" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="38" customWidth="1" min="1" max="1"', 5;
        'B', 'width="105" customWidth="1" min="2" max="2"', 5;
        'C', 'width="62" customWidth="1" min="3" max="3"', 5;
        'D', 'width="30" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="50" customWidth="1" min="6" max="6"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF526B7D" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" tabSelected="0" topLeftCell="A1" zoomScale="90" workbook' ...
            'ViewId="0">' ...
            '<selection activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" />';
        'pageMargins', ['<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.3" footer="0' ...
            '.3" />'];
    };
    s.merges = {};
    s.print_area = '$A$1:$B$15';
    s.print_title_rows = '';
    d.sheets(1) = s;
    % Fig3A: approved dimensions, data-format regions and print layout.
    s.name = 'Fig3A';
    s.rows = 21;
    s.columns = 40;
    s.regions = {
        'A1:N1', 6;
        'O1:AN1', 7;
        'A2:B21', 8;
        'C2:C21', 9;
        'D2:D21', 10;
        'E2:E21', 9;
        'F2:H21', 10;
        'I2:N21', 11;
        'O2:AI21', 12;
        'AJ2:AL21', 13;
        'AM2:AM21', 14;
        'AN2:AN21', 12;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 21], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="20" customWidth="1" min="1" max="1"', 5;
        'B', 'width="18" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF326C9C" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" tabSelected="0" topLeftCell="A1" zoomScale="90" workbook' ...
            'ViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.3" footer="0' ...
            '.3" />'];
        'autoFilter', '<autoFilter ref="A1:N21" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$N$21';
    s.print_title_rows = '$1:$1';
    d.sheets(2) = s;
    % Fig3B: approved dimensions, data-format regions and print layout.
    s.name = 'Fig3B';
    s.rows = 121;
    s.columns = 13;
    s.regions = {
        'A1:M1', 6;
        'A2:B121', 9;
        'C2:E121', 8;
        'F2:G121', 9;
        'H2:I121', 8;
        'J2:J121', 9;
        'K2:M121', 11;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 121], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="25" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="18" customWidth="1" min="3" max="3"', 5;
        'D', 'width="18" customWidth="1" min="4" max="4"', 5;
        'E', 'width="45" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="20" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF326C9C" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" tabSelected="0" topLeftCell="A1" zoomScale="90" workbook' ...
            'ViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.3" footer="0' ...
            '.3" />'];
        'autoFilter', '<autoFilter ref="A1:M121" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$M$121';
    s.print_title_rows = '$1:$1';
    d.sheets(3) = s;
    % Fig3_Contributions: approved dimensions, data-format regions and print layout.
    s.name = 'Fig3_Contributions';
    s.rows = 91;
    s.columns = 31;
    s.regions = {
        'A1:Q1', 6;
        'R1:AE1', 7;
        'A2:B91', 9;
        'C2:F91', 8;
        'G2:J91', 9;
        'K2:L91', 8;
        'M2:M91', 9;
        'N2:P91', 11;
        'Q2:Q91', 8;
        'R2:U91', 15;
        'V2:V91', 12;
        'W2:X91', 16;
        'Y2:Y91', 17;
        'Z2:Z91', 16;
        'AA2:AA91', 12;
        'AB2:AC91', 16;
        'AD2:AE91', 17;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 91], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="25" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="18" customWidth="1" min="3" max="3"', 5;
        'D', 'width="18" customWidth="1" min="4" max="4"', 5;
        'E', 'width="45" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="20" customWidth="1" min="11" max="11"', 5;
        'L', 'width="20" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
        'O', 'width="25" customWidth="1" min="15" max="15"', 5;
        'P', 'width="25" customWidth="1" min="16" max="16"', 5;
        'Q', 'width="45" customWidth="1" min="17" max="17"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF326C9C" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" tabSelected="0" topLeftCell="A1" zoomScale="90" workbook' ...
            'ViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.3" footer="0' ...
            '.3" />'];
        'autoFilter', '<autoFilter ref="A1:Q91" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$Q$91';
    s.print_title_rows = '$1:$1';
    d.sheets(4) = s;
    % Fig4_Overload: approved dimensions, data-format regions and print layout.
    s.name = 'Fig4_Overload';
    s.rows = 281;
    s.columns = 47;
    s.regions = {
        'A1:N1', 6;
        'O1:AU1', 7;
        'A2:B281', 8;
        'C2:C281', 9;
        'D2:D281', 10;
        'E2:E281', 9;
        'F2:H281', 10;
        'I2:N281', 11;
        'O2:AI281', 12;
        'AJ2:AL281', 13;
        'AM2:AM281', 14;
        'AN2:AN281', 12;
        'AO2:AO281', 18;
        'AP2:AP281', 13;
        'AQ2:AT281', 17;
        'AU2:AU281', 14;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 281], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="20" customWidth="1" min="1" max="1"', 5;
        'B', 'width="18" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF398F80" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" tabSelected="0" topLeftCell="A1" zoomScale="90" workbook' ...
            'ViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.3" footer="0' ...
            '.3" />'];
        'autoFilter', '<autoFilter ref="A1:N281" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$N$281';
    s.print_title_rows = '$1:$1';
    d.sheets(5) = s;
    % Fig4_Infections: approved dimensions, data-format regions and print layout.
    s.name = 'Fig4_Infections';
    s.rows = 281;
    s.columns = 17;
    s.regions = {
        'A1:O1', 6;
        'P1:Q1', 7;
        'A2:C261', 8;
        'D2:D261', 9;
        'E2:E261', 10;
        'F2:F261', 9;
        'G2:L261', 11;
        'M2:M261', 19;
        'N2:O261', 11;
        'P2:P261', 12;
        'Q2:Q281', 16;
        'A262:A281', 18;
        'B262:B281', 15;
        'C262:C281', 13;
        'D262:E281', 15;
        'F262:F281', 14;
        'G262:G281', 15;
        'H262:J281', 12;
        'K262:K281', 14;
        'L262:L281', 18;
        'M262:P281', 12;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 261], 'ht="15" customHeight="1"', 5;
        [262 281], 'ht="16" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="20" customWidth="1" min="1" max="1"', 5;
        'B', 'width="20" customWidth="1" min="2" max="2"', 5;
        'C', 'width="18" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
        'O', 'width="25" customWidth="1" min="15" max="15"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF398F80" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" tabSelected="0" topLeftCell="A1" zoomScale="90" workbook' ...
            'ViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.25" right="0.25" top="0.25" bottom="0.25" header="0.3" footer="0' ...
            '.3" />'];
        'autoFilter', '<autoFilter ref="A1:O261" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$O$261';
    s.print_title_rows = '$1:$1';
    d.sheets(6) = s;
    % Table S5: approved dimensions, data-format regions and print layout.
    s.name = 'Table S5';
    s.rows = 124;
    s.columns = 16;
    s.regions = {
        'A1:A1', 20;
        'B1:F1', 5;
        'G1:N39', 0;
        'O1:P39', 5;
        'A2:F2', 5;
        'A3:F3', 21;
        'A4:B4', 22;
        'C4:C4', 23;
        'D4:F4', 5;
        'A5:B5', 24;
        'C5:F5', 22;
        'A6:A6', 25;
        'B6:F6', 26;
        'A7:A10', 21;
        'B7:F10', 27;
        'A11:F11', 21;
        'A12:A12', 25;
        'B12:F12', 26;
        'A13:A16', 21;
        'B13:F16', 27;
        'A17:F17', 21;
        'A18:A18', 25;
        'B18:F18', 26;
        'A19:A22', 21;
        'B19:F22', 27;
        'A23:F23', 21;
        'A24:A24', 25;
        'B24:F24', 26;
        'A25:A28', 21;
        'B25:F28', 27;
        'A29:F29', 21;
        'A30:A30', 25;
        'B30:F30', 26;
        'A31:A34', 21;
        'B31:F34', 27;
        'A35:F35', 21;
        'A36:A36', 28;
        'B36:F36', 5;
        'A37:F39', 5;
        'A40:P43', 5;
        'A44:P44', 6;
        'A45:A124', 9;
        'B45:B124', 8;
        'C45:C124', 10;
        'D45:E124', 8;
        'F45:J124', 11;
        'K45:K124', 9;
        'L45:N124', 8;
        'O45:P124', 11;
    };
    s.row_formats = {
        [1 2], 'ht="24" customFormat="1" customHeight="1"', 29;
        [3 3], 'ht="7" customFormat="1" customHeight="1"', 29;
        [4 5], 'ht="23" customFormat="1" customHeight="1"', 29;
        [6 10], 'ht="25" customFormat="1" customHeight="1"', 29;
        [11 11], 'ht="7" customFormat="1" customHeight="1"', 29;
        [12 16], 'ht="25" customFormat="1" customHeight="1"', 29;
        [17 17], 'ht="7" customFormat="1" customHeight="1"', 29;
        [18 22], 'ht="25" customFormat="1" customHeight="1"', 29;
        [23 23], 'ht="7" customFormat="1" customHeight="1"', 29;
        [24 28], 'ht="25" customFormat="1" customHeight="1"', 29;
        [29 29], 'ht="7" customFormat="1" customHeight="1"', 29;
        [30 34], 'ht="25" customFormat="1" customHeight="1"', 29;
        [35 35], 'ht="7" customFormat="1" customHeight="1"', 29;
        [36 36], 'ht="138" customFormat="1" customHeight="1"', 29;
        [37 39], 'ht="43" customFormat="1" customHeight="1"', 29;
        [44 44], 'hidden="1" ht="60" customFormat="1" customHeight="1"', 29;
        [45 124], 'hidden="1" ht="15" customFormat="1" customHeight="1"', 29;
    };
    s.column_formats = {
        'A', 'width="18" customWidth="1" min="1" max="1"', 29;
        'B', 'width="28" customWidth="1" min="2" max="2"', 29;
        'C', 'width="24" customWidth="1" min="3" max="3"', 29;
        'D', 'width="24" customWidth="1" min="4" max="4"', 29;
        'E', 'width="24" customWidth="1" min="5" max="5"', 29;
        'F', 'width="24" customWidth="1" min="6" max="6"', 29;
        'G', 'width="25" customWidth="1" min="7" max="7"', 29;
        'H', 'width="25" customWidth="1" min="8" max="8"', 29;
        'I', 'width="25" customWidth="1" min="9" max="9"', 29;
        'J', 'width="25" customWidth="1" min="10" max="10"', 29;
        'K', 'width="25" customWidth="1" min="11" max="11"', 29;
        'L', 'width="45" customWidth="1" min="12" max="12"', 29;
        'M', 'width="45" customWidth="1" min="13" max="13"', 29;
        'N', 'width="45" customWidth="1" min="14" max="14"', 29;
        'O', 'width="25" customWidth="1" min="15" max="15"', 29;
        'P', 'width="25" customWidth="1" min="16" max="16"', 29;
        'Q', 'width="22" customWidth="1" min="17" max="17"', 29;
        'R', 'width="22" customWidth="1" min="18" max="18"', 29;
        'S', 'width="22" customWidth="1" min="19" max="19"', 29;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF839B79" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="1" ySplit="5" topLeftCell="B6" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" paperSize="9" fitToHeight="1" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3' ...
            '" />'];
    };
    s.merges = {'A12:F12', 'A18:F18', 'A1:F2', 'A24:F24', 'A30:F30', ...
        'A36:F39', 'A4:A5', 'A6:F6', 'B4:B5', 'C4:F4'};
    s.print_area = '$A$1:$F$39';
    s.print_title_rows = '$1:$5';
    d.sheets(7) = s;
    % Table S6: approved dimensions, data-format regions and print layout.
    s.name = 'Table S6';
    s.rows = 124;
    s.columns = 21;
    s.regions = {
        'A1:A1', 20;
        'B1:F1', 5;
        'G1:N39', 0;
        'O1:U39', 5;
        'A2:F2', 5;
        'A3:F3', 21;
        'A4:B4', 22;
        'C4:C4', 23;
        'D4:F4', 5;
        'A5:B5', 24;
        'C5:F5', 22;
        'A6:A6', 25;
        'B6:F6', 26;
        'A7:A10', 21;
        'B7:F10', 27;
        'A11:F11', 21;
        'A12:A12', 25;
        'B12:F12', 26;
        'A13:A16', 21;
        'B13:F16', 27;
        'A17:F17', 21;
        'A18:A18', 25;
        'B18:F18', 26;
        'A19:A22', 21;
        'B19:F22', 27;
        'A23:F23', 21;
        'A24:A24', 25;
        'B24:F24', 26;
        'A25:A28', 21;
        'B25:F28', 27;
        'A29:F29', 21;
        'A30:A30', 25;
        'B30:F30', 26;
        'A31:A34', 21;
        'B31:F34', 27;
        'A35:F35', 21;
        'A36:A36', 28;
        'B36:F36', 5;
        'A37:F39', 5;
        'A40:A40', 30;
        'B40:U40', 5;
        'A41:U41', 5;
        'A42:N43', 21;
        'O42:U43', 5;
        'A44:O44', 6;
        'P44:S44', 31;
        'T44:U124', 32;
        'A45:A124', 9;
        'B45:B124', 8;
        'C45:C124', 10;
        'D45:E124', 8;
        'F45:G124', 11;
        'H45:J124', 19;
        'K45:M124', 9;
        'N45:O124', 11;
        'P45:P124', 33;
        'Q45:Q124', 27;
        'R45:S124', 34;
    };
    s.row_formats = {
        [1 2], 'ht="24" customFormat="1" customHeight="1"', 29;
        [3 3], 'ht="7" customFormat="1" customHeight="1"', 29;
        [4 5], 'ht="23" customFormat="1" customHeight="1"', 29;
        [6 10], 'ht="25" customFormat="1" customHeight="1"', 29;
        [11 11], 'ht="7" customFormat="1" customHeight="1"', 29;
        [12 16], 'ht="25" customFormat="1" customHeight="1"', 29;
        [17 17], 'ht="7" customFormat="1" customHeight="1"', 29;
        [18 22], 'ht="25" customFormat="1" customHeight="1"', 29;
        [23 23], 'ht="7" customFormat="1" customHeight="1"', 29;
        [24 28], 'ht="25" customFormat="1" customHeight="1"', 29;
        [29 29], 'ht="7" customFormat="1" customHeight="1"', 29;
        [30 34], 'ht="25" customFormat="1" customHeight="1"', 29;
        [35 35], 'ht="7" customFormat="1" customHeight="1"', 29;
        [36 36], 'ht="138" customFormat="1" customHeight="1"', 29;
        [37 39], 'ht="43" customFormat="1" customHeight="1"', 29;
        [40 41], 'ht="20" customFormat="1" customHeight="1"', 29;
        [42 43], 'ht="18" customFormat="1" customHeight="1"', 29;
        [44 44], 'ht="60" customFormat="1" customHeight="1"', 29;
        [45 124], 'ht="15" customFormat="1" customHeight="1"', 29;
    };
    s.column_formats = {
        'A', 'width="18" customWidth="1" min="1" max="1"', 29;
        'B', 'width="28" customWidth="1" min="2" max="2"', 29;
        'C', 'width="24" customWidth="1" min="3" max="3"', 29;
        'D', 'width="24" customWidth="1" min="4" max="4"', 29;
        'E', 'width="24" customWidth="1" min="5" max="5"', 29;
        'F', 'width="24" customWidth="1" min="6" max="6"', 29;
        'G', 'width="25" customWidth="1" min="7" max="7"', 29;
        'H', 'width="25" customWidth="1" min="8" max="8"', 29;
        'I', 'width="25" customWidth="1" min="9" max="9"', 29;
        'J', 'width="25" customWidth="1" min="10" max="10"', 29;
        'K', 'width="25" customWidth="1" min="11" max="11"', 29;
        'L', 'width="25" customWidth="1" min="12" max="12"', 29;
        'M', 'width="25" customWidth="1" min="13" max="13"', 29;
        'N', 'width="25" customWidth="1" min="14" max="14"', 29;
        'O', 'width="25" customWidth="1" min="15" max="15"', 29;
        'P', 'width="27" customWidth="1" min="16" max="16"', 29;
        'Q', 'width="22" customWidth="1" min="17" max="17"', 29;
        'R', 'width="22" customWidth="1" min="18" max="18"', 29;
        'S', 'width="22" customWidth="1" min="19" max="19"', 29;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetPr', ['<sheetPr><tabColor rgb="FF839B79" /><outlinePr summaryBelow="1" summaryRight="1" />' ...
            '<pageSetUpPr /></sheetPr>'];
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="1" ySplit="5" topLeftCell="B6" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" paperSize="9" fitToHeight="1" fitToWidth="1" />';
        'pageMargins', ['<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3' ...
            '" />'];
    };
    s.merges = {'A12:F12', 'A18:F18', 'A1:F2', 'A24:F24', 'A30:F30', ...
        'A36:F39', 'A40:S41', 'A4:A5', 'A6:F6', 'B4:B5', 'C4:F4'};
    s.print_area = '$A$1:$F$39';
    s.print_title_rows = '$1:$5';
    d.sheets(8) = s;
    % Fig5_Probability: approved dimensions, data-format regions and print layout.
    s.name = 'Fig5_Probability';
    s.rows = 1001;
    s.columns = 13;
    s.regions = {
        'A1:M1', 6;
        'A2:A1001', 8;
        'B2:B1001', 9;
        'C2:D1001', 11;
        'E2:E1001', 10;
        'F2:F1001', 9;
        'G2:G1001', 11;
        'H2:H1001', 10;
        'I2:M1001', 11;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 1001], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="20" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'autoFilter', '<autoFilter ref="A1:M1001" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$M$1001';
    s.print_title_rows = '$1:$1';
    d.sheets(9) = s;
    % Fig5_Reduction: approved dimensions, data-format regions and print layout.
    s.name = 'Fig5_Reduction';
    s.rows = 501;
    s.columns = 13;
    s.regions = {
        'A1:M1', 6;
        'A2:B501', 8;
        'C2:C501', 9;
        'D2:L501', 11;
        'M2:M501', 9;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 501], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="20" customWidth="1" min="1" max="1"', 5;
        'B', 'width="20" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'autoFilter', '<autoFilter ref="A1:M501" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$M$501';
    s.print_title_rows = '$1:$1';
    d.sheets(10) = s;
    % FigS4_Probability: approved dimensions, data-format regions and print layout.
    s.name = 'FigS4_Probability';
    s.rows = 1001;
    s.columns = 16;
    s.regions = {
        'A1:P1', 6;
        'A2:A1001', 8;
        'B2:B1001', 9;
        'C2:D1001', 11;
        'E2:E1001', 10;
        'F2:F1001', 9;
        'G2:G1001', 11;
        'H2:H1001', 10;
        'I2:P1001', 11;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 1001], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="20" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
        'O', 'width="25" customWidth="1" min="15" max="15"', 5;
        'P', 'width="25" customWidth="1" min="16" max="16"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'autoFilter', '<autoFilter ref="A1:P1001" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$P$1001';
    s.print_title_rows = '$1:$1';
    d.sheets(11) = s;
    % FigS5A: approved dimensions, data-format regions and print layout.
    s.name = 'FigS5A';
    s.rows = 21;
    s.columns = 26;
    s.regions = {
        'A1:Z1', 6;
        'A2:A21', 8;
        'B2:B21', 11;
        'C2:C21', 8;
        'D2:D21', 9;
        'E2:K21', 11;
        'L2:M21', 9;
        'N2:Q21', 11;
        'R2:U21', 8;
        'V2:W21', 11;
        'X2:Y21', 8;
        'Z2:Z21', 11;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 21], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="25" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
        'O', 'width="25" customWidth="1" min="15" max="15"', 5;
        'P', 'width="25" customWidth="1" min="16" max="16"', 5;
        'Q', 'width="25" customWidth="1" min="17" max="17"', 5;
        'R', 'width="25" customWidth="1" min="18" max="18"', 5;
        'S', 'width="25" customWidth="1" min="19" max="19"', 5;
        'T', 'width="25" customWidth="1" min="20" max="20"', 5;
        'U', 'width="25" customWidth="1" min="21" max="21"', 5;
        'V', 'width="25" customWidth="1" min="22" max="22"', 5;
        'W', 'width="25" customWidth="1" min="23" max="23"', 5;
        'X', 'width="25" customWidth="1" min="24" max="24"', 5;
        'Y', 'width="25" customWidth="1" min="25" max="25"', 5;
        'Z', 'width="25" customWidth="1" min="26" max="26"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'autoFilter', '<autoFilter ref="A1:Z21" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$Z$21';
    s.print_title_rows = '$1:$1';
    d.sheets(12) = s;
    % FigS5B: approved dimensions, data-format regions and print layout.
    s.name = 'FigS5B';
    s.rows = 21;
    s.columns = 26;
    s.regions = {
        'A1:Z1', 6;
        'A2:A21', 8;
        'B2:B21', 11;
        'C2:C21', 8;
        'D2:D21', 9;
        'E2:K21', 11;
        'L2:M21', 9;
        'N2:Q21', 11;
        'R2:U21', 8;
        'V2:W21', 11;
        'X2:Y21', 8;
        'Z2:Z21', 11;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 21], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="25" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
        'O', 'width="25" customWidth="1" min="15" max="15"', 5;
        'P', 'width="25" customWidth="1" min="16" max="16"', 5;
        'Q', 'width="25" customWidth="1" min="17" max="17"', 5;
        'R', 'width="25" customWidth="1" min="18" max="18"', 5;
        'S', 'width="25" customWidth="1" min="19" max="19"', 5;
        'T', 'width="25" customWidth="1" min="20" max="20"', 5;
        'U', 'width="25" customWidth="1" min="21" max="21"', 5;
        'V', 'width="25" customWidth="1" min="22" max="22"', 5;
        'W', 'width="25" customWidth="1" min="23" max="23"', 5;
        'X', 'width="25" customWidth="1" min="24" max="24"', 5;
        'Y', 'width="25" customWidth="1" min="25" max="25"', 5;
        'Z', 'width="25" customWidth="1" min="26" max="26"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'autoFilter', '<autoFilter ref="A1:Z21" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$Z$21';
    s.print_title_rows = '$1:$1';
    d.sheets(13) = s;
    % FigS5C: approved dimensions, data-format regions and print layout.
    s.name = 'FigS5C';
    s.rows = 21;
    s.columns = 26;
    s.regions = {
        'A1:Z1', 6;
        'A2:A21', 8;
        'B2:B21', 11;
        'C2:C21', 8;
        'D2:D21', 9;
        'E2:K21', 11;
        'L2:M21', 9;
        'N2:Q21', 11;
        'R2:U21', 8;
        'V2:W21', 11;
        'X2:Y21', 8;
        'Z2:Z21', 11;
    };
    s.row_formats = {
        [1 1], 'ht="60" customHeight="1"', 5;
        [2 21], 'ht="15" customHeight="1"', 5;
    };
    s.column_formats = {
        'A', 'width="25" customWidth="1" min="1" max="1"', 5;
        'B', 'width="25" customWidth="1" min="2" max="2"', 5;
        'C', 'width="25" customWidth="1" min="3" max="3"', 5;
        'D', 'width="25" customWidth="1" min="4" max="4"', 5;
        'E', 'width="25" customWidth="1" min="5" max="5"', 5;
        'F', 'width="25" customWidth="1" min="6" max="6"', 5;
        'G', 'width="25" customWidth="1" min="7" max="7"', 5;
        'H', 'width="25" customWidth="1" min="8" max="8"', 5;
        'I', 'width="25" customWidth="1" min="9" max="9"', 5;
        'J', 'width="25" customWidth="1" min="10" max="10"', 5;
        'K', 'width="25" customWidth="1" min="11" max="11"', 5;
        'L', 'width="25" customWidth="1" min="12" max="12"', 5;
        'M', 'width="25" customWidth="1" min="13" max="13"', 5;
        'N', 'width="25" customWidth="1" min="14" max="14"', 5;
        'O', 'width="25" customWidth="1" min="15" max="15"', 5;
        'P', 'width="25" customWidth="1" min="16" max="16"', 5;
        'Q', 'width="25" customWidth="1" min="17" max="17"', 5;
        'R', 'width="25" customWidth="1" min="18" max="18"', 5;
        'S', 'width="25" customWidth="1" min="19" max="19"', 5;
        'T', 'width="25" customWidth="1" min="20" max="20"', 5;
        'U', 'width="25" customWidth="1" min="21" max="21"', 5;
        'V', 'width="25" customWidth="1" min="22" max="22"', 5;
        'W', 'width="25" customWidth="1" min="23" max="23"', 5;
        'X', 'width="25" customWidth="1" min="24" max="24"', 5;
        'Y', 'width="25" customWidth="1" min="25" max="25"', 5;
        'Z', 'width="25" customWidth="1" min="26" max="26"', 5;
    };
    s.parts = {
        'sheetFormatPr', '<sheetFormatPr baseColWidth="8" defaultRowHeight="15" />';
        'sheetViews', ['<sheetViews>' ...
            '<sheetView showGridLines="0" topLeftCell="A1" zoomScale="90" workbookViewId="0">' ...
            '<pane xSplit="2" ySplit="1" topLeftCell="C2" activePane="bottomRight" state="frozen" ' ...
            '/>' ...
            '<selection pane="topRight" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomLeft" activeCell="A1" sqref="A1" />' ...
            '<selection pane="bottomRight" activeCell="A1" sqref="A1" /></sheetView></sheetViews>'];
        'pageSetup', '<pageSetup orientation="landscape" fitToHeight="0" fitToWidth="1" />';
        'autoFilter', '<autoFilter ref="A1:Z21" />';
    };
    s.merges = {};
    s.print_area = '$A$1:$Z$21';
    s.print_title_rows = '$1:$1';
    d.sheets(14) = s;
    % Approved ten-sheet organization; only analytical-sheet structure changes.
    d.sheets = d.sheets([1 5 6 3 4 11 10 12 7 8]);
    names = {'README', 'Representative_Outcome_Means', 'ACS_Intervention_Effects', ...
        'Substitution_Sequence', 'Substitution_Contributions', ...
        'Future_Pathogen_Probabilities', 'Future_Pathogen_Effects', ...
        'Sensitivity_Analysis', 'Table S5', 'Table S6'};
    for k = 1:numel(names)
        d.sheets(k).name = names{k};
    end
    d.sheets(1).rows = 87;
    d.sheets(1).columns = 6;
    d.sheets(1).regions(end + 1, :) = {'A22:C36', 8};
    d.sheets(1).print_area = '$A$1:$C$36';
    d.sheets(8).rows = 61;
    for k = 1:size(d.sheets(8).regions, 1)
        d.sheets(8).regions{k, 1} = regexprep(d.sheets(8).regions{k, 1}, '21$', '61');
    end
    d.sheets(8).row_formats{2, 1} = [2 61];
    for k = 1:size(d.sheets(8).parts, 1)
        d.sheets(8).parts{k, 2} = strrep(d.sheets(8).parts{k, 2}, 'A1:Z21', 'A1:Z61');
    end
    d.sheets(8).print_area = '$A$1:$Z$61';
    % Put manuscript tables immediately after the workbook guide.
    d.sheets = d.sheets([1 9 10 2 3 4 5 6 7 8]);

end

%% S5. Structural manuscript headers; all result cells come from MAT statistics
function cells = paper_heading_cells(number)
    cells = cell(39, 6);
    switch number
        case 5
            cells{4, 1} = 'Pathogen';
            cells{4, 2} = 'Baseline days at hospital capacity (95% MC CI)';
            cells{4, 3} = 'Mean reduction in days at hospital capacity with ACSs';
            cells{5, 3} = '8%';
            cells{5, 4} = '16%';
            cells{5, 5} = '32%';
            cells{5, 6} = '50%';
            cells{6, 1} = 'Regions with low traditional hospital bed capacity (57 beds per 100,000 population)';
            cells{12, 1} = ['Regions with low-middle traditional hospital bed capacity (140 beds per 100,000 popul' ...
                'ation)'];
            cells{18, 1} = ['Regions with moderate traditional hospital bed capacity (283 beds per 100,000 populat' ...
                'ion)'];
            cells{24, 1} = ['Regions with moderate-high traditional hospital bed capacity (446 beds per 100,000 po' ...
                'pulation)'];
            cells{30, 1} = ['Regions with high traditional hospital bed capacity (736 beds per 100,000 population)'];
        case 6
            cells{4, 1} = 'Pathogen';
            cells{4, 2} = 'Baseline infections (95% MC CI)';
            cells{4, 3} = 'Relative reduction in cumulative infections with ACSs (%)';
            cells{5, 3} = '8%';
            cells{5, 4} = '16%';
            cells{5, 5} = '32%';
            cells{5, 6} = '50%';
            cells{6, 1} = 'Regions with low traditional hospital bed capacity (57 beds per 100,000 population)';
            cells{12, 1} = ['Regions with low-middle traditional hospital bed capacity (140 beds per 100,000 popul' ...
                'ation)'];
            cells{18, 1} = ['Regions with moderate traditional hospital bed capacity (283 beds per 100,000 populat' ...
                'ion)'];
            cells{24, 1} = ['Regions with moderate-high traditional hospital bed capacity (446 beds per 100,000 po' ...
                'pulation)'];
            cells{30, 1} = ['Regions with high traditional hospital bed capacity (736 beds per 100,000 population)'];
        otherwise
            error('Unknown manuscript table.');
    end
end
