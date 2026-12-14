% FC04_GENERATE_FIGURES Reproduce manuscript figures from saved results and frozen inputs.
% Supporting code for the manuscript:
%   Exploring the impact of alternate care sites on hospital strain in the
%   early stages of future pandemics: a modeling study.
%
% This is the single maintained plotting entry. It does not run the model,
% draw new parameters, or recalculate confidence intervals.
% Usage:
%   fc04_generate_figures('Fig3', mat_file, output_folder)
%   fc04_generate_figures('Fig4', mat_file, output_folder)
%   fc04_generate_figures('Fig5', mat_file, output_folder, resolution, report_folder)
%   [fig, files, validation] = fc04_generate_figures('FigS1', output_folder, source_file)
%   fc04_generate_figures('FigS2', mat_file, output_folder)
%   fc04_generate_figures('FigS3', mat_file, output_folder)
%   fc04_generate_figures('FigS4', project_root, output_folder, report_folder)
%   fc04_generate_figures('FigS5', project_root, mode, output_folder, data_folder)
% Optional arguments retain their existing defaults; see the local functions.
% FC_model_main.m coordinates the complete saved-result plotting workflow.
% Fig S1 returns an open figure; its caller owns closing that figure.
% Other formal renderers retain their existing onCleanup figure lifetimes.

%% Select the manuscript figure
function varargout = fc04_generate_figures(figure_id, varargin)
    figure_id = validatestring(char(figure_id), ...
        {'Fig3', 'Fig4', 'Fig5', 'FigS1', 'FigS2', 'FigS3', 'FigS4', 'FigS5'});
    switch figure_id
        case 'Fig3'
            [varargout{1:nargout}] = plot_fig3(varargin{:});
        case 'Fig4'
            [varargout{1:nargout}] = plot_fig4(varargin{:});
        case 'Fig5'
            [varargout{1:nargout}] = plot_fig5(varargin{:});
        case 'FigS1'
            [varargout{1:nargout}] = plot_figS1(varargin{:});
        case 'FigS2'
            [varargout{1:nargout}] = plot_figS2(varargin{:});
        case 'FigS3'
            [varargout{1:nargout}] = plot_figS3(varargin{:});
        case 'FigS4'
            [varargout{1:nargout}] = plot_figS4(varargin{:});
        case 'FigS5'
            [varargout{1:nargout}] = plot_figS5(varargin{:});
    end
end

%% Fig3 rendering
function plot_fig3(mat_file, output_folder)
    % Maintained formal-only entry: update the unique accepted PNG in place.
    code = fileparts(mfilename('fullpath'));
    addpath(code);

    if nargin < 1
        mat_file = [];
    end
    [mat_file, ~] = fc_project_files('fc_setup', mat_file);

    if nargin < 2 || isempty(output_folder)
        output_folder = fullfile(fileparts(code), 'output');
    end
    fc_figure_support('fc_check_destination', output_folder, mat_file, false);
    fc_figure_support('up_plot_group', mat_file, output_folder, 'main');
end

%% Fig4 rendering
function plot_fig4(mat_file, output_folder)
    % Maintained formal-only entry: update the unique accepted PNG in place.
    code = fileparts(mfilename('fullpath'));
    addpath(code);

    if nargin < 1
        mat_file = [];
    end
    [mat_file, ~] = fc_project_files('fc_setup', mat_file);

    if nargin < 2 || isempty(output_folder)
        output_folder = fullfile(fileparts(code), 'output');
    end
    fc_figure_support('fc_check_destination', output_folder, mat_file, false);
    up_plot_fig4(mat_file, output_folder);
end

function up_plot_fig4(mat_file, output_folder)
    % Maintained Fig 4 wrapper; unique formal name.
    fc_figure_support('plot_acs_capacity_facets', mat_file, output_folder, 'Fig4_ACS_effectiveness.png', ...
        'reduction');
end

%% Fig5 rendering
function plot_fig5(mat_file, output_folder, resolution, report_folder)
    % Unique maintained Fig5 PNG; published MAT is read-only.
    code = fileparts(mfilename('fullpath'));
    addpath(code);

    if nargin < 1
        mat_file = [];
    end
    [mat_file, ~] = fc_project_files('fc_setup', mat_file);

    if nargin < 2 || isempty(output_folder)
        output_folder = fullfile(fileparts(code), 'output');
    end

    if nargin < 3
        resolution = 600;
    end

    if nargin < 4 || isempty(report_folder)
        report_folder = fullfile(fileparts(code), 'working', 'reports', 'figure_render_metadata');
    end

    if ~isfolder(report_folder)
        mkdir(report_folder);
    end
    palette = [239, 245, 250; 214, 230, 242; 182, 211, 233; 134, 185, 219; 75, 151, 202; 0, 114, 189; 8, ...
        69, 120] / 255;
    options = struct('Candidate', true, 'Round3', true, 'FinalLayout', true, ...
        'EdgesPP', [1, 5, 10, 20, 30, 40, Inf], 'Palette', palette, 'Resolution', resolution, ...
        'OutputName', 'Fig5_Future_pathogens.png', 'ExportPDF', false, 'DetailsFolder', report_folder);
    fc_figure_support('fc_check_destination', output_folder, mat_file, false);
    up_plot_fig5(mat_file, output_folder, false, options);
end

% Prepare saved scenario grids
function up_plot_fig5(mat_file, root, include_supplements, options)
    if nargin < 3
        include_supplements = false;
    end

    if nargin < 4
        plot_fig5(mat_file, root);

        if ~include_supplements
            return
        end
        options = struct('SkipMain', true);
    end

    % Actual grid cells only. Class limits cover the new results without clipping.
    a = fc_figure_support('fc_final_fig5_grids', mat_file, [57, 140, 283, 446, 736]);
    R = a.R(:)';
    P = 100 * a.P(:)';
    G = arrayfun(@(g)g.reduction, a.grids, 'UniformOutput', false);
    mx = max(cellfun(@(g)max(g, [], 'all'), G));
    top = max(1, min(100, 10 * ceil(mx / 10)));
    edges = unique([0, 1, 5, 10, 20, 40, top]);
    edges = edges(edges <= top);
    assert(edges(end) >= mx);

    if isfield(options, 'EdgesPP')
        edges = options.EdgesPP;
        assert(all(diff(edges) > 0) && edges(end) >= mx);
    end
    output_name = 'Fig5_Future_pathogens.png';

    if isfield(options, 'OutputName')
        output_name = options.OutputName;
    end

    if ~isfield(options, 'SkipMain') || ~options.SkipMain
        draw_main_grid(mat_file, G, R, P, edges, fullfile(root, output_name), options);
    end

    if ~include_supplements
        return
    end

    % Original probabilities are retained as discrete grid supplements too.
    a = fc_figure_support('fc_final_fig5_grids', ...
        mat_file); % Explicitly retain the accepted283/736 supplements.
    M = {a.grids(1).probability(:, :, 1), a.grids(1).probability(:, :, 2), a.grids(2).probability(:, :, ...
        1), ...
        a.grids(2).probability(:, :, 2)};
    tt = {'A. 283 beds/100,000; ACS 0%', 'B. 283 beds/100,000; ACS 50%', 'C. 736 beds/100,000; ACS 0%', ...
        'D. 736 beds/100,000; ACS 50%'};
    pe = 0:10:100;
    pl = [{'0'}, arrayfun(@(j)sprintf('>%g-%g', pe(j - 1), pe(j)), 2:numel(pe), 'UniformOutput', false)];
    draw_cells(M, R, P, pe, pl, tt, fullfile(root, 'Supp_Future_pathogen_probabilities.png'), true);
    M = {a.grids(1).lower, a.grids(1).upper, a.grids(2).lower, a.grids(2).upper};
    mm = max(cellfun(@(g)max(g, [], 'all'), M));
    ee = unique([edges, min(100, 10 * ceil(mm / 10))]);
    ll = cell(1, numel(ee));
    ll{1} = '\leq0';

    for j = 2:numel(ee)
        ll{j} = sprintf('>%g-%g', ee(j - 1), ee(j));
    end
    tt = {'A. 283 beds; lower 95% MC limit', 'B. 283 beds; upper 95% MC limit', ...
        'C. 736 beds; lower 95% MC limit', 'D. 736 beds; upper 95% MC limit'};
    draw_cells(M, R, P, ee, ll, tt, fullfile(root, 'Supp_Future_pathogen_intervals.png'), false);
end

% Render supplementary grid panels
function draw_cells(G, R, P, edges, labels, titles, file, probability)
    palette = [242, 242, 242; 226, 242, 239; 180, 221, 213; 121, 194, 181; 57, 157, 144; 17, 118, 111; 3, ...
        74, 80] / 255;
    cmap = interp1(linspace(0, 1, 7), palette, linspace(0, 1, numel(edges)));
    n = numel(G);
    rows = ceil(n / 2);
    f = figure('Visible', 'off', 'Color', 'w', 'Units', 'centimeters', 'Position', [2, 2, 35, 17.5 * rows]);
    c = onCleanup(@()close(f));
    xe = [R(1) - diff(R(1:2)) / 2, (R(1:end - 1) + R(2:end)) / 2, R(end) + diff(R(end - 1:end)) / 2];
    ye = [max(0, P(1) - diff(P(1:2)) / 2), (P(1:end - 1) + P(2:end)) / 2, min(100, ...
        P(end) + diff(P(end - 1:end)) / 2)];

    for k = 1:n
        row = ceil(k / 2);
        col = mod(k - 1, 2);
        height = .70 / rows;
        bottom = .15 + (rows - row) * .84 / rows;
        ax = axes(f, 'Position', [.08 + col * .385, bottom, .34, height]);
        hold(ax, 'on');
        g = G{k};
        cls = zeros(10);

        for j = 1:numel(edges)
            if j == 1
                mask = g <= edges(j);
            else
                mask = g > edges(j - 1) & g <= edges(j);
            end
            cls(mask) = j;
        end
        assert(all(cls > 0, 'all'), 'FinalPlot:Range', 'A grid value is outside the color classes');

        for ip = 1:10
            for ir = 1:10
                patch(ax, xe([ir, ir + 1, ir + 1, ir]), ye([ip, ip, ip + 1, ip + 1]), cmap(cls(ip, ir), ...
                    :), ...
                    'EdgeColor', 'none');
            end
        end
        [rr, cc] = find(g < 0);

        for j = 1:numel(rr)
            plot(ax, R(cc(j)), P(rr(j)), 'kx', 'MarkerSize', 6, 'LineWidth', 1.1);
        end
        set(ax, 'FontName', 'Times New Roman', 'FontSize', 12.32, 'LineWidth', 1, 'Box', 'off', 'TickDir', ...
            'out', ...
            'Layer', 'top', 'XLim', [xe(1), xe(end)], 'YLim', [ye(1), ye(end)], 'XTick', [1.25, 1.5, 2, ...
                2.5, 3, 3.5, ...
            3.7], 'YTick', 0:20:100, 'XGrid', 'off', 'YGrid', 'off');
        xlabel(ax, 'Basic reproduction number (R_0)', 'FontSize', 14.3);

        if col == 0
            ylabel(ax, 'Proportion of severe cases (%)', 'FontSize', 14.3);
        end
        t = title(ax, titles{k}, 'FontSize', 13.5, 'FontWeight', 'bold', 'Interpreter', 'none');
        t.Units = 'normalized';
        t.Position = [0, 1.045, 0];
        t.HorizontalAlignment = 'left';
        colormap(ax, cmap);
        clim(ax, [.5, numel(edges) + .5]);

        if k == n
            cb = colorbar(ax, 'Position', [.845, .15, .02, .70]);
            cb.Ticks = 1:numel(edges);
            cb.TickLabels = labels;
            cb.FontName = 'Times New Roman';
            cb.FontSize = 12.32;

            if probability
                cb.Label.String = 'Hospital overload probability (%)';
            else
                cb.Label.String = 'Reduction in overload probability (percentage points)';
            end
            cb.Label.FontSize = 14.3;
            ax.Position = [.08 + col * .385, bottom, .34, height];
        end
    end
    exportgraphics(f, file, 'Resolution', 300, 'BackgroundColor', 'white', 'Padding', 42);
end

% Render the main figure and shared scale
function draw_main_grid(mat_file, G, R, P, edges, file, options)
    % Five observed10x10 grids, no interpolation or numerical-range extrapolation.
    %% 1. Verify saved grids and retain the accepted display configuration
    beds = [57, 140, 283, 446, 736];
    assert(numel(G) == 5 && numel(R) == 10 && numel(P) == 10 && all(diff(R) > 0) && all(diff(P) > 0));
    assert(numel(edges) == 7);
    palette = [242, 242, 242; 228, 239, 247; 190, 217, 237; 134, 185, 219; 75, 151, 202; 0, 114, 189; 8, ...
        69, 120] / 255;
    labels = {'(-\infty, 0]', '(0, 1]', '(1, 5]', '(5, 10]', '(10, 20]', '(20, 40]', '(40, 70]'};
    font = 'Times New Roman';
    tick = 19.5;
    heading = 22;
    subheading = heading * .825;
    axis_label = 22.5;
    legend_heading = 20;
    legend_body = 18.5;
    resolution = 300;
    show_negative = true;
    candidate = false;
    final_layout = isfield(options, 'FinalLayout') && options.FinalLayout;
    round3 = isfield(options, 'Round3') && options.Round3;

    if isfield(options, 'Candidate')
        candidate = options.Candidate;
    end

    if candidate
        tick = 19.5 * 1.15;
        heading = 22 * 1.10;
        subheading = 22 * .825 * 1.10;
        axis_label = 22.5 * 1.12;
        legend_heading = 20 * 1.12;
        legend_body = 18.5 * 1.15;
        show_negative = false;
        labels = cell(1, 7);
        labels{1} = sprintf('\\leq %g', edges(1));

        for j = 2:7
            labels{j} = sprintf('(%g, %g]', edges(j - 1), edges(j));
        end
    end

    if round3
        labels{7} = '> 40';
    end

    if isfield(options, 'Palette')
        palette = options.Palette;
        assert(isequal(size(palette), [7, 3]));
    end

    if isfield(options, 'Resolution')
        resolution = options.Resolution;
    end
    %% 2. Compute physical panel geometry and pixel-rounded export dimensions
    sz = [44, 31];

    if final_layout
        sz(2) = 30.1;
    end
    pixels = round(sz / 2.54 * resolution);
    f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [2, 2, sz]);
    guard = onCleanup(@()close(f));
    positions = [.067, .565, .258, .325; .387, .565, .258, .325; .707, .565, .258, .325; ...
        .067, .115, .258, .325; .387, .115, .258, .325];

    if candidate
        positions(:, 1) = [.067; .398; .717; .067; .398];
    end

    if final_layout
        positions(:, 1) = [.073; .404; .717; .073; .404];
        positions(:, 2) = [16.9; 16.9; 16.9; 3.2; 3.2] / sz(2);
        positions(:, 4) = 10.075 / sz(2);
    end
    capacity_names = {'Low hospital bed capacity', 'Low-middle hospital bed capacity', ...
        'Moderate hospital bed capacity', 'Moderate-high hospital bed capacity', ...
            'High hospital bed capacity'};
    B = fc_figure_support('fc_final_table', mat_file, 'Fig5_Reduction');
    assert(height(B) == 500);
    requested_heading = heading;

    if candidate

        % Slight anchor adjustments retain all five axes sizes/ratios, not compression.
        % Fit the enlarged common title size to real glyph extents; never reduce body fonts.
        fit = 1;

        for k = 1:5
            pa = axes(f, 'Position', [0, 0, 1, 1], 'Visible', 'off');
            probe = text(pa, 0, 0, sprintf('%c. %s', 'A' + k - 1, capacity_names{k}), ...
                'FontName', font, 'FontSize', heading, 'FontWeight', 'bold', 'Interpreter', 'none', ...
                    'Visible', 'off');
            probe.Units = 'centimeters';
            drawnow;

            if mod(k, 3) == 0
                room = (1 - positions(k, 1)) * sz(1) - .12;
            else
                room = .331 * sz(1) - .15;
            end
            fit = min(fit, room / probe.Extent(3));
            delete(pa);
        end
        heading = heading * min(1, fit * .995);
        assert(heading >= 22 * 1.075, 'Fig5:TitleFit', 'Enlarged titles need additional space.');
    end

    %% 3. Draw each verified grid in the established object order
    % Use actual sampled centers; fewer repeated x labels retain publication readability.
    xindices = [1, 3, 5, 7, 10];
    axes_handles = gobjects(5, 1);
    title_top = zeros(5, 1);

    for k = 1:5
        a = axes(f, 'Position', positions(k, :));
        axes_handles(k) = a;
        hold(a, 'on');
        g = G{k};
        cls = zeros(10);
        counts = zeros(1, 7);

        for j = 1:7
            if j == 1
                mask = g <= edges(j);
            else
                mask = g > edges(j - 1) & g <= edges(j);
            end
            cls(mask) = j;
            counts(j) = sum(mask, 'all');
        end
        assert(all(cls > 0, 'all') && sum(counts) == 100);

        for ip = 1:10
            for ir = 1:10
                q = B(B.hospital_beds_per_100k == beds(k) & B.basic_reproduction_number == R(ir) & ...
                    abs(100 * B.severe_case_proportion - P(ip)) < 1e-10, :);
                assert(height(q) == 1 && q.reduction_pp == g(ip, ir));
                patch(a, ir + [-.5, .5, .5, -.5], ip + [-.5, -.5, .5, .5], palette(cls(ip, ir), :), ...
                    'EdgeColor', 'none', 'Tag', 'Fig5GridCell');
            end
        end

        if show_negative
            [rr, cc] = find(g < 0);
        else
            rr = [];
            cc = [];
        end

        for j = 1:numel(rr)
            plot(a, cc(j), rr(j), 'kx', 'MarkerSize', 8, 'LineWidth', 1.35);
            q = B(B.hospital_beds_per_100k == beds(k) & B.basic_reproduction_number == R(cc(j)) & ...
                abs(100 * B.severe_case_proportion - P(rr(j))) < 1e-10, :);
            fprintf( ...
                'NEGATIVE_POINT id=%s beds=%g R0=%.17g ps=%.17g reduction_pp=%.17g lower_pp=%.17g upper_pp=%.17g\n', ...
                q.condition_id, beds(k), R(cc(j)), P(rr(j)) / 100, q.reduction_pp, q.lower_pp, q.upper_pp);
        end
        set(a, 'XLim', [.5, 10.5], 'YLim', [.5, 10.5], 'XTick', xindices, 'YTick', 1:10, ...
            'XTickLabel', compose('%.2f', R(xindices)), 'YTickLabel', compose('%.1f', P), ...
            'FontName', font, 'FontSize', tick, 'LineWidth', 1, 'Box', 'off', 'TickDir', 'out', 'Layer', ...
                'top', 'XGrid', 'off', 'YGrid', 'off', 'XMinorGrid', 'off', 'YMinorGrid', 'off');

        if round3

            % Tick locations are the exact affine transform of physical parameter values.
            xt = 1.0:.5:3.5;
            yt = 0:20:100;

            if final_layout
                xt = 1.0:.5:4.0;
            end
            set(a, 'XLim', [-.15, 10.5], 'XTick', 1 + (xt - R(1)) / (R(2) - R(1)), ...
                'XTickLabel', compose('%.1f', xt), 'YTick', 1 + (yt - P(1)) / (P(2) - P(1)), ...
                'YTickLabel', compose('%g', yt));

            if final_layout
                a.XLim = [-.15, 1 + (4 - R(1)) / (R(2) - R(1))];
            end
        end

        if ~ismember(k, [1, 4])
            a.YTickLabel = [];
        end
        t = title(a, sprintf('%c. %s', 'A' + k - 1, capacity_names{k}), ...
            'FontName', font, 'FontSize', heading, 'FontWeight', 'bold', 'Interpreter', 'none');
        t.Units = 'centimeters';
        t.HorizontalAlignment = 'left';
        t.VerticalAlignment = 'bottom';
        sub = text(a, 0, positions(k, 4) * sz(2) + .18, sprintf('%g beds per 100,000 population', ...
            beds(k)), ...
            'Units', 'centimeters', 'FontName', font, 'FontSize', subheading, 'FontWeight', 'normal', ...
                'Interpreter', 'none', ...
            'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', 'Clipping', 'off');
        probe = text(a, 0, 0, capacity_names{k}, 'Units', 'centimeters', 'FontName', font, ...
            'FontSize', heading, 'FontWeight', 'bold', 'Visible', 'off');
        drawnow;
        indent = t.Extent(3) - probe.Extent(3);
        delete(probe);
        assert(indent > 0);
        sub.Position(1) = indent;
        se = sub.Extent;
        sub.Position(2) = sub.Position(2) + positions(k, 4) * sz(2) + .18 - se(2);
        se = sub.Extent;
        te = t.Extent;
        t.Position = [0, t.Position(2) + se(2) + se(4) + .12 - te(2), 0];
        drawnow;
        te = t.Extent;
        title_top(k) = positions(k, 2) * sz(2) + te(2) + te(4);
        assert(title_top(k) < sz(2) - .25, 'Fig5:Clipping', 'Title exceeds canvas.');

        if candidate
            if mod(k, 3) == 0
                title_room = (1 - positions(k, 1)) * sz(1) - .12;
            else
                title_room = .331 * sz(1) - .15;
            end
        else
            if mod(k, 3) == 0
                title_room = (1 - positions(k, 1)) * sz(1) - .25;
            else
                title_room = .32 * sz(1) - .35;
            end
        end
        assert(te(3) < title_room, 'Fig5:Clipping', 'Panel title reaches adjacent title or canvas edge.');
        fprintf('FIG5_AUDIT beds=%g min=%.17g max=%.17g negative=%d zero=%d counts=%s\n', ...
            beds(k), min(g, [], 'all'), max(g, [], 'all'), sum(g < 0, 'all'), sum(g == 0, 'all'), ...
                mat2str(counts));
    end
    assert(all(title_top(4:5) < positions(1, 2) * sz(2) - 1), 'Fig5:Spacing', ...
        'Lower titles overlap upper axes.');

    %% 4. Position the common color scale and figure-level labels
    % Sixth region is reserved entirely for the one shared discrete color scale.
    lp = [.707, .115, .258, .325];

    if candidate
        lp = [.717, .075, .258, .42];
    end

    if round3
        lp = [.700, .075, .292, .42];
    end
    a = axes(f, 'Position', lp, 'Visible', 'off');
    hold(a, 'on');
    xlim(a, [0, 1]);
    ylim(a, [0, 1]);

    if candidate
        draw_candidate_scale(a, sz, lp, palette, labels, font, legend_heading, tick, legend_body, round3);
    else
        text(a, 0, .98, {'Reduction in overload probability', '(percentage points)'}, 'Units', ...
            'normalized', ...
            'FontName', font, 'FontSize', 20, 'FontWeight', 'bold', 'VerticalAlignment', 'top', ...
                'Interpreter', 'none');
        colormap(a, palette);
        clim(a, [.5, 7.5]);
        cb = colorbar(a, 'Position', [.742, .196, .024, .180]);
        cb.Ticks = 1:7;
        cb.TickLabels = labels;
        cb.TickLabelInterpreter = 'tex';
        cb.FontName = font;
        cb.FontSize = tick;
        cb.LineWidth = .9;
        cb.AxisLocation = 'in';
        a.Position = lp;
        text(a, 0, .20, {'ACS capacity: 50% of', 'traditional hospital capacity'}, 'Units', 'normalized', ...
            'FontName', font, 'FontSize', 18.5, 'FontWeight', 'normal', 'VerticalAlignment', 'top', ...
                'Interpreter', 'none');
        plot(a, .025, .015, 'kx', 'MarkerSize', 8, 'LineWidth', 1.35);
        text(a, .075, .015, 'Negative point estimate', 'Units', 'normalized', 'FontName', font, ...
            'FontSize', 18.5, 'VerticalAlignment', 'middle', 'Interpreter', 'none');
    end
    xlabel_text = 'Basic reproduction number ({\it R}_0)';

    if final_layout
        xlabel_text = 'Basic reproduction number (R_0)';
    end
    xlabel_box = [0, .022, 1, .046];

    if final_layout
        xlabel_box = [0, .007, 1, .045];
    end
    annotation(f, 'textbox', xlabel_box, 'String', xlabel_text, ...
        'FontName', font, 'FontSize', axis_label, 'FontWeight', 'normal', 'Interpreter', 'tex', ...
            'LineStyle', 'none', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'Margin', 0);
    ylpos = [.005, .115, .025, .775];

    if candidate
        ylpos(1) = 0;
    end
    a = axes(f, 'Position', ylpos, 'Visible', 'off');
    text(a, .5, .5, 'Proportion of severe cases (%)', 'Units', 'normalized', 'Rotation', 90, ...
        'FontName', font, 'FontSize', axis_label, 'FontWeight', 'normal', 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'middle', 'Clipping', 'off');
    drawnow;
    %% 5. Export with the original print backend and paper geometry
    set(f, 'PaperUnits', 'inches', 'PaperPosition', [0, 0, pixels / resolution], 'PaperSize', ...
        pixels / resolution, ...
        'InvertHardcopy', 'off');
    print(f, file, '-dpng', sprintf('-r%d', resolution));

    %% 6. Retain all post-export geometry and render-metadata checks
    % PNG-only publication export; PDF generation disabled by user.
    if candidate
        assert(numel(findall(f, 'Type', 'patch', 'Tag', 'Fig5GridCell')) == 500);
        assert(isempty(findall(f, 'Type', 'line', 'Marker', 'x')), 'Fig5:Markers', ...
            'Candidate must contain no x markers.');

        if round3
            for k = 2:5
                assert(isequal(axes_handles(k).XLim, axes_handles(1).XLim));
                assert(isequal(axes_handles(k).XTick, axes_handles(1).XTick));
                assert(isequal(axes_handles(k).YLim, axes_handles(1).YLim));
                assert(isequal(axes_handles(k).YTick, axes_handles(1).YTick));
            end
        end
        details = struct('round3', round3, 'x_limits_grid_units', axes_handles(1).XLim, ...
            'y_limits_grid_units', axes_handles(1).YLim, 'x_ticks_grid_units', axes_handles(1).XTick, ...
            'y_ticks_grid_units', axes_handles(1).YTick, 'R0_centers', R, 'severity_percent_centers', P, ...
            'candidate', true, 'upper_bounds_pp', edges, 'palette', palette, 'canvas_cm', sz, ...
                'axes_positions', positions, ...
            'axes_size_unchanged', all(abs(positions(:, 3) * sz(1) - 11.352) < 1e-10 & abs(positions(:, ...
                4) * sz(2) - 10.075) < 1e-10), 'tick_font', tick, 'title_font', heading, ...
            'requested_title_font', requested_heading, 'subtitle_font', subheading, 'axis_title_font', ...
                axis_label, ...
                'scale_title_font', legend_heading, ...
            'scale_numbers_font', tick, 'ACS_legend_font', legend_body, 'negative_markers', 0, ...
                'grid_cells', 500, 'resolution_dpi', resolution, ...
            'fonts_at_180mm', struct('title', heading * 18 / 44, 'tick', tick * 18 / 44, 'axis_title', ...
                axis_label * 18 / 44));
        [~, name] = fileparts(file);
        fid = fopen(fullfile(options.DetailsFolder, [name, '_render_details.json']), 'w');
        assert(fid > 0);
        fwrite(fid, jsonencode(details), 'char');
        fclose(fid);
    end
    fprintf( ...
        'FIG5_FIVE_CAPACITIES:500 actual cells;1000 scenarios;10000000 accepted simulations; no interpolation.\n');
    fprintf('FIG5_X_CENTERS %s; PS_PERCENT_CENTERS %s\n', mat2str(R, 17), mat2str(P, 17));
    fprintf('FIG5_PUBLICATION_FONTS_AT_180MM title=%.3fpt tick=%.3fpt label=%.3fpt\n', ...
        heading * 18 / 44, tick * 18 / 44, axis_label * 18 / 44);
end

% Position the shared probability scale
function draw_candidate_scale(a, sz, lp, palette, labels, font, title_font, number_font, body_font, round3)
    % All heights measured in physical centimetres; center the legend as one block.
    W = lp(3) * sz(1);
    H = lp(4) * sz(2);
    xlim(a, [0, W]);
    ylim(a, [0, H]);
    headlines = {'Reduction in', 'overload probability', '(percentage points)'};

    if round3
        headlines = {'Reduction in overload probability', '(percentage points)'};
    end
    head = text(a, 0, 0, headlines, ...
        'FontName', font, 'FontSize', title_font, 'FontWeight', 'bold', 'Interpreter', 'none', ...
            'VerticalAlignment', 'bottom');
    footer = text(a, 0, 0, {'ACS capacity: 50% of', 'traditional hospital capacity.'}, ...
        'FontName', font, 'FontSize', body_font, 'Interpreter', 'none', 'VerticalAlignment', 'bottom');

    if round3
        footer.String = '';
        footer.Visible = 'off';
    end
    numbers = gobjects(7, 1);

    for j = 1:7
        numbers(j) = text(a, 0, 0, labels{j}, 'FontName', font, 'FontSize', number_font, 'Interpreter', ...
            'tex', 'VerticalAlignment', 'middle');
    end
    drawnow;
    he = head.Extent;
    fe = footer.Extent;
    ne = vertcat(numbers.Extent);
    row_height = max(ne(:, 4)) + .015;
    head_gap = .28;
    foot_gap = .34;

    if round3
        fe = [0, 0, 0, 0];
        foot_gap = 0;
    end
    block_height = he(4) + head_gap + 7 * row_height + foot_gap + fe(4);
    fprintf('SCALE_MEASURE head=%g foot=%g row=%g total=%g H=%g\n', he(4), fe(4), row_height, ...
        block_height, H);
    assert(block_height <= H - .08, 'Fig5:ScaleFit', 'Legend does not fit without decreasing font sizes.');
    left = 0;
    bottom = (H - block_height) / 2;
    foot_bottom = bottom;
    footer.Position(1) = left;
    footer.Position(2) = footer.Position(2) + foot_bottom - fe(2);
    bar_bottom = foot_bottom + fe(4) + foot_gap;
    bar_left = .90;
    bar_width = 1.05;

    for j = 1:7
        y = bar_bottom + (j - 1) * row_height;
        patch(a, bar_left + [0, bar_width, bar_width, 0], y + [0, 0, row_height, row_height], palette(j, ...
            :), ...
            'EdgeColor', 'none', 'Tag', 'Fig5ScaleCell');
        numbers(j).Position = [bar_left + bar_width + .28, y + row_height / 2, 0];
    end
    head_bottom = bar_bottom + 7 * row_height + head_gap;
    head.Position(1) = left;
    head.Position(2) = head.Position(2) + head_bottom - he(2);
    drawnow;
    he = head.Extent;
    fe = footer.Extent;
    ne = vertcat(numbers.Extent);
    assert(he(1) + he(3) < W + .02 && fe(1) + fe(3) < W + .02 && all(ne(:, 1) + ne(:, 3) < W));
    assert(he(2) + he(4) < H && (round3 || fe(2) > 0) && he(2) > bar_bottom + 7 * row_height);
    assert(all(ne(2:end, 2) > ne(1:end - 1, 2) + ne(1:end - 1, 4)), 'Fig5:ScaleOverlap', ...
        'Scale labels overlap.');
    fprintf('CANDIDATE_SCALE_CM row_height=%.8g head_gap=%.8g foot_gap=%.8g block=%.8g available=%.8g\n', ...
        row_height, head_gap, foot_gap, block_height, H);
end

%% FigS1 rendering
function [fig, files, validation] = plot_figS1(output_folder, source_file)
    % Current potential-future-pathogen Scheme B: nine upstream parameters, frozen rows only.
    % No sampling, density fitting, model execution or independent gamma/tau_h draws.
    % Historical MAT is read ONLY for six original reference-pathogen baselines.
    root = fileparts(fileparts(mfilename('fullpath')));
    addpath(fullfile(root, 'functions'));

    if nargin < 1 || isempty(output_folder)
        output_folder = fullfile(root, 'output');
    end

    if nargin < 2 || isempty(source_file)
        source_file = fullfile(root, 'output/FC_model_frozen_inputs.mat');
    end
    assert(isfolder(output_folder) && isfile(source_file), 'Existing output and frozen bank required.');
    %% Verify frozen samples and reference values without drawing parameters
    state = rng;
    source_sha = fc_project_files('fc_final_digest', source_file);
    a = load(source_file, 'bank');
    bank = a.bank;
    S = bank.samples;
    names = {'incubation_days', 'k', 'pa', 'onset_to_admission_days', 'mild_stage_days', ...
        'presevere_stage_days', 'T1_days', 'T2_days', 'q'};
    assert(height(S) == 10000 && isequal(S.Parameter_ID, (1:10000)') && isequal(bank.parameter_names, names));
    values = S{:, names};
    spec = bank.distribution_spec;
    assert(isequal(size(values), [10000, 9]) && isequal(size(spec), [9, 6]));
    assert(all(isfinite(values), 'all') && all(values >= spec(:, 1)' - 1e-12, ...
        'all') && all(values <= spec(:, 3)' + 1e-12, 'all'));
    ref_file = fullfile(root, 'output/FC_model_frozen_inputs.mat');
    ref_sha = fc_project_files('fc_final_digest', ref_file);
    a = load(ref_file, 'reference_profile');
    old = a.reference_profile;
    assert(isequal(old.param_names, {'R0', 'ps', 'pa', 'k', '1/delta', '1/gamma', '1/phi_H', '1/tau_m', ...
        '1/tau_p', '1/tau_h'}));
    reference = [old.baseline_matrix([5, 4, 3, 7, 8, 9], :); bank.baseline_checks.T1_days'; ...
        bank.baseline_checks.T2_days'; bank.baseline_checks.q'];
    [colors, pathogens] = fc_figure_support('fc_pathogen_colors');
    assert(isequal(string(bank.baseline_checks.Pathogen), pathogens'));
    assert(isequal(size(reference), [9, 4]) && all(isfinite(reference), 'all'));
    conditional_rows = nnz(bank.conditional.active);
    assert(conditional_rows == 0 && isequal(S.T2_days, bank.conditional.T2_unconditional_same_uniform), ...
        'This accepted bank has no active T2 conditioning; review before using a different bank.');
    titles = {'A. 1/\delta', 'B. {\it k}', 'C. {\it p_a}', 'D. 1/\phi_H', ...
        'E. 1/\tau_m', 'F. 1/\tau_p', 'G. {\it T}_1', 'H. {\it T}_2', 'I. Fatality among severe cases'};
    xlabels = {'Days', 'Dimensionless', 'Proportion', 'Days', 'Days', 'Days', 'Days', 'Days', 'Proportion'};
    %% Draw the nine equal-sized parameter panels with the accepted styles
    font = 'Times New Roman';
    fig = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [1, 1, 27, 24]);
    set(fig, 'PaperUnits', 'centimeters', 'PaperSize', [27, 24], 'PaperPosition', [0, 0, 27, 24], ...
        'PaperPositionMode', 'manual');
    axs = gobjects(9, 1);
    bars = gobjects(9, 1);
    lines = gobjects(9, 4);
    counts = zeros(9, 30);
    edges = zeros(9, 31);
    width = .27;
    axis_height = .23;
    left = [.065, .385, .705];
    bottom = [.700, .3825, .065];

    for i = 1:9
        row = ceil(i / 3);
        col = mod(i - 1, 3) + 1;
        ax = axes(fig, 'Position', [left(col), bottom(row), width, axis_height]);
        axs(i) = ax;
        hold(ax, 'on');
        set(ax, 'FontName', font, 'FontSize', 10.5, 'LineWidth', .8, 'Box', 'off', 'TickDir', 'out', ...
            'XGrid', 'off', 'YGrid', 'on', 'GridColor', [.85, .85, .85], 'GridAlpha', .45);
        edges(i, :) = linspace(spec(i, 1), spec(i, 3), 31);
        counts(i, :) = histcounts(values(:, i), edges(i, :));
        assert(sum(counts(i, :)) == 10000);
        bars(i) = histogram(ax, values(:, i), 'BinEdges', edges(i, :), 'FaceColor', [.32, .60, .79], ...
            'FaceAlpha', .82, 'EdgeColor', 'white', 'LineWidth', .35);
        assert(isequal(bars(i).Values, counts(i, :)));
        ymax = max(counts(i, :)) * 1.16;

        for v = 1:4
            lines(i, v) = line(ax, [reference(i, v), reference(i, v)], [0, ymax * .88], 'Color', colors(v, ...
                :), ...
                'LineStyle', '--', 'LineWidth', 1.25);
            assert(isequal(lines(i, v).XData, [reference(i, v), reference(i, v)]));
        end
        pad = .045 * (spec(i, 3) - spec(i, 1));
        xlim(ax, [min(spec(i, 1), min(reference(i, :))) - pad, max(spec(i, 3), max(reference(i, :))) + pad]);
        ylim(ax, [0, ymax]);
        title(ax, titles{i}, 'FontName', font, 'FontSize', 11.7, 'FontWeight', 'bold', 'Interpreter', ...
            'tex', 'HorizontalAlignment', 'left', 'Units', 'normalized', 'Position', [0, 1.045, 0]);
        xlabel(ax, xlabels{i}, 'FontName', font, 'FontSize', 12, 'Interpreter', 'tex');
        ylabel(ax, 'Count', 'FontName', font, 'FontSize', 11.5);
        hold(ax, 'off');
    end
    leg = legend(axs(1), lines(1, :), cellstr(pathogens), 'NumColumns', 4, 'Orientation', 'horizontal', ...
        'Box', 'off', 'FontName', font, 'FontSize', 11, 'Interpreter', 'none', 'AutoUpdate', 'off');
    leg.Units = 'normalized';
    drawnow;
    legend_position = leg.Position;
    legend_position(1) = (1 - legend_position(3)) / 2;
    legend_position(2) = .973;
    leg.Position = legend_position;
    drawnow;
    legend_position = leg.Position;
    legend_center_error = abs(legend_position(1) + legend_position(3) / 2 - .5);
    assert(legend_center_error < 1e-8);

    for ii = 1:9
        for jj = 1:4
            assert(isequal(lines(ii, jj).Color, colors(jj, :)));
        end
    end
    positions = vertcat(axs.Position);
    assert(max(abs(positions(:, 3) - width)) < 1e-12 && max(abs(positions(:, 4) - axis_height)) < 1e-12);

    %% Validate the measured text geometry before exporting the PNG
    % Validate actual text extents after rendering, not only nominal axis positions.
    text_boxes = zeros(9, 4);
    xlabel_boxes = zeros(9, 4);
    ylabel_boxes = zeros(9, 4);

    for i = 1:9
        ax = axs(i);
        ax.Title.Units = 'normalized';
        ax.XLabel.Units = 'normalized';
        ax.YLabel.Units = 'normalized';
        e = ax.Title.Extent;
        xe = ax.XLabel.Extent;
        ye = ax.YLabel.Extent;
        p = ax.Position;
        text_boxes(i, :) = [p(1) + e(1) * p(3), p(2) + e(2) * p(4), e(3) * p(3), e(4) * p(4)];
        xlabel_boxes(i, :) = [p(1) + xe(1) * p(3), p(2) + xe(2) * p(4), xe(3) * p(3), xe(4) * p(4)];
        ylabel_boxes(i, :) = [p(1) + ye(1) * p(3), p(2) + ye(2) * p(4), ye(3) * p(3), ye(4) * p(4)];
        assert(text_boxes(i, 1) > 0 && sum(text_boxes(i, [1, 3])) < 1 && sum(text_boxes(i, [2, ...
            4])) < legend_position(2) - .005, 'Figure title exceeds panel/canvas boundary');

        if i > 3
            assert(sum(text_boxes(i, [2, 4])) < xlabel_boxes(i - 3, 2) - .005, 'Row text overlap');
        end
    end
    assert(isequal(state, rng) && strcmp(source_sha, fc_project_files('fc_final_digest', ...
        source_file)) && strcmp(ref_sha, fc_project_files('fc_final_digest', ref_file)), ...
        'Frozen inputs or RNG changed');
    files = {fullfile(output_folder, 'FigS1_Potential_future_pathogen_parameter_distributions.png')};
    exportgraphics(fig, files{1}, 'Resolution', 400, 'BackgroundColor', 'white', 'Padding', 12);
    validation = struct('status', 'PASS', 'layout', [3, 3], 'data_panels', 9, 'sample_rows', 10000, ...
        'parameter_names', {names}, 'counts', counts, 'bin_edges', edges, 'reference_values', reference, ...
        'source_file', source_file, 'source_sha256', source_sha, 'reference_file', ref_file, ...
            'reference_sha256', ...
        ref_sha, 'conditional_T2_rows', conditional_rows, 'rng_unchanged', true, 'source_unchanged', true, ...
        'new_random_draws', 0, 'derived_parameters_independently_drawn', false, 'k_exact_zero_count', ...
            nnz(S.k == 0), ...
        'reference_k_zeros', reference(2, 1:2), 'SARS1_T2_exact_reference', reference(8, 4), ...
            'T2_PERT_maximum', ...
        spec(8, 3), 'axis_positions', positions, 'rendered_title_boxes', text_boxes, ...
            'rendered_xlabel_boxes', ...
        xlabel_boxes, 'rendered_ylabel_boxes', ylabel_boxes, 'reference_colors', colors, ...
            'reference_pathogens', ...
        pathogens, 'legend_position', legend_position, 'legend_center_error', legend_center_error, ...
            'PNG_sha256', fc_project_files('fc_final_digest', files{1}));
    fig.UserData = validation;
    fprintf('FIGS1_UNKNOWN_VIRUS_NINE_PARAMETERS_PASS\n%s\n', files{1});
end

%% FigS2 rendering
function plot_figS2(mat_file, output_folder)
    % Formal four-capacity parameter-substitution figure.
    code = fileparts(mfilename('fullpath'));
    addpath(code);

    if nargin < 1
        mat_file = [];
    end
    [mat_file, ~] = fc_project_files('fc_setup', mat_file);

    if nargin < 2 || isempty(output_folder)
        output_folder = fullfile(fileparts(code), 'output');
    end
    fc_figure_support('fc_check_destination', output_folder, mat_file, false);
    fc_figure_support('up_plot_group', mat_file, output_folder, 'appendix');
end

%% FigS3 rendering
function plot_figS3(mat_file, output_folder)
    % Formal avoiding-overload figure, using the common Fig 4 layout.
    code = fileparts(mfilename('fullpath'));
    addpath(code);

    if nargin < 1
        mat_file = [];
    end
    [mat_file, ~] = fc_project_files('fc_setup', mat_file);

    if nargin < 2 || isempty(output_folder)
        output_folder = fullfile(fileparts(code), 'output');
    end
    fc_figure_support('fc_check_destination', output_folder, mat_file, false);
    up_plot_figS3(mat_file, output_folder);
end

function up_plot_figS3(mat_file, output_folder)
    % Accepted overload-probability complement, including genuine baseline.
    fc_figure_support('plot_acs_capacity_facets', mat_file, output_folder, ...
        'FigS3_ACS_avoiding_overload.png', 'avoiding');
end

%% FigS4 rendering
function result = plot_figS4(project, output_folder, report_folder)
    % Current accepted quarter-day probabilities, no model execution or inference.
    if nargin < 1
        project = fileparts(fileparts(mfilename('fullpath')));
    end

    if nargin < 2 || isempty(output_folder)
        output_folder = fullfile(project, 'output');
    end

    if nargin < 3 || isempty(report_folder)
        report_folder = fullfile(project, 'working/reports/figure_render_metadata');
    end

    if ~isfolder(report_folder)
        mkdir(report_folder);
    end
    mat = fullfile(project, 'output/FC_model_final_results.mat');
    g = fc_figure_support('fc_final_fig5_grids', mat, [57 140 283 446 736]);
    a = struct('R0', g.R, 'severity', g.P, 'capacities', g.H, 'ACS', [0 .5]);
    a.overload_probability = nan(10, 10, 2, 5);
    a.reduction_pp = nan(10, 10, 5);

    for j = 1:5
        a.overload_probability(:, :, :, j) = g.grids(j).probability / 100;
        a.reduction_pp(:, :, j) = g.grids(j).reduction;
    end
    a.avoiding_probability = 1 - a.overload_probability;
    assert(all(a.avoiding_probability >= 0 & a.avoiding_probability <= 1, 'all'));
    assert(max(abs(100 * squeeze(a.avoiding_probability(:, :, 2, :) - a.avoiding_probability(:, :, 1, ...
        :)) - a.reduction_pp), [], 'all') < 1e-11);
    base = [239 245 250; 214 230 242; 182 211 233; 134 185 219; 75 151 202; 0 114 189; 8 69 120] / 255;
    a.colormap_RGB = interp1(linspace(0, 1, 7), base, linspace(0, 1, 256));
    png = fullfile(output_folder, 'FigS4_Probability_of_avoiding_hospital_overload.png');
    render = draw_existing(a, png);
    result = struct('status', 'PASS', 'source', mat, 'step_days', .25, 'scenarios', 1000, 'pairs', 500, ...
        'render', render);
    f = fopen(fullfile(report_folder, 'FigS4_current_validation.json'), 'w');
    fprintf(f, '%s', jsonencode(result, PrettyPrint = true));
    fclose(f);
end

% Render the paired heatmaps and shared scale
function render = draw_existing(a, png)
    % Compact the row gaps and outer canvas without rescaling panels or fonts.
    %% Compute the accepted 4+4+2 layout in physical coordinates
    canvas = [37, 33];
    cx = @(x)(40 * x - 1.7) / canvas(1);
    cy = @(y)(38 * y) / canvas(2);
    cw = @(x)40 * x / canvas(1);
    ch = @(y)38 * y / canvas(2);
    font = 'Times New Roman';
    f = figure('Visible', 'off', 'Color', 'w', 'Units', 'centimeters', 'Position', [1, 1, canvas]);
    guard = onCleanup(@()close(f));
    set(f, 'PaperUnits', 'centimeters', 'PaperSize', canvas, 'PaperPosition', [0, 0, canvas], ...
        'PaperPositionMode', 'manual');
    scale = 1.60;
    left = cx([.120, .325, .555, .760]);
    bottom = cy([.700 - 3.3 / 38, .385 - 1.65 / 38, .070]);
    w = cw(.180);
    he = w * canvas(1) / canvas(2);
    pos = zeros(10, 4);
    axes_handles = gobjects(2, 5);
    R = a.R0(:)';
    P = a.severity(:)';
    map = a.colormap_RGB;
    xt = 1:.5:4;
    yt = 0:20:100;

    % Same index-coordinate transform as the existing matrices; no data interpolation.
    xp = 1 + (xt - R(1)) / (R(2) - R(1));
    yp = 1 + (yt - 100 * P(1)) / (100 * (P(2) - P(1)));
    xr = [min(.5, min(xp)), max(10.5, max(xp))];
    yr = [min(.5, min(yp)), max(10.5, max(yp))];

    for h = 1:5
        row = ceil(h / 2);
        group_col = mod(h - 1, 2);

        for ac = 1:2
            k = (h - 1) * 2 + ac;
            column = 2 * group_col + ac;
            ax = axes(f, 'Position', [left(column), bottom(row), w, he]);
            axes_handles(ac, h) = ax;
            pos(k, :) = ax.Position;
            hold(ax, 'on');
            colormap(ax, map);
            clim(ax, [0, 100]);

            for ip = 1:10
                for ir = 1:10
                    value = 100 * a.avoiding_probability(ip, ir, ac, h);
                    patch(ax, ir + [-.5, .5, .5, -.5], ip + [-.5, -.5, .5, .5], value, 'EdgeColor', ...
                        'none', ...
                        'CDataMapping', 'scaled', 'Tag', 'FigS4StoredCell', 'UserData', [ip, ir, ac, h]);
                end
            end
            set(ax, 'XLim', xr, 'YLim', yr, 'YDir', 'normal', 'XTick', xp, 'XTickLabel', compose('%.1f', ...
                xt), ...
                'XTickLabelRotation', 0, 'YTick', yp, 'YTickLabel', compose('%g', yt), 'FontName', font, ...
                    'FontSize', 11 * scale, 'LineWidth', .8, 'TickDir', 'out', 'Box', 'off', 'Layer', 'top');
            text(ax, .5, 1.035, sprintf('%g%% ACS capacity', 100 * a.ACS(ac)), 'Units', 'normalized', ...
                'FontName', ...
                font, 'FontSize', 11 * scale, 'HorizontalAlignment', 'center', 'VerticalAlignment', ...
                    'bottom', 'Clipping', 'off');
        end
    end

    % Explicit scale axes prevent automatic tick relocation at enlarged font sizes.
    cb = axes(f, 'Position', [cx(.555), cy(.145), cw(.385), ch(.022)]);
    imagesc(cb, [0, 100], [0, 1], repmat(linspace(0, 100, 256), 2, 1));
    colormap(cb, map);
    clim(cb, [0, 100]);
    set(cb, 'XLim', [0, 100], 'YLim', [0, 1], 'XTick', 0:20:100, 'YTick', [], 'XAxisLocation', 'bottom', ...
        'XTickLabelRotation', 0, 'FontName', font, 'FontSize', 11 * scale, 'TickDir', 'out', 'LineWidth', ...
            .8, 'Box', ...
        'on', 'Layer', 'top');

    for ac = 1:2
        for h = 1:5
            axes_handles(ac, h).Position = pos((h - 1) * 2 + ac, :);
        end
    end

    for h = 1:5
        row = ceil(h / 2);
        group_col = mod(h - 1, 2);
        x = left(1 + 2 * group_col);
        groupwidth = left(2 + 2 * group_col) + w - x;
        annotation(f, 'textbox', [x - cw(.008), bottom(row) + he + ch(.028), groupwidth + cw(.016), ...
            ch(.026)], ...
            'String', sprintf('%c. %d beds per 100,000 population', 'A' + h - 1, a.capacities(h)), ...
                'FontName', font, ...
            'FontSize', 12 * scale, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
                'VerticalAlignment', 'middle', 'EdgeColor', 'none', 'Interpreter', 'none');
    end
    overlay = axes(f, 'Position', [0, 0, 1, 1], 'Visible', 'off', 'HitTest', 'off');
    text(overlay, cx(.067), cy(.51 - 1.65 / 38), 'Proportion of severe cases (%)', 'Rotation', 90, ...
        'FontName', font, ...
        'FontSize', 14 * scale, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
    text(overlay, cx(.530), cy(.021), 'Basic reproduction number (R_0)', 'FontName', font, 'FontSize', ...
        14 * scale, ...
        'Interpreter', 'tex', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
    text(overlay, cx(.7475), cy(.207), {'Probability of avoiding', 'hospital overload (%)'}, 'FontName', ...
        font, ...
        'FontSize', 13 * scale, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
            'Interpreter', 'none');
    drawnow;
    cells = findall(f, 'Type', 'patch', 'Tag', 'FigS4StoredCell');
    assert(numel(cells) == 1000);

    for j = 1:numel(cells)
        u = cells(j).UserData;
        assert(cells(j).CData == 100 * a.avoiding_probability(u(1), u(2), u(3), u(4)));
    end

    for j = 1:numel(axes_handles)
        assert(isequal(axes_handles(j).CLim, [0, 100]) && isequal(axes_handles(j).XLim, ...
            xr) && isequal(axes_handles(j).YLim, yr) && isequal(colormap(axes_handles(j)), map));
    end
    %% Export after checking all stored cells, colors and equal panel dimensions
    print(f, png, '-dpng', '-r400');
    info = imfinfo(png);

    % MATLAB normalizes axes positions; allow only roundoff at double precision.
    assert(all(abs(pos(:, 3) - w) < 32 * eps) && all(abs(pos(:, 4) - he) < 32 * eps) && all(abs(pos(9, ...
        1:2) - [left(1), bottom(3)]) < 32 * eps));
    render = struct('layout', [4, 4, 2], 'canvas_cm', canvas, 'axes_positions', pos, 'xlim', xr, 'ylim', ...
        yr, ...
        'R0_ticks', xt, 'severity_percent_ticks', yt, 'colormap_RGB', map, 'color_limits', [0, 100], ...
            'PNG_dpi', 400, ...
        'PNG_pixels', [info.Width, info.Height], 'font', font, 'font_scale', scale, 'tick_font_size', ...
            11 * scale, ...
        'group_title_font_size', 12 * scale, 'axis_title_font_size', 14 * scale, ...
            'colorbar_title_font_size', ...
        13 * scale, 'heatmap_side_cm', w * canvas(1), 'heatmap_area_change_vs_preceding_percent', 0, ...
        'vertical_axes_gap', bottom(1) - bottom(2) - he, 'vertical_axes_gap_cm', ...
        (bottom(1) - bottom(2) - he) * canvas(2), 'Y_title_x', cx(.067), 'right_heatmap_margin_cm', ...
        (1 - left(4) - w) * canvas(1), 'outer_canvas_trim_left_top_right_bottom_cm', [1.7, 1.7, 1.3, 0], ...
        'exploratory_banner', false, 'panel_letters', 'ABCDE', 'panel_mapping', ...
        'A/B row1; C/D row2; E row3 left; each group ACS0 left and ACS50 right', 'colorbar_position', ...
            cb.Position, ...
        'same_heatmap_dimensions', true, 'third_row_left_aligned', true, 'overall_title', false, ...
        'grid_values_verified', 1000, 'data_interpolation', false);
end

%% FigS5 rendering
function result = plot_figS5(root, mode, output_folder, data_folder)
    % Display existing data only. combined retains the historical candidate;
    % timestep_only displays the accepted five-step C results without replacing it.
    if nargin < 1
        root = fileparts(fileparts(mfilename('fullpath')));
    end

    if nargin < 2
        mode = 'current';
    end

    if nargin < 3 || isempty(output_folder)
        output_folder = fullfile(root, 'output');
    end

    if nargin < 4
        data_folder = '';
    end

    if ~isfolder(output_folder)
        mkdir(output_folder);
    end
    result = '';

    if strcmp(mode, 'current')
        result = plot_current_sensitivity(root, output_folder);
        return
    end

    if strcmp(mode, 'timestep_only')
        result = plot_figS5C(root, output_folder, data_folder);
        return
    end
    assert(strcmp(mode, 'combined'), 'FCFigure:Mode', 'Use combined or timestep_only.');
    addpath(fullfile(root, 'functions'));
    a = load(fullfile(root, 'working', 'data', 'statistics', 'FigS5_candidate_09_dec_2026', ...
        'FigS5_candidate_plot_data.mat'), 'T');
    T = a.T;
    assert(height(T) == 96);
    steps = [24, 12, 6, 3, 1, 1 / 2, 1 / 6];
    colors = fc_figure_support('fc_pathogen_colors');
    labels = {'H1N1pdm09 (57 beds)', 'Ebola (57 beds)', 'SARS-CoV-2 (736 beds)', 'SARS-CoV-1 (140 beds)'};
    f = figure('Visible', 'off', 'Color', 'w', 'Units', 'centimeters', 'Position', [1, 1, 40, 30]);
    guard = onCleanup(@()close(f));

    % Equal-sized 2-by-2 slots; lower-right slot contains only the shared legend.
    pos = [.10, .60, .39, .29; .58, .60, .39, .29; .10, .15, .39, .29];
    ymax = 10 * ceil((max(T.CI_upper_pp) + 2) / 10);
    ymin = min(0, 10 * floor(min(T.CI_lower_pp) / 10));
    titles = {'A. Initial number of exposed individuals', 'B. Population size', 'C. Simulation time step'};

    for panel = 1:3
        ax = axes(f, 'Position', pos(panel, :));
        hold(ax, 'on');
        h = gobjects(1, 4);

        for v = 1:4
            z = T(T.Panel == string(char('A' + panel - 1)) & T.Pathogen_index == v, :);

            if panel == 3
                z = z(ismember(z.X_value, steps), :);
                assert(height(z) == 7);
            end
            [x, ii] = sort(z.X_value);
            z = z(ii, :);
            h(v) = errorbar(ax, x, z.Reduction_pp, z.Reduction_pp - z.CI_lower_pp, ...
                z.CI_upper_pp - z.Reduction_pp, ...
                '-o', 'Color', colors(v, :), 'LineWidth', 1.9, 'MarkerSize', 5.5, 'MarkerFaceColor', ...
                    colors(v, :), ...
                'CapSize', 5);
        end
        set(ax, 'FontName', 'Times New Roman', 'FontSize', 17, 'LineWidth', 1.1, 'Box', 'off', 'TickDir', ...
            'out', ...
            'YLim', [ymin, ymax], 'YTick', ymin:10:ymax, 'YGrid', 'on', 'GridAlpha', .13, 'XGrid', 'off', ...
            'XMinorTick', 'off');
        title(ax, titles{panel}, 'FontSize', 20, 'FontWeight', 'bold', 'HorizontalAlignment', 'left', ...
            'Units', 'normalized', 'Position', [0, 1.085, 0]);

        if panel == 1
            set(ax, 'XScale', 'log');
            xticks(ax, [5, 20, 40]);
            xticklabels(ax, {'5', '20', '40'});
            xlim(ax, [5 / 1.15, 40 * 1.15]);
            xlabel(ax, {'Initial exposed individuals', '(log scale)'}, 'FontSize', 19);
            xline(ax, 20, '--', 'Color', [.55, .55, .55], 'LineWidth', 1.3, 'HandleVisibility', 'off');
        elseif panel == 2
            set(ax, 'XScale', 'log');
            xticks(ax, [50000, 100000, 200000]);
            xticklabels(ax, {'50,000', '100,000', '200,000'});
            xlim(ax, [50000 / 1.12, 200000 * 1.12]);
            xlabel(ax, {'Population size', '(log scale)'}, 'FontSize', 19);
            xline(ax, 100000, '--', 'Color', [.55, .55, .55], 'LineWidth', 1.3, 'HandleVisibility', 'off');
        else
            set(ax, 'XScale', 'log', 'XDir', 'reverse', 'XLim', [1 / 6 / 1.08, 24 * 1.08]);
            xticks(ax, fliplr(steps));
            ticks = {'24 h', '12 h', '6 h', '3 h', '1 h', '30 min', '10 min'};
            xticklabels(ax, fliplr(ticks));
            xtickangle(ax, 55);
            xlabel(ax, 'Simulation time step (log scale)', 'FontSize', 19);
            xline(ax, 1, '--', 'Color', [.55, .55, .55], 'LineWidth', 1.3, 'HandleVisibility', 'off');
        end

        % Log-scale initialization can restore automatic minor ticks. Disable them
        % after configuring the scale, so only actual sampled X positions are marked.
        set(ax, 'XMinorTick', 'off', 'YMinorTick', 'off');
        ax.XAxis.MinorTickValues = [];

        if panel ~= 2
            ylabel(ax, {'Reduction in overload probability', '(percentage points)'}, 'FontSize', 19);
        end

        if panel == 3
            lg = legend(ax, h, labels, 'NumColumns', 1, 'Box', 'off', 'FontName', 'Times New Roman', ...
                'FontSize', 17);
            lg.Units = 'normalized';
            lg.Position = [.60, .195, .36, .20];
        end
    end
    png = fullfile(output_folder, 'FigS5_Sensitivity_analysis.png');

    % Update this candidate as explicitly requested.
    exportgraphics(f, png, 'Resolution', 400, 'BackgroundColor', 'white', 'Padding', 24);
    fprintf( ...
        'FIGS5_V2_PASS: A/B unchanged; 28 saved C contrasts at 7 actual time points; no CI recalculation. %s\n', ...
        png);
end

% Render the saved five-step validation
function png = plot_figS5C(root, output_folder, data_folder)
    % Preview from saved five-step results only; no statistics recomputation.
    if nargin == 0
        root = fileparts(fileparts(mfilename('fullpath')));
    end
    folder = fullfile(root, 'working', 'data', 'timestep_validation', 'FigS5C_five_steps_20261210', ...
        'summary_export');

    if isempty(data_folder)
        data_folder = folder;
    end

    if ~isfolder(data_folder)
        mkdir(data_folder);
    end
    accept = jsondecode(fileread(fullfile(folder, 'results', 'acceptance.json')));
    assert(strcmp(accept.status, 'PASS') && accept.simulations == 400000 && accept.all_hashes_checked);
    manifest = jsondecode(fileread(fullfile(folder, 'transfer_manifest.json')));
    addpath(fullfile(root, 'functions'));

    for j = 1:numel(manifest)
        assert(strcmp(fc_project_files('fc_final_digest', fullfile(folder, manifest(j).relative)), ...
            manifest(j).sha256));
    end
    steps = [1 1 / 2 1 / 4 1 / 8 1 / 24];
    beds = [57 57 736 140];
    [colors, names] = fc_figure_support('fc_pathogen_colors');
    Pathogen = strings(20, 1);
    Step_days = zeros(20, 1);
    Beds = Step_days;
    Estimate_pp = Step_days;
    Lower_pp = Step_days;
    Upper_pp = Step_days;
    Baseline_probability = Step_days;
    ACS50_probability = Step_days;

    for k = 1:20
        a = jsondecode(fileread(fullfile(folder, 'results', sprintf('scenario_pair_%02d.json', k))));
        v = a.task.pathogen_index;
        assert(a.stats.N == 10000 && a.task.beds == beds(v));
        assert(contains(a.stats.method, 'Newcombe paired method 10'));
        assert(abs(a.stats.estimate - (a.baseline_probability - a.intervention_probability)) < 8 * eps);
        Pathogen(k) = names(v);
        Step_days(k) = a.task.dt_hours / 24;
        Beds(k) = a.task.beds;
        Estimate_pp(k) = 100 * a.stats.estimate;
        Lower_pp(k) = 100 * a.stats.ci(1);
        Upper_pp(k) = 100 * a.stats.ci(2);
        Baseline_probability(k) = a.baseline_probability;
        ACS50_probability(k) = a.intervention_probability;
    end
    T = table(Pathogen, Step_days, Beds, Estimate_pp, Lower_pp, Upper_pp, Baseline_probability, ...
        ACS50_probability);
    assert(all(Lower_pp <= Estimate_pp & Upper_pp >= Estimate_pp));
    f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [1 1 27 20]);
    guard = onCleanup(@()close(f));
    ax = axes(f, 'Position', [.13 .28 .82 .61]);
    hold(ax, 'on');
    h = gobjects(4, 1);

    for v = 1:4
        z = T(T.Pathogen == names(v), :);
        assert(height(z) == 5 && isequal(sort(z.Step_days)', sort(steps)));
        [~, ix] = ismember(steps, z.Step_days);
        z = z(ix, :);
        h(v) = errorbar(ax, z.Step_days, z.Estimate_pp, z.Estimate_pp - z.Lower_pp, ...
            z.Upper_pp - z.Estimate_pp, ...
            '-o', 'Color', colors(v, :), 'MarkerFaceColor', colors(v, :), 'MarkerSize', 7, 'LineWidth', 2, ...
                'CapSize', 7);
    end
    set(ax, 'FontName', 'Times New Roman', 'FontSize', 16, 'LineWidth', 1.1, 'Box', 'off', 'TickDir', ...
        'out', 'XScale', 'log', 'XDir', 'reverse', 'XLim', [.85 / 24 28 / 24], 'XTick', ...
            [1 / 24 1 / 8 1 / 4 1 / 2 1], ...
        'XTickLabel', {'1/24', '1/8', '1/4', '1/2', '1'}, 'YLim', [0 70], 'YTick', 0:10:70, ...
        'YGrid', 'on', 'GridAlpha', .14, 'XGrid', 'off', 'XMinorTick', 'off', 'YMinorTick', 'off');
    ax.XAxis.MinorTickValues = [];
    xline(ax, 1 / 4, '--', 'Color', [.55 .55 .55], 'LineWidth', 1.3, 'HandleVisibility', 'off');
    title(ax, 'C. Simulation time step', 'FontSize', 21, 'FontWeight', 'bold', 'HorizontalAlignment', ...
        'left', 'Units', 'normalized', 'Position', [0 1.06 0]);
    xlabel(ax, 'Simulation time step (days; log scale)', 'FontSize', 18);
    ylabel(ax, {'Reduction in overload probability', '(percentage points)'}, 'FontSize', 18);
    labels = cell(4, 1);

    for v = 1:4
        labels{v} = sprintf('%s (%d beds)', names(v), beds(v));
    end
    lg = legend(ax, h, labels, 'NumColumns', 2, 'Box', 'off', 'FontName', 'Times New Roman', 'FontSize', 14);
    lg.Units = 'normalized';
    lg.Position = [.12 .045 .83 .105];
    png = fullfile(output_folder, 'FigS5C_Time_step_sensitivity.png');

    % Authorized display-only update; previous image preserved in archive/.
    exportgraphics(f, png, 'Resolution', 450, 'BackgroundColor', 'white', 'Padding', 16);
    source = struct('occupancy', 'Beta(14.6364,5.8474)', 'samples', 10000, 'days', 100, ...
        'interval', 'Saved paired Newcombe method 10, 95% Monte Carlo CI', 'model', ...
            'Current step-start cohort core', ...
        'parameter_redraws', 0, 'model_runs', 0, 'CI_recomputed', false);
    save(fullfile(data_folder, 'FigS5C_plot_data.mat'), 'T', 'source', '-v7.3');
    fprintf('FIGS5C_PREVIEW_PASS: %s\n', png);
    disp(T(:, 1:6));
end

% Render the current publication panels
function png = plot_current_sensitivity(root, output_folder)
    % Present accepted current-model A/B/C estimates with matched binary CIs.
    %% Read the accepted 60 saved estimates and confidence intervals
    a = load(fullfile(root, 'output/FC_model_final_results.mat'), 'statistics', 'package_metadata');
    assert(strcmp(a.package_metadata.release_status, 'COMPLETE_REQUESTED_RESULT_MODULES'));
    assert(isfield(a.statistics, 'sensitivity_display'), ...
        'Update the publication panel mapping before plotting.');
    T = a.statistics.sensitivity_display;
    assert(height(T) == 60 && a.statistics.final_reference_check.PASS);
    [colors, names] = fc_figure_support('fc_pathogen_colors');
    font = 'Times New Roman';
    canvas = [40 29.5];
    f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [1 1 canvas]);
    guard = onCleanup(@()close(f));

    % Identical physical plot boxes; retain all data ranges while tightening gaps.
    positions_cm = [2.6 16.95 17.7 10.55; 21.5 16.95 17.7 10.55; 2.6 2.4 17.7 10.55];
    positions = positions_cm ./ [canvas canvas];

    % Retain the established ranges for each scientific variable after A/B swap.
    reference_fraction = .46;
    a_lower = .0043;
    a_upper = a_lower * (.02 / a_lower)^(1 / reference_fraction);
    c_lower = (1 / 24) / 1.12;
    c_upper = exp((log(.25) - reference_fraction * log(c_lower)) / (1 - reference_fraction));
    ymin = 0;
    ymax = 80;
    titles = {'A. Impact of population size', 'B. Impact of initial exposed proportion', ...
        'C. Impact of simulation time step'};
    axes_handles = gobjects(3, 1);
    reference_lines = gobjects(3, 1);
    reference_values = [1e5 .02 .25];

    %% Draw the three panels with unchanged log axes and reference settings
    for panel = 1:3
        ax = axes(f, 'Position', positions(panel, :));
        axes_handles(panel) = ax;
        hold(ax, 'on');

        for v = 1:4
            q = T(T.Panel == string(char('A' + panel - 1)) & T.Pathogen_index == v, :);
            assert(height(q) == 5);
            [x, i] = sort(q.X_value);
            q = q(i, :);

            if panel == 2
                assert(all(q.Population == 100000) && all(abs(x - 100 * q.Initial_exposed ./ ...
                    q.Population) < 1e-14));
            end
            errorbar(ax, x, q.Reduction_pp, q.Reduction_pp - q.CI_lower_pp, ...
                q.CI_upper_pp - q.Reduction_pp, '-o', ...
                'Color', colors(v, :), 'MarkerFaceColor', colors(v, :), 'MarkerSize', 6.5, 'LineWidth', ...
                    2.1, ...
                'CapSize', 6);
        end
        set(ax, 'FontName', font, 'FontSize', 20.5, 'LineWidth', 1.15, 'Box', 'off', 'TickDir', 'out', ...
            'YLim', [ymin ymax], 'YTick', ymin:10:ymax, 'YGrid', 'on', 'GridAlpha', .13, 'XScale', 'log');
        ax.TickLength = [.006 .006];

        if isprop(ax.YAxis, 'TickLabelGapOffset')
            ax.YAxis.TickLabelGapOffset = -1.5;
        end
        title(ax, titles{panel}, 'FontName', font, 'FontSize', 23, 'FontWeight', 'bold', ...
            'HorizontalAlignment', ...
            'left', 'Units', 'normalized', 'Position', [0 1 + .68 / positions_cm(panel, 4) 0]);

        if panel == 2
            x = [.005 .01 .02 .05 .1];
            xticks(ax, x);
            xticklabels(ax, {'0.005', '0.01', '0.02', '0.05', '0.1'});
            xlim(ax, [a_lower a_upper]);
            xlabel(ax, 'Initial exposed proportion (%; log scale)', 'FontSize', 22);
            reference = .02;
        elseif panel == 1
            x = [1e4 3e4 1e5 3e5 1e6];
            xticks(ax, x);
            xticklabels(ax, {'10,000', '30,000', '100,000', '300,000', '1,000,000'});
            xlim(ax, [8000 1.32e6]);
            xlabel(ax, 'Population size (log scale)', 'FontSize', 22);
            reference = 1e5;
        else
            x = [1 / 24 1 / 8 1 / 4 1 / 2 1];
            xticks(ax, x);
            xticklabels(ax, {'1/24', '1/8', '1/4', '1/2', '1'});
            set(ax, 'XDir', 'reverse', 'XLim', [c_lower c_upper]);
            xlabel(ax, 'Simulation time step (days; log scale)', 'FontSize', 22);
            reference = .25;
        end
        reference_lines(panel) = xline(ax, reference, '--', 'Color', [.55 .55 .55], 'LineWidth', 1.3, ...
            'HandleVisibility', 'off');
        set(ax, 'XMinorTick', 'off', 'YMinorTick', 'off');
        ax.XAxis.MinorTickValues = [];
        ax.XTickLabelRotation = 0;
        ax.XLabel.Rotation = 0;

        if panel == 2
            ax.YTickLabel = [];
        end
    end

    % One figure-level vertical label for all three matched probability axes.
    overlay = axes(f, 'Position', [0 0 1 1], 'Visible', 'off', 'XLim', [0 1], 'YLim', [0 1]);
    text(overlay, .72 / canvas(1), mean([positions_cm(3, 2), sum(positions_cm(1, ...
        [2 4]))]) / canvas(2), ...
        'Reduction in overload probability (percentage points)', ...
        'Rotation', 90, 'FontName', font, 'FontSize', 23, 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'middle');

    %% Position the shared legend using the retained measured line spacing
    % Use line-only legend keys, never errorbar objects as legend tokens.
    W = positions_cm(3, 3);
    H = 10.55;
    legend_center_y = positions_cm(3, 2) + positions_cm(3, 4) / 2;
    legend_cm = [positions_cm(2, 1), legend_center_y - H / 2, W, H];
    legend_position = legend_cm ./ [canvas canvas];
    lg = axes(f, 'Position', legend_position, 'Visible', 'off', 'XLim', [0 W], 'YLim', [0 H]);
    hold(lg, 'on');
    head = text(lg, 0, 0, 'Representative PHEIC-level pathogens', 'FontName', font, 'FontSize', 22, ...
        'FontWeight', 'bold', 'VerticalAlignment', 'bottom', 'Interpreter', 'none');
    classes = {'Low transmissibility, low severity', 'Low transmissibility, high severity', ...
        'High transmissibility, low severity', 'High transmissibility, high severity'};
    entries = gobjects(4, 1);
    beds = [57 57 736 140];

    for v = 1:4
        entries(v) = text(lg, 0, 0, {classes{v}, sprintf('(%s; %d beds/100,000 population)', ...
            char(names(v)), ...
            beds(v))}, ...
            'FontName', font, 'FontSize', 20.5, 'VerticalAlignment', 'bottom', 'Interpreter', 'none');
    end
    drawnow;
    he = head.Extent;
    ee = vertcat(entries.Extent);
    header_gap = .45;
    group_gap = .65;
    token_width = .95;
    token_gap = .35;
    block_h = he(4) + header_gap + sum(ee(:, 4)) + 3 * group_gap;
    block_w = max([he(3); token_width + token_gap + ee(:, 3)]);
    assert(block_h < H - .1 && block_w < W - .2, 'FigS5 legend exceeds available space.');
    left = (W - block_w) / 2;
    cursor = (H + block_h) / 2;
    head.Position = [left, head.Position(2) + cursor - (he(2) + he(4)), 0];
    cursor = cursor - he(4) - header_gap;

    for v = 1:4
        entries(v).Position = [left + token_width + token_gap, entries(v).Position(2) + cursor - (ee(v, ...
            2) + ee(v, ...
            4)), 0];
        y = cursor - ee(v, 4) / 2;
        plot(lg, left + [0 token_width], [y y], '-', 'Color', colors(v, :), 'LineWidth', 2.6);
        cursor = cursor - ee(v, 4);

        if v < 4
            cursor = cursor - group_gap;
        end
    end
    drawnow;
    all_text = [head; entries];
    boxes = vertcat(all_text.Extent);
    assert(all(boxes(:, 1) >= 0 & boxes(:, 2) >= 0 & boxes(:, 1) + boxes(:, 3) <= W & boxes(:, ...
        2) + boxes(:, 4) <= H));
    assert(abs(mean([max(boxes(:, 2) + boxes(:, 4)), min(boxes(:, 2))]) - H / 2) < 1e-8, ...
        'Legend text is not vertically centered.');
    assert(max(abs(positions_cm(:, 3:4) - positions_cm(1, 3:4)), [], 'all') < 1e-12);
    assert(abs(legend_cm(2) + H / 2 - legend_center_y) < 1e-12);
    fprintf( ...
        'FIGS5_LEGEND: classification plus reference pathogen and capacity; measured block %.3f x %.3f cm.\n', ...
        block_w, block_h);
    assert(all(arrayfun(@(ax)ax.XTickLabelRotation == 0 && ax.XLabel.Rotation == 0, axes_handles)));
    assert(isempty(findall(f, 'Type', 'legend')), 'Legend must use line-only keys.');
    for k = 1:3
        assert(reference_lines(k).Value == reference_values(k));
    end
    fprintf( ...
        'FIGS5_LAYOUT: A/B source swap [2 1 3]; true references=%s; original variable-specific ranges retained.\n', ...
        mat2str(reference_values));
    fprintf( ...
        'FIGS5_SIZE: canvas %.1f cm high; column gap=%.2f cm; row gap=%.2f cm; equal %.2f x %.2f cm panels.\n', ...
        canvas(2), positions_cm(2, 1) - sum(positions_cm(1, [1 3])), positions_cm(1, ...
            2) - sum(positions_cm(3, ...
        [2 4])), positions_cm(1, 3), positions_cm(1, 4));
    fprintf( ...
        'FIGS5_LAYOUT: shared Y title; single-line horizontal X labels; line-only legend; all 60 saved estimates and CIs unchanged.\n');
    %% Export the existing PNG format, resolution and padding
    png = fullfile(output_folder, 'FigS5_Sensitivity_analysis.png');
    exportgraphics(f, png, 'Resolution', 400, 'BackgroundColor', 'white', 'Padding', 12);
end

%% Shared figure data and layout helpers
function varargout = fc_figure_support(action, varargin)
    % Shared figure data, colors and reusable layouts. No model execution.
    % Scientific data and existing interval estimates are read without resampling.
    switch char(action)
        case 'fc_check_destination'
            [varargout{1:nargout}] = fc_check_destination(varargin{:});
        case 'fc_final_fig5_grids'
            [varargout{1:nargout}] = fc_final_fig5_grids(varargin{:});
        case 'fc_final_source_table'
            [varargout{1:nargout}] = fc_final_source_table(varargin{:});
        case 'fc_final_table'
            [varargout{1:nargout}] = fc_final_table(varargin{:});
        case 'fc_pathogen_colors'
            [varargout{1:nargout}] = fc_pathogen_colors(varargin{:});
        case 'up_plot_group'
            [varargout{1:nargout}] = up_plot_group(varargin{:});
        case 'plot_acs_capacity_facets'
            [varargout{1:nargout}] = plot_acs_capacity_facets(varargin{:});
        case 'fc_final_reference_axes'
            [varargout{1:nargout}] = fc_final_reference_axes(varargin{:});
        case 'fc_endpoint_probability_label'
            [varargout{1:nargout}] = fc_endpoint_probability_label(varargin{:});
        otherwise
            error('FCFigure:Action', 'Unknown figure-support action.');
    end
end

function fc_check_destination(destination, mat_file, check_all)
    % Figure updates overwrite unique formal PNGs; scientific data are read-only.
    validateattributes(destination, {'char', 'string'}, {'nonempty'});
    assert(isfile(mat_file), 'The accepted master MAT is required.');

    if ~isfolder(destination)
        mkdir(destination);
    end

    if check_all
        fc_final_table(mat_file, 'Figure_Manifest');
    end
end

% Read saved result grids and tables
function a = fc_final_fig5_grids(mat_file, capacities)
    % Default preserves the existing two-capacity supplementary figure interfaces.
    if nargin < 2
        capacities = [283, 736];
    end
    assert(isrow(capacities) && numel(unique(capacities)) == numel(capacities));
    B = fc_final_table(mat_file, 'Fig5_Reduction');
    T = fc_final_table(mat_file, 'Fig5_Probability');
    a.R = unique(B.basic_reproduction_number);
    a.P = unique(B.severe_case_proportion);
    a.H = capacities;
    assert(numel(a.R) == 10 && numel(a.P) == 10 && all(ismember(capacities, ...
        unique(B.hospital_beds_per_100k))));

    for j = 1:numel(capacities)
        h = a.H(j);
        q = B(B.hospital_beds_per_100k == h, :);
        g = struct('beds', h, 'reduction', nan(10), 'lower', nan(10), 'upper', nan(10), 'probability', ...
            nan(10, 10, 2));
        assert(height(q) == 100 && sum(T.hospital_beds_per_100k == h) == 200);

        for k = 1:height(q)
            ir = find(a.R == q.basic_reproduction_number(k));
            ip = find(a.P == q.severe_case_proportion(k));
            g.reduction(ip, ir) = q.reduction_pp(k);
            g.lower(ip, ir) = q.lower_pp(k);
            g.upper(ip, ir) = q.upper_pp(k);
        end

        for k = 1:height(T)
            if T.hospital_beds_per_100k(k) ~= h
                continue
            end
            ir = find(a.R == T.basic_reproduction_number(k));
            ip = find(a.P == T.severe_case_proportion(k));
            g.probability(ip, ir, 1 + round(2 * T.acs_capacity_proportion(k))) = 100 * ...
                T.overload_probability(k);
        end
        assert(all(isfinite(g.reduction), 'all') && all(isfinite(g.probability), 'all'));
        a.grids(j) = g;
    end
end

function T = fc_final_source_table(mat_file, kind, varargin)
    % In-memory compatibility layer for the existing graphics, sourced only from MAT.
    switch kind
        case 'baseline_summary'
            T = fc_final_table(mat_file, 'Fig3A');
        case 'representative_summary'
            T = fc_final_table(mat_file, 'Fig4_Overload');
        case 'representative_benefits'
            T = fc_final_table(mat_file, 'Fig4_Overload');
            T = T(T.acs_capacity_proportion > 0, :);
            T.reduction_pp = T.overload_reduction_pp;
            T.lower_pp = T.overload_reduction_mc_ci_lower_pp;
            T.upper_pp = T.overload_reduction_mc_ci_upper_pp;

            if ismember('overload_reduction_mc_se_pp', T.Properties.VariableNames)
                T.mcse_pp = T.overload_reduction_mc_se_pp;
            end
            T.baseline_id = T.baseline_condition_id;
        case 'group_contributions'
            T = fc_final_table(mat_file, 'Fig3_Contributions');
            T = T(T.hospital_beds_per_100k == varargin{1}, :);
        case 'group_overall'
            T = fc_final_table(mat_file, 'Fig3_Contributions');
            T = T(T.hospital_beds_per_100k == varargin{1} & T.from_step == 0, :);
            T.initial_probability_percent = T.overall_initial_probability_percent;
            T.final_probability_percent = T.overall_final_probability_percent;
        case 'initialization_summary'
            A = fc_final_table(mat_file, 'Sensitivity_Initial');
            B = fc_final_table(mat_file, 'Sensitivity_Population');
            T = [A; B];
            [~, i] = unique(T.condition_id, 'stable');
            T = T(i, :);
        case 'initialization_benefits'
            T = fc_final_source_table(mat_file, 'initialization_summary');
            T = T(T.acs_ratio > 0, :);
            T.reduction_pp = T.overload_reduction_pp;
            T.lower_pp = T.overload_reduction_mc_ci_lower_pp;
            T.upper_pp = T.overload_reduction_mc_ci_upper_pp;
        case 'final_fig3bc_daily'
            A = fc_final_table(mat_file, 'Infection_Trajectories');
            B = fc_final_table(mat_file, 'Occupancy_Trajectories');
            assert(isequal(A.condition_id, B.condition_id) && isequal(A.day, B.day));
            T = table(A.condition_id, A.day, A.mean_cumulative_infections, ...
                B.mean_fraction_available_beds_occupied, ...
                A.daily_new_care_demand, A.daily_first_facility_admissions, ...
                'VariableNames', {'condition_id', 'day', 'cumulative_infections', ...
                    'fraction_available_beds_occupied', ...
                    'daily_new_care_demand', 'daily_first_facility_admissions'});
        case 'timestep_summary'
            T = fc_final_table(mat_file, 'Timestep_Validation');
        case 'timestep_benefits'
            A = fc_final_table(mat_file, 'Timestep_Validation');
            A = A(A.acs_capacity_proportion == 0, :);
            T = table(A.step_hours, A.combo, A.paired_reduction_probability, ...
                A.paired_reduction_mc_ci_lower, ...
                A.paired_reduction_mc_ci_upper, ...
                'VariableNames', {'step_hours', 'combo', 'absolute_reduction', 'reduction_lower', ...
                    'reduction_upper'});
        case 'timestep_daily'
            T = fc_final_table(mat_file, 'Timestep_Trajectories');
        otherwise
            error('Unknown canonical source %s', kind);
    end
    new = {'hospital_beds_per_100k', 'acs_capacity_proportion', 'population_size', 'n_simulations', ...
        'overload_mc_ci_lower', 'overload_mc_ci_upper', 'overload_mc_se', ...
            'cumulative_infections_ui_lower', 'cumulative_infections_ui_upper'};
    old = {'hospital_beds', 'acs_ratio', 'population', 'N', 'overload_lower', 'overload_upper', ...
        'overload_mcse', 'infections_ui_lower', 'infections_ui_upper'};

    for j = 1:numel(new)
        if ismember(new{j}, T.Properties.VariableNames) && ~ismember(old{j}, T.Properties.VariableNames)
            ix = find(strcmp(T.Properties.VariableNames, new{j}));
            T.Properties.VariableNames{ix} = old{j};
        end
    end

    % Numerical-validation graphics use the original hospital_beds_per_100k column.
    if startsWith(kind, 'timestep_') && ismember('hospital_beds', T.Properties.VariableNames)
        T.hospital_beds_per_100k = T.hospital_beds;
    end

    if ismember('pathogen', T.Properties.VariableNames)
        T.pathogen(T.pathogen == "H1N1pdm09") = "Flu";
    end
end

function T = fc_final_table(mat_file, sheet_name)
    % Read a canonical, Excel-identical summary/plot table. No raw arrays are loaded.
    persistent cached_file cached_stamp cached
    v = dir(mat_file);
    assert(isscalar(v), 'Master MAT does not exist.');
    stamp = [v.bytes, v.datenum];

    if isempty(cached) || ~strcmp(cached_file, mat_file) || ~isequal(cached_stamp, stamp)
        info = whos('-file', mat_file);

        if ismember('plotting_data', {info.name})
            a = load(mat_file, 'plotting_data');
            cached = a.plotting_data;
        elseif ismember('statistics', {info.name})
            a = load(mat_file, 'statistics', 'package_metadata');
            assert(a.package_metadata.CI_processed, 'Accepted local confidence intervals are required.');
            cached = current_release_plot_tables(a.statistics);
        else
            error('FCFigure:MissingStatistics', ...
                'No accepted plotting tables or current statistics in this MAT.');
        end
        cached_file = mat_file;
        cached_stamp = stamp;
    end
    assert(isfield(cached.tables, sheet_name), 'Unknown table: %s', sheet_name);
    T = cached.tables.(sheet_name);

    if strcmp(sheet_name, 'Figure_Manifest')
        T.figure_file(T.figure_file == "Supp_Parameter_substitution.png") = ...
            "FigS2_Parameter_substitution.png";
        T.figure_file(T.figure_file == "Supp_ACS_avoiding_overload.png") = "FigS3_ACS_avoiding_overload.png";
    end
end

function data = current_release_plot_tables(s)
    % Presentation aliases only: every probability and CI comes from saved results.
    T = s.representative_summary;
    B = s.representative_benefits;
    C = s.substitution_contributions;
    A = s.substitution_chain;
    sets = {T, B, C, A};

    for j = 1:4
        q = sets{j};

        for k = 1:width(q)
            if iscell(q.(k)) && all(cellfun(@ischar, q.(k)))
                q.(k) = string(q.(k));
            end
        end
        sets{j} = q;
    end
    T = sets{1};
    B = sets{2};
    C = sets{3};
    A = sets{4};
    T.hospital_beds_per_100k = T.hospital_beds;
    T.acs_capacity_proportion = T.acs_ratio;
    T.n_simulations = T.N;
    T.population_size = repmat(100000, height(T), 1);
    T.initial_exposed = repmat(20, height(T), 1);
    T.baseline_condition_id = strings(height(T), 1);
    T.overload_reduction_pp = zeros(height(T), 1);
    T.overload_reduction_mc_ci_lower_pp = zeros(height(T), 1);
    T.overload_reduction_mc_ci_upper_pp = zeros(height(T), 1);

    for j = 1:height(T)
        b = T(T.pathogen == T.pathogen(j) & T.hospital_beds == T.hospital_beds(j) & T.acs_ratio == 0, :);
        assert(height(b) == 1);
        T.baseline_condition_id(j) = b.condition_id;

        if T.acs_ratio(j) > 0
            z = B(B.condition_id == T.condition_id(j), :);
            assert(height(z) == 1);
            T.overload_reduction_pp(j) = z.reduction_pp;
            T.overload_reduction_mc_ci_lower_pp(j) = z.lower_pp;
            T.overload_reduction_mc_ci_upper_pp(j) = z.upper_pp;
            assert(abs(T.overload_reduction_pp(j) - 100 * (b.overload_probability - ...
                T.overload_probability(j))) < ...
                1e-10);
        end
    end
    C.initial_probability_percent = nan(height(C), 1);
    C.final_probability_percent = nan(height(C), 1);
    C.overall_initial_probability_percent = nan(height(C), 1);
    C.overall_final_probability_percent = nan(height(C), 1);

    for j = 1:height(C)
        chain = A(A.hospital_beds_per_100k == C.hospital_beds_per_100k(j) & A.comparison == ...
            C.comparison(j), :);
        b = chain(chain.step == 0, :);
        e = chain(chain.step == 3, :);
        from = chain(chain.condition_id == C.from_condition(j), :);
        to = chain(chain.condition_id == C.to_condition(j), :);
        assert(height(b) == 1 && height(e) == 1 && height(from) == 1 && height(to) == 1);
        C.initial_probability_percent(j) = from.probability_percent;
        C.final_probability_percent(j) = to.probability_percent;
        C.overall_initial_probability_percent(j) = b.probability_percent;
        C.overall_final_probability_percent(j) = e.probability_percent;
        assert(abs(C.change_pp(j) - (to.probability_percent - from.probability_percent)) < 1e-10);
    end
    data = struct;
    data.tables.Fig3A = T(T.acs_ratio == 0, :);
    data.tables.Fig4_Overload = T;
    data.tables.Fig3B = A;
    data.tables.Fig3_Contributions = C;

    if isfield(s, 'fig5_probability')
        data.tables.Fig5_Probability = s.fig5_probability;
        data.tables.Fig5_Reduction = s.fig5_reduction;
    end

    if isfield(s, 'sensitivity')
        data.tables.FigS5 = s.sensitivity;
    end
end

% Shared reference-pathogen colors
function [colors, names] = fc_pathogen_colors()
    % Canonical RGB values shared by Fig 3 and Fig 4, in formal pathogen order.
    names = ["H1N1pdm09", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
    colors = [.929, .694, .125; .494, .184, .556; 0, .447, .741; .85, .325, .098];
end

% Draw representative and substitution panels
function up_plot_group(mat_file, root, mode)
    % Local graphics from accepted full-sample statistics. Three category NET changes.
    font = 'Times New Roman';
    C = [81, 134, 178; 198, 117, 56; 57, 143, 128] / 255;

    if strcmp(mode, 'main')
        heading_size = 19.9962;
        axis_label_size = 17.6176;
        tick_size = 16.696064;
        legend_size = 16.696064;
        old = fc_final_reference_axes(mat_file);
        cl0 = onCleanup(@()close(old));

        % Shorter canvas; compensate bar height in draw_main, never resize the PNG.
        height_scale = .89 * .93; % Selected compact height.
        main_height = 21 * (8.7 - .3) / (8.05 - .3) * height_scale;
        legend_row_cm = .80 * 1.15;
        panel_gap = .115 * .85;
        plot_width = .982 - .060 - panel_gap;
        width_a = plot_width * (.372 / .807);
        width_b = plot_width - width_a;
        pos_a = [.060, .12, width_a, .75];
        pos_b = [.060 + width_a + panel_gap, .12, width_b, .75];
        f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [2, 2, 44, ...
            main_height]);
        cl = onCleanup(@()close(f));
        a = copyobj(findobj(old, 'Tag', 'PanelA'), f);
        panel_a = a;
        a.Position = pos_a;
        hold(a, 'on');
        set(a, 'FontName', font, 'FontSize', tick_size, 'FontWeight', 'normal');
        ylabel(a, 'Overload probability (%)', 'FontName', font, 'FontSize', axis_label_size, 'FontWeight', ...
            'normal');
        xlabel(a, 'Traditional hospital capacity (beds/100,000 population)', 'FontName', font, 'FontSize', ...
            axis_label_size, 'FontWeight', 'normal');
        title(a, 'A. Hospital overload probability', 'FontName', font, 'FontSize', heading_size, ...
            'FontWeight', 'bold');
        a.Title.Units = 'normalized';
        a.Title.Position = [0, 1.075, 0];
        a.Title.HorizontalAlignment = 'left';

        % Highlight the measured 57-bed slice without changing any plotted values.
        % 1.7 times the previous width, centered at 57 and well clear of 140.
        limits = a.YLim;
        band = patch(a, [26.06, 87.94, 87.94, 26.06], [limits(1), limits(1), limits(2), limits(2)], ...
            [.76, .76, .76], 'FaceAlpha', .16, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        uistack(band, 'bottom');
        points = findall(a, 'Type', 'errorbar');

        for j = 1:numel(points)
            ix = find(points(j).XData == 57);
            assert(isscalar(ix));
            errorbar(a, 57, points(j).YData(ix), points(j).YNegativeDelta(ix), ...
                points(j).YPositiveDelta(ix), ...
                'o', 'Color', points(j).Color, 'MarkerSize', 6, 'CapSize', 8, ...
                'MarkerFaceColor', 'white', 'LineWidth', points(j).LineWidth, 'HandleVisibility', 'off');
        end
        pc = fc_pathogen_colors();
        n = ["Low transmissibility, low severity (H1N1pdm09)", ...
            "Low transmissibility, high severity (Ebola)", ...
            "High transmissibility, low severity (SARS-CoV-2)", ...
                "High transmissibility, high severity (SARS-CoV-1)"];
        draw_a_legend(a, n, pc, font, legend_size, legend_row_cm);
        a = axes(f, 'Position', pos_b);
        draw_main(a, mat_file, 57, C, font, height_scale, legend_row_cm);
        set(a, 'FontName', font, 'FontSize', tick_size, 'FontWeight', 'normal');
        xlabel(a, 'Overload probability (%)', 'FontName', font, 'FontSize', axis_label_size, 'FontWeight', ...
            'normal');
        title(a, 'B. Influence of pathogen characteristics', 'FontName', font, 'FontSize', heading_size, ...
            'FontWeight', 'bold');
        a.Title.Units = 'normalized';
        a.Title.Position = [0, 1.075, 0];
        a.Title.HorizontalAlignment = 'left';
        text(a, 0, 1.02, 'Sequential parameter substitution at 57 beds per 100,000 population', 'Units', ...
            'normalized', 'FontName', font, 'FontSize', 13.7984, 'VerticalAlignment', 'bottom', ...
                'Clipping', 'off');
        drawnow;
        panel_a.XLabel.Units = 'normalized';
        panel_a.XLabel.Position = [.5, -.070, 0];
        a.XLabel.Units = 'normalized';
        a.XLabel.Position = [.5, -.070, 0];
        verify_legend_spacing(panel_a, a, legend_row_cm);
        file = 'Fig3_Overload_probability.png';
        sz = [44, main_height];
    else
        sz = [48, 33 * 1.25 * 1.20 * .90];
        f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [2, 2, sz]);
        cl = onCleanup(@()close(f));
        H = [140, 283, 446, 736];

        % Keep bottom legend, shared label and title clearances in physical units;
        % distribute all added canvas height to the two rows of data axes.
        panel_height = (33 * .29 + (sz(2) - 33) / 2) / sz(2);
        lower_bottom = (33 * .245) / sz(2);
        row_gap = (33 * (.625 - .245 - .29)) / sz(2);
        upper_bottom = lower_bottom + panel_height + row_gap;
        pos = [.130, upper_bottom, .365, panel_height; .615, upper_bottom, .365, panel_height; ...
            .130, lower_bottom, .365, panel_height; .615, lower_bottom, .365, panel_height];
        labels = {'Low-middle hospital bed capacity', 'Moderate hospital bed capacity', ...
            'Moderate-high hospital bed capacity', 'High hospital bed capacity'};

        for j = 1:4
            a = axes(f, 'Position', pos(j, :));
            draw_main(a, mat_file, H(j), C, font, 1, .92, false);
            xlabel(a, '');

            if j <= 2
                a.XTickLabel = [];
            end
            title(a, sprintf('%c. %s', 'A' + j - 1, labels{j}), 'FontName', font, 'FontSize', ...
                19.9962 * 1.10, ...
                'FontWeight', 'bold');
            a.Title.Units = 'centimeters';
            a.Title.HorizontalAlignment = 'left';
            a.Title.VerticalAlignment = 'bottom';
            sub = text(a, 0, pos(j, 4) * sz(2) + .16, sprintf('%d beds per 100,000 population', H(j)), ...
                'Units', 'centimeters', 'FontName', font, 'FontSize', 19.9962 * .825, 'FontWeight', ...
                    'normal', ...
                'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', 'Clipping', 'off', ...
                    'Interpreter', 'none');
            probe = text(a, 0, 0, labels{j}, 'Units', 'centimeters', 'FontName', font, 'FontSize', ...
                19.9962 * 1.10, ...
                'FontWeight', 'bold', 'Visible', 'off');
            drawnow;
            indent = a.Title.Extent(3) - probe.Extent(3);
            delete(probe);
            sub.Position(1) = indent;
            se = sub.Extent;
            sub.Position(2) = sub.Position(2) + pos(j, 4) * sz(2) + .16 - se(2);
            se = sub.Extent;
            te = a.Title.Extent;
            a.Title.Position = [0, a.Title.Position(2) + se(2) + se(4) + .10 - te(2), 0];
            drawnow;
            top = pos(j, 2) * sz(2) + a.Title.Extent(2) + a.Title.Extent(4);

            if j > 2
                assert(pos(1, 2) * sz(2) - top >= a.Title.Extent(4));
            else
                assert(top < sz(2) - .2);
            end
        end
        annotation(f, 'textbox', [0, (33 * .183) / sz(2), 1, (33 * .03) / sz(2)], 'String', ...
            'Overload probability (%)', ...
            'FontName', font, 'FontSize', 17.6176 * 1.10, 'FontWeight', 'normal', 'LineStyle', 'none', ...
                'HorizontalAlignment', 'center', 'Margin', 0);
        file = 'FigS2_Parameter_substitution.png';
        shared_process_legend(f, C, font);
    end
    drawnow;
    set(f, 'PaperUnits', 'centimeters', 'PaperPosition', [0, 0, sz], 'PaperSize', sz, 'InvertHardcopy', ...
        'off');
    print(f, fullfile(root, file), '-dpng', '-r300');
end

function draw_a_legend(a, names, colors, font, font_size, row_cm)
    % Manual legend: positions are derived from physical centimetres, not Y units.
    f = ancestor(a, 'figure');
    height_cm = f.Position(4) * a.Position(4);
    width_cm = f.Position(3) * a.Position(3);
    dy = diff(a.YLim);
    dx = diff(a.XLim);
    step = row_cm / height_cm * dy;
    texts = gobjects(4, 1);

    for j = 1:4
        texts(j) = text(a, 0, 0, names(j), 'FontName', font, 'FontSize', font_size, ...
            'Interpreter', 'none', 'VerticalAlignment', 'middle', 'Tag', 'Fig3LegendA');
    end
    drawnow;
    max_width = 0;

    for j = 1:4
        b = texts(j).Extent;
        max_width = max(max_width, b(3));
    end
    right_cm = .428 * f.Position(3);
    left_cm = a.Position(1) * f.Position(3);
    text_x = a.XLim(1) + (right_cm - left_cm) / width_cm * dx - max_width;
    token_dx = (26 / 72 * 2.54) / width_cm * dx;
    gap_dx = .20 / width_cm * dx;

    for j = 1:4
        y = a.YLim(1) + .57 * dy + (2.5 - j) * step;
        texts(j).Position = [text_x, y, 0];
        plot(a, [text_x - gap_dx - token_dx, text_x - gap_dx], [y, y], ...
            'Color', colors(j, :), 'LineWidth', 2.2, 'HandleVisibility', 'off');
    end
end

function verify_legend_spacing(a, b, row_cm)
    drawnow;

    for axes_handle = [a, b]
        if axes_handle == a
            tag = 'Fig3LegendA';
        else
            tag = 'Fig3LegendB';
        end
        t = findall(axes_handle, 'Type', 'text', 'Tag', tag);
        ys = arrayfun(@(x)x.Position(2), t);
        f = ancestor(axes_handle, 'figure');
        height_cm = f.Position(4) * axes_handle.Position(4);
        measured = diff(sort(ys)) * height_cm / diff(axes_handle.YLim);
        assert(all(abs(measured - row_cm) < 1e-8), 'Legend row spacings differ in physical units.');
    end
    fprintf('Both Fig 3 legends: %.2f cm centre-to-centre row spacing.\n', row_cm);
end

function draw_main(a, mat_file, h, C, font, height_scale, legend_row_cm, internal_legend)
    if nargin < 8
        internal_legend = true;
    end

    % Shared main/Appendix waterfall renderer; statistics are read unchanged.
    label_x = -5.2;
    G = fc_final_source_table(mat_file, 'group_contributions', h);
    O = fc_final_source_table(mat_file, 'group_overall', h);
    hold(a, 'on');
    set(a, 'XLim', [-4, 114], 'XTick', 0:20:100, 'YLim', [.3, 8.7], 'YDir', 'reverse', 'YTick', [], ...
        'FontName', font, 'FontSize', 16.696064, 'LineWidth', 1, 'Box', 'off', 'TickDir', 'out', ...
        'XGrid', 'on', 'YGrid', 'off', 'XMinorGrid', 'off', 'YMinorGrid', 'off', 'GridColor', [.88, .88, ...
            .88], ...
            'GridAlpha', .65);

    if ~internal_legend
        a.XLim = [-12, 114];
        a.YLim = [.3, 6.7];
        label_x = -15.2;
        a.FontSize = 16.696064 * 1.10;
    end
    endpoint_queue = struct('x', {}, 'y', {}, 'role', {});

    for pair = 1:6
        z = sortrows(G(G.comparison == pair, :), 'from_step');
        o = O(O.comparison == pair, :);
        assert(height(z) == 3 && height(o) == 1);
        values = [o.initial_probability_percent; z.final_probability_percent];
        assert(abs(sum(z.change_pp) - (values(end) - values(1))) < 1e-9);
        ys = pair + [-.27, 0, .27];
        half = .098 / height_scale;

        if ~internal_legend
            fig = ancestor(a, 'figure');
            physical_axes_height = fig.Position(4) * a.Position(4);

            % Preserve the selected 0.37953-cm bar thickness while opening row gaps.
            bar_height = 2 * .098 * 1.295 * (33 * .29) / 6.4;
            half = bar_height / 2 / physical_axes_height * 6.4;
            offset = .60 / physical_axes_height * 6.4;
            ys = pair + [-offset, 0, offset];
        end % Preserve physical bar thickness and label clearance.

        for g = 1:3
            x = values(g);
            next = values(g + 1);
            assert(abs(next - x - z.change_pp(g)) < 1e-9);

            if x ~= next
                patch(a, [x, next, next, x], [ys(g) - half, ys(g) - half, ys(g) + half, ys(g) + half], ...
                    C(g, :), ...
                    'EdgeColor', 'none');
            end % A zero contribution has no invented rectangle length.

            if g < 3
                plot(a, [next, next], [ys(g) + half, ys(g + 1) - half], 'Color', [.50, .50, .50], ...
                    'LineWidth', .8);
            end

            if x == next

                % Keep the zero-length state legible without inventing any horizontal effect.
                plot(a, [x, x], [ys(g) - half, ys(g) + half], 'Color', [.50, .50, .50], 'LineWidth', .8);
            end
        end
        plot(a, values(1), ys(1), 'o', 'MarkerSize', 6, 'MarkerEdgeColor', [.15, .15, .15], ...
            'MarkerFaceColor', 'white', 'LineWidth', 1.1, 'Clipping', 'off');
        plot(a, values(end), ys(end), 'o', 'MarkerSize', 6, 'MarkerEdgeColor', [.15, .15, .15], ...
            'MarkerFaceColor', [.15, .15, .15], 'LineWidth', 1.1, 'Clipping', 'off');
        probability_font = 13.95856;
        comparison_font = 15.85584;

        if ~internal_legend
            probability_font = probability_font * 1.10;
            comparison_font = comparison_font * 1.10;
        end
        endpoint_queue(end + 1) = struct('x', values(1), 'y', ys(1), 'role', 'start');
        endpoint_queue(end + 1) = struct('x', values(end), 'y', ys(end), 'role', 'end');
        text(a, label_x, pair, {char(o.source), [char(8594), ' ', char(o.target)]}, ...
            'FontName', font, 'FontSize', comparison_font, 'HorizontalAlignment', 'right', ...
                'VerticalAlignment', ...
                'middle', 'Clipping', 'off', 'Interpreter', 'none', 'Tag', 'PathogenComparison');
    end

    for j = 1:numel(endpoint_queue)
        q = endpoint_queue(j);
        fc_endpoint_probability_label(a, q.x, q.y, q.role, font, probability_font);
    end
    xlabel(a, 'Overload probability (%)', 'FontName', font, 'FontSize', 17.6176);

    if ~internal_legend
        a.YLim = [.3, 6.7];
        return
    end
    names = {'Transmission characteristics ({\it R}_{0}, 1/{\it\delta}, {\it k})', ...
        'Disease severity and clinical course ({\it p}_{\it s}, 1/{\it\tau}_{\it m}, 1/{\it\tau}_{\it p}, 1/{\it\tau}_{\it h})', ...
        'Healthcare-seeking characteristics ({\it p}_{\it a}, 1/{\it\phi}_{\it H})'};
    f = ancestor(a, 'figure');
    legend_step = legend_row_cm / (f.Position(4) * a.Position(4)) * diff(a.YLim);
    legend_first_y = 8.15 - 4 * legend_step;

    for g = 1:3
        y = legend_first_y + g * legend_step;
        patch(a, [3, 7, 7, 3], [y - .075, y - .075, y + .075, y + .075], C(g, :), 'EdgeColor', 'none');
        text(a, 8.5, y, names{g}, 'FontName', font, 'FontSize', 16.696064, 'VerticalAlignment', 'middle', ...
            'Interpreter', 'tex', 'Tag', 'Fig3LegendB');
    end
    marker_names = {'Before substitution', 'After all substitutions'};

    for j = 1:2
        y = legend_first_y + (j - 1) * 4 * legend_step;
        face = 'white';

        if j == 2
            face = [.15, .15, .15];
        end
        plot(a, 5, y, 'o', 'MarkerSize', 6, 'MarkerEdgeColor', [.15, .15, .15], ...
            'MarkerFaceColor', face, 'LineWidth', 1.1);
        text(a, 8.5, y, marker_names{j}, 'FontName', font, 'FontSize', 16.696064, ...
            'VerticalAlignment', 'middle', 'Interpreter', 'none', 'Tag', 'Fig3LegendB');
    end
end

function shared_process_legend(f, C, font)
    % Three unequal-width columns; center the entire measured legend as a block.
    width = f.Position(3);
    height = 4.3;
    bottom = .70;
    a = axes(f, 'Units', 'centimeters', 'Position', [0, bottom, width, height], 'Visible', 'off');
    hold(a, 'on');
    xlim(a, [0, width]);
    ylim(a, [0, height]);
    names = {'Before substitution', ...
        'Transmission characteristics ({\it R}_{0}, 1/{\it\delta}, {\it k})', ...
        'Disease severity and clinical course ({\it p}_{\it s}, 1/{\it\tau}_{\it m}, 1/{\it\tau}_{\it p}, 1/{\it\tau}_{\it h})', ...
        'Healthcare-seeking characteristics ({\it p}_{\it a}, 1/{\it\phi}_{\it H})', ...
        'After all substitutions'};
    legend_font = 16.696064 * 1.10 * 1.125;
    step = 1.20;
    center = height / 2;
    t = gobjects(5, 1);
    ys = [center, center + step, center, center - step, center];

    for j = 1:5
        t(j) = text(a, 0, ys(j), names{j}, 'FontName', font, 'FontSize', legend_font, 'Interpreter', ...
            'tex', 'VerticalAlignment', 'middle');
    end
    drawnow;
    e = vertcat(t.Extent);
    token_width = .75;
    gap = .32;
    column_gap = 1.40;
    text_widths = [e(1, 3), max(e(2:4, 3)), e(5, 3)];
    column_widths = token_width + gap + text_widths;
    block_width = sum(column_widths) + 2 * column_gap;
    assert(block_width < width - .8, 'Three-column legend exceeds canvas width.');
    left = (width - block_width) / 2;
    column_left = [left, left + column_widths(1) + column_gap, left + column_widths(1) + column_gap + ...
        column_widths(2) + column_gap];

    for j = 1:5
        col = 2;

        if j == 1
            col = 1;
        elseif j == 5
            col = 3;
        end
        x = column_left(col);
        y = ys(j);
        t(j).Position(1) = x + token_width + gap;

        if j == 1 || j == 5
            face = 'white';

            if j == 5
                face = [.15, .15, .15];
            end
            plot(a, x + token_width / 2, y, 'o', 'MarkerSize', 7, 'MarkerEdgeColor', [.15, .15, .15], ...
                'MarkerFaceColor', face, 'LineWidth', 1.1);
        else
            patch(a, x + [0, token_width, token_width, 0], y + [-.16, -.16, .16, .16], C(j - 1, :), ...
                'EdgeColor', 'none');
        end
    end
    drawnow;
    e = vertcat(t.Extent);
    assert(abs((left + max(e(:, 1) + e(:, 3))) / 2 - width / 2) < 1e-6);
    assert(all(e(:, 2) > 0) & all(e(:, 2) + e(:, 4) < height));

    for j = 1:5
        for k = j + 1:5
            overlap = e(j, 1) < e(k, 1) + e(k, 3) && e(j, 1) + e(j, 3) > e(k, 1) && e(j, 2) < e(k, ...
                2) + e(k, ...
                4) && e(j, 2) + e(j, 4) > e(k, 2);
            assert(~overlap, 'Shared legend text overlaps.');
        end
    end
    fprintf( ...
        'APPENDIX_LEGEND_3_COLUMNS: font %.6f pt; middle row spacing %.2f cm; centered block width %.6f cm.\n', ...
        legend_font, step, block_width);
end

% Draw ACS-capacity panels
function plot_acs_capacity_facets(mat_file, output_folder, output_name, metric)
    % Accepted MAT data only; selected capacity-faceted layout shared by all entries.
    %% 1. Read saved probabilities and verify every paired ACS contrast
    assert(ismember(metric, {'reduction', 'avoiding'}));
    T = fc_final_source_table(mat_file, 'representative_summary');
    B = fc_final_source_table(mat_file, 'representative_benefits');
    source_names = ["Flu", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
    names = ["H1N1pdm09", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
    beds = [57, 140, 283, 446, 736];
    ratios = sort(unique(T.acs_ratio));
    assert(numel(ratios) == 14 && ratios(1) == 0 && ratios(end) == .5 && height(B) == 260);
    D = nan(4, 5, 14);

    for p = 1:4
        for h = 1:5
            t = sortrows(T(T.pathogen == source_names(p) & T.hospital_beds == beds(h), :), 'acs_ratio');
            b = sortrows(B(B.pathogen == source_names(p) & B.hospital_beds == beds(h), :), 'acs_ratio');
            assert(height(t) == 14 && height(b) == 13 && isequal(t.acs_ratio, ...
                ratios) && isequal(b.acs_ratio, ...
                ratios(2:end)));

            % The no-ACS state is the saved baseline compared with itself, not a new run.
            D(p, h, 1) = 100 * (t.overload_probability(1) - t.overload_probability(1));
            D(p, h, 2:end) = reshape(b.reduction_pp, 1, 1, 13);

            if strcmp(metric, 'avoiding')
                assert(all(t.overload_probability >= 0 & t.overload_probability <= 1));
                D(p, h, :) = reshape(100 * (1 - t.overload_probability), 1, 1, 14);
            end
            assert(all(abs(100 * (t.overload_probability(1) - t.overload_probability(2:end)) - ...
                b.reduction_pp) < ...
                1e-10));
        end
    end
    assert(all(isfinite(D), 'all'));
    %% 2. Retain metric-specific styles, axes ranges and physical layout
    style = struct('font', 'Times New Roman', 'tick', 16.696064, 'label', 17.6176 * 1.175, ...
        'heading', 19.9962, 'line', 1.8 * 1.25, 'halo', 2.8, 'alpha', .15);
    colors = fc_pathogen_colors();
    xlimits = [min(-1, min(D, [], 'all') - .6), 10 * ceil((max(D, [], 'all') + 1) / 10)];

    if strcmp(metric, 'avoiding')
        xlimits = [-2, 102];
        xticks = 0:20:100;
        xlabel_text = 'Probability of avoiding hospital overload (%)';
    else
        xticks = 0:10:xlimits(2);
        xlabel_text = 'Reduction in overload probability (percentage points)';
    end
    capacity_names = {'Low hospital bed capacity', 'Low-middle hospital bed capacity', ...
        'Moderate hospital bed capacity', 'Moderate-high hospital bed capacity', ...
            'High hospital bed capacity'};
    base_height = 28.5 * .85;
    height_factor = 1;

    if strcmp(metric, 'avoiding')
        height_factor = 1.10;
    end
    sz = [44, base_height * height_factor];
    f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [2, 2, sz]);
    guard = onCleanup(@()close(f));

    % Re-layout in MATLAB, not image resampling; all five axes retain equal size.
    % Reserve physical space for two-level headings without shrinking fonts.
    % For S3 only, allocate all extra height to the plots, keeping physical
    % margins, heading clearance and row-gap distances unchanged.
    physical_scale = base_height / sz(2);
    lower_bottom = .104 * physical_scale;
    top_edge = 1 - .090 * physical_scale;
    row_gap = ((.561 - (.104 + .39)) * 1.4 + .030) * physical_scale;
    axes_height = (top_edge - lower_bottom - row_gap) / 2;
    upper_bottom = lower_bottom + axes_height + row_gap;
    pos = [.060, upper_bottom, .289, axes_height; .369, upper_bottom, .289, axes_height; ...
        .678, upper_bottom, .289, axes_height; .060, lower_bottom, .289, axes_height; .369, lower_bottom, ...
            .289, ...
            axes_height];
    ax = gobjects(5, 1);
    subtitles = gobjects(5, 1);

    %% 3. Draw panels: fills first, all white underlays, then all colored strokes
    for h = 1:5
        a = axes(f, 'Position', pos(h, :));
        ax(h) = a;
        hold(a, 'on');

        for p = 1:4
            x = squeeze(D(p, h, :));
            y = 100 * ratios;
            fill(a, [x; flipud(x)], [zeros(size(y)); flipud(y)], colors(p, :), ...
                'FaceAlpha', .15, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        end
        xline(a, 0, '--', 'Color', [.65, .65, .65], 'LineWidth', .8, 'HandleVisibility', 'off');

        % Draw all white underlays before any colored line, so no halo can erase
        % another pathogen's colored curve at crossings or near zero effect.
        underlays = gobjects(4, 1);
        strokes = gobjects(4, 1);

        for p = 1:4
            underlays(p) = plot(a, squeeze(D(p, h, :)), 100 * ratios, '-', 'Color', 'white', ...
                'LineWidth', style.halo, 'HandleVisibility', 'off');
        end

        for p = 1:4
            strokes(p) = plot(a, squeeze(D(p, h, :)), 100 * ratios, '-', 'Color', colors(p, :), ...
                'LineWidth', style.line, 'Marker', 'none');
        end
        children = allchild(a); % Include HandleVisibility='off' white underlays.
        assert(min(find(ismember(children, underlays))) > max(find(ismember(children, strokes))), ...
            'White underlays must remain below every colored curve.');

        for p = 1:4
            assert(isequal(underlays(p).XData, strokes(p).XData) && isequal(underlays(p).YData, ...
                strokes(p).YData));
        end
        set(a, 'FontName', style.font, 'FontSize', style.tick, 'LineWidth', 1, 'Box', 'off', 'TickDir', ...
            'out', ...
            'XGrid', 'off', 'YGrid', 'on', 'XMinorGrid', 'off', 'YMinorGrid', 'off', 'GridColor', [.90, ...
                .90, .90], ...
                'GridAlpha', .5, 'XLim', xlimits, 'XTick', xticks, 'YLim', [0, 51.5], 'YTick', 0:10:50);

        if h <= 2
            a.XTickLabel = [];
        end

        if ~ismember(h, [1, 4])
            a.YTickLabel = [];
        end
        subtitles(h) = text(a, 0, axes_height * sz(2) + .16, sprintf('%g beds per 100,000 population', ...
            beds(h)), ...
            'Units', 'centimeters', 'FontName', style.font, 'FontSize', style.heading * .825, ...
                'FontWeight', 'normal', ...
            'Interpreter', 'none', 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', ...
                'Clipping', 'off');
        t = title(a, sprintf('%c. %s', 'A' + h - 1, capacity_names{h}), ...
            'FontName', style.font, 'FontSize', style.heading, 'FontWeight', 'bold', 'Interpreter', 'none');
        t.Units = 'centimeters';
        t.HorizontalAlignment = 'left';
        t.VerticalAlignment = 'bottom';

        % Measure the actual numbered-prefix advance in the same bold title font.
        body_probe = text(a, 0, 0, capacity_names{h}, 'Units', 'centimeters', ...
            'FontName', style.font, 'FontSize', style.heading, 'FontWeight', 'bold', ...
            'Interpreter', 'none', 'Visible', 'off');
        drawnow;
        indent = t.Extent(3) - body_probe.Extent(3);
        delete(body_probe);
        assert(indent > 0);
        subtitles(h).Position(1) = indent;
        fprintf('PANEL_%c_SUBTITLE_INDENT_CM %.6f\n', 'A' + h - 1, indent);
        se = subtitles(h).Extent;
        subtitles(h).Position(2) = subtitles(h).Position(2) + axes_height * sz(2) + .16 - se(2);
        se = subtitles(h).Extent;
        te = t.Extent;
        t.Position = [0, t.Position(2) + (se(2) + se(4) + .10) - te(2), 0];
        drawnow;
        assert(abs((t.Extent(2) - (se(2) + se(4))) - .10) < 1e-6);
        assert(pos(h, 2) * sz(2) + t.Extent(2) + t.Extent(4) < sz(2) - .2, 'Heading exceeds canvas.');
    end

    %% 4. Measure and position the common legend without changing glyph spacing
    % Measure actual text extents in centimetres, then place the legend as a
    % single block. The two-line text objects preserve their native line spacing.
    legend_pos = [.678, .104, .289, .3766];

    if strcmp(metric, 'avoiding')
        legend_pos(4) = .3766 * physical_scale;
        legend_pos(2) = lower_bottom + (axes_height - legend_pos(4)) / 2;
    end
    a = axes(f, 'Position', legend_pos, 'Visible', 'off');
    hold(a, 'on');
    xlim(a, [0, 1]);
    ylim(a, [0, 1]);
    legend_width = sz(1) * legend_pos(3);
    legend_height = sz(2) * legend_pos(4);
    probe = text(a, 0, 0, 'Low transmissibility, low severity', 'Units', 'centimeters', ...
        'FontName', style.font, 'FontSize', style.tick, 'Interpreter', 'none', 'Visible', 'off');
    head = text(a, .04 * legend_width, 0, 'Representative PHEIC-level pathogens', 'Units', 'centimeters', ...
        'FontName', style.font, 'FontSize', style.heading, 'FontWeight', 'bold', 'Interpreter', 'none', ...
            'VerticalAlignment', 'bottom');
    classes = {'Low transmissibility, low severity', 'Low transmissibility, high severity', ...
        'High transmissibility, low severity', 'High transmissibility, high severity'};
    entries = gobjects(4, 1);

    for p = 1:4
        entries(p) = text(a, .20 * legend_width, 0, {classes{p}, ['(', char(names(p)), ')']}, 'Units', ...
            'centimeters', ...
            'FontName', style.font, 'FontSize', style.tick, 'VerticalAlignment', 'bottom', 'Interpreter', ...
                'none');
    end
    drawnow;
    assert(abs(probe.Extent(4) - .661458) < .02, 'Font metrics changed; recalibrate PNG glyph spacing.');
    delete(probe);
    header_extent = head.Extent;
    entry_extents = vertcat(entries.Extent);

    % PNG-verified Times New Roman metrics at the fixed 300-dpi export:
    % single-line ink height 64 px; Extent-based gaps contain another ~14 px
    % of font padding. Account for that padding rather than counting it as air.
    body_height = 64 / 300 * 2.54;
    font_gap_padding = .12;
    header_gap = body_height - font_gap_padding;
    group_gap = .8 * body_height - font_gap_padding;
    block_height = header_extent(4) + header_gap + sum(entry_extents(:, 4)) + 3 * group_gap;
    assert(block_height < legend_height, 'Legend does not fit at the retained font sizes.');
    ink_center_offset = 8 / 300 * 2.54;
    cursor = (legend_height + block_height) / 2 + ink_center_offset;
    head.Position(2) = cursor - header_extent(4) - (header_extent(2) - head.Position(2));
    cursor = cursor - header_extent(4) - header_gap;

    for p = 1:4
        bottom = cursor - entry_extents(p, 4);
        entries(p).Position(2) = bottom - (entry_extents(p, 2) - entries(p).Position(2));
        y = (bottom + entry_extents(p, 4) / 2) / legend_height;
        plot(a, [.04, .16], [y, y], 'Color', colors(p, :), 'LineWidth', style.line);
        cursor = bottom - group_gap;
    end
    drawnow;
    e = vertcat(entries.Extent);
    he = head.Extent;
    measured_header = he(2) - (e(1, 2) + e(1, 4));
    measured_groups = e(1:3, 2) - (e(2:4, 2) + e(2:4, 4));
    assert(abs(measured_header + font_gap_padding - body_height) < 1e-6);
    assert(all(abs(measured_groups + font_gap_padding - .8 * body_height) < 1e-6));
    assert(abs((he(2) + he(4) + e(4, 2)) / 2 - ink_center_offset - legend_height / 2) < 1e-6);
    fprintf('LEGEND_TEXT_CM body=%.6f; header_clear=%.6f; group_clear=%s; block_height=%.6f\n', ...
        body_height, measured_header, mat2str(measured_groups', 6), block_height);

    % Validate lower-title upper edges against the top row's actual axes baseline.
    for j = 4:5
        ax(j).Title.Units = 'centimeters';
        ext = ax(j).Title.Extent;
        title_height = ext(4);
        title_top = pos(j, 2) * sz(2) + ext(2) + ext(4);
        clear = upper_bottom * sz(2) - title_top;
        assert(clear >= title_height, 'Insufficient clear space above lower-row title.');
        fprintf('PANEL_%c_TITLE_CM height=%.6f; clear_above=%.6f\n', 'A' + j - 1, title_height, clear);
    end
    annotation(f, 'textbox', [0, .016 * physical_scale, 1, .045 * physical_scale], 'String', xlabel_text, ...
        'FontName', style.font, 'FontSize', style.label, 'FontWeight', 'normal', 'LineStyle', 'none', ...
            'HorizontalAlignment', 'center', 'Margin', 0);
    a = axes(f, 'Position', [.005, lower_bottom, .025, top_edge - lower_bottom], 'Visible', 'off');
    text(a, .5, .5, 'Alternate care site capacity (% of traditional hospital capacity)', ...
        'Units', 'normalized', 'Rotation', 90, 'FontName', style.font, 'FontSize', style.label, ...
            'FontWeight', 'normal', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'Clipping', 'off');
    drawnow;
    %% 5. Export the retained centimeter-based 300-dpi PNG
    set(f, 'PaperUnits', 'centimeters', 'PaperPosition', [0, 0, sz], 'PaperSize', sz, 'InvertHardcopy', ...
        'off');
    print(f, fullfile(output_folder, output_name), '-dpng', '-r300');
    fprintf('ACS_CAPACITY_FACETS %s: 280 states; 14 ACS levels; range %.12g to %.12g.\n', metric, min(D, ...
        [], 'all'), ...
        max(D, [], 'all'));

    if strcmp(metric, 'avoiding')
        fprintf('Baseline complements (pathogens x capacities):\n');
        disp(D(:, :, 1));
    end
end

% Set reference axes and annotations
function f = fc_final_reference_axes(mat_file, height_cm)
    data = struct;
    data.A = fc_final_source_table(mat_file, 'baseline_summary');
    info = whos('-file', mat_file);

    if ismember('statistics', {info.name})

        % The maintained Fig3 copies only Panel A. Do not require obsolete trajectory panels.
        if nargin < 2
            height_cm = 26;
        end
        f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', ...
            [2 2 30 height_cm]);
        ax = axes(f, 'Units', 'normalized', 'Position', [.080 .608 .415 .310], 'Tag', 'PanelA');
        hold(ax, 'on');
        colors = fc_pathogen_colors();
        names = ["Flu", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
        beds = [57; 140; 283; 446; 736];

        for j = 1:4
            z = sortrows(data.A(data.A.pathogen == names(j), :), 'hospital_beds');
            assert(isequal(z.hospital_beds, beds));
            p = 100 * z.overload_probability;
            errorbar(ax, beds, p, p - 100 * z.overload_lower, 100 * z.overload_upper - p, ...
                '-o', 'Color', colors(j, :), 'LineWidth', 1.25, 'MarkerSize', 4, 'MarkerFaceColor', ...
                    'none', 'CapSize', 5);
        end
        set(ax, 'XLim', [20 775], 'XTick', beds, 'YLim', [-3 104], 'YTick', 0:20:100, ...
            'FontName', 'Times New Roman', 'FontSize', 11.2, 'LineWidth', 1, 'Box', 'off', 'TickDir', ...
                'out', ...
            'XGrid', 'off', 'YGrid', 'on', 'GridColor', [.85 .85 .85], 'GridAlpha', .70, 'GridLineStyle', ...
                '-');
        return
    end
    data.daily = fc_final_source_table(mat_file, 'final_fig3bc_daily');
    data.reference_ids = ["b_0001", "b_0002", "m_0009", "m_0001"];

    % Graphics layer only: accepts tables, returns a figure, performs no file I/O.
    % The identical layout is used for illustrative and formal progressive data.
    if nargin < 2
        height_cm = 26;
    end
    validateattributes(height_cm, {'numeric'}, {'real', 'finite', 'scalar', 'positive'});
    font = 'Times New Roman';
    tick = 11.2;
    label = 13;
    heading = 13.5;
    lw = 1.25;
    colors = fc_pathogen_colors();
    names = ["Flu", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
    legend_names = ["H1N1pdm09", "Ebola", "SARS-CoV-2", "SARS-CoV-1"];
    bed = [57; 140; 283; 446; 736];
    f = figure('Visible', 'off', 'Color', 'white', 'Units', 'centimeters', 'Position', [2, 2, 30, ...
        height_cm], ...
        'Name', 'Fig 3', 'NumberTitle', 'off');
    positions = [.080, .608, .415, .310; .555, .608, .415, .310; .080, .194, .415, .310; .555, .194, .415, ...
        .310];
    ax = gobjects(4, 1);
    lines = gobjects(4, 3);

    for j = 1:4
        ax(j) = axes(f, 'Units', 'normalized', 'Position', positions(j, :), 'Tag', sprintf('Panel%c', ...
            'A' + j - 1));
        hold(ax(j), 'on');
        set(ax(j), 'FontName', font, 'FontSize', tick, 'LineWidth', 1, 'Box', 'off', 'TickDir', 'out', ...
            'XGrid', 'off', 'YGrid', 'on', 'XMinorGrid', 'off', 'YMinorGrid', 'off', 'XMinorTick', 'off', ...
                'YMinorTick', 'off', ...
            'GridColor', [.85, .85, .85], 'GridAlpha', .70, 'GridLineStyle', '-', 'GridLineWidth', .5, ...
            'TickLabelInterpreter', 'tex', 'XTickLabelRotation', 0);
    end

    for k = 1:4
        a = sortrows(data.A(data.A.pathogen == names(k), :), 'hospital_beds');
        assert(isequal(a.hospital_beds, bed));
        p = 100 * a.overload_probability;
        lines(k, 1) = errorbar(ax(1), bed, p, p - 100 * a.overload_lower, 100 * a.overload_upper - p, ...
            '-', 'Marker', 'o', 'Color', colors(k, :), 'LineWidth', lw, 'MarkerSize', 4, ...
            'MarkerFaceColor', 'none', 'CapSize', 5, 'DisplayName', legend_names(k));
        z = sortrows(data.daily(data.daily.condition_id == data.reference_ids(k), :), 'day');
        assert(height(z) == 101 && isequal(z.day, (0:100)'));
        infection = z.cumulative_infections;
        assert(all(infection >= 0 & isfinite(infection)));
        infection(infection == 0) = NaN;
        lines(k, 2) = plot(ax(2), z.day, infection, 'Color', colors(k, :), 'LineWidth', lw, 'DisplayName', ...
            legend_names(k));
        occupancy = 100 * z.fraction_available_beds_occupied;
        assert(all(occupancy >= 0 & occupancy <= 100 + 1e-8));
        lines(k, 3) = plot(ax(3), z.day, occupancy, 'Color', colors(k, :), 'LineWidth', lw, 'DisplayName', ...
            legend_names(k));
    end
    set(ax(1), 'XLim', [20, 775], 'XTick', bed, 'YLim', [-3, 104], 'YTick', 0:20:100);
    xlabel(ax(1), 'Capacity (beds/100,000 population)', 'FontName', font, 'FontSize', label);
    ylabel(ax(1), 'Overload probability (%)', 'FontName', font, 'FontSize', label);
    set(ax(2), 'XLim', [0, 100], 'XTick', 0:10:100, 'YScale', 'log', 'YLim', [10, 30000], ...
        'YTick', 10.^(1:4), 'YTickLabel', {'10^{1}', '10^{2}', '10^{3}', '10^{4}'}, 'YMinorTick', 'off');
    ylabel(ax(2), 'Cumulative infections', 'FontName', font, 'FontSize', label);
    set(ax(3), 'XLim', [0, 100], 'XTick', 0:10:100, 'YLim', [0, 110], 'YTick', 0:20:100);
    yline(ax(3), 100, '--', 'Color', [.55, .55, .55], 'LineWidth', 1, 'HandleVisibility', 'off');
    ylabel(ax(3), 'Available bed occupancy (%)', 'FontName', font, 'FontSize', label);

    for j = 2:3
        xlabel(ax(j), 'Time since epidemic onset (days)', 'FontName', font, 'FontSize', label);
    end
    titles = {'Hospital overload probability', 'Cumulative infections', 'Hospital bed occupancy'};

    for j = 1:3
        title(ax(j), sprintf('%c. %s', 'A' + j - 1, titles{j}), 'FontName', font, 'FontSize', heading, ...
            'FontWeight', 'bold', 'Interpreter', 'none');
        ax(j).Title.Units = 'normalized';
        ax(j).Title.Position = [0, 1.055, 0];
        ax(j).Title.HorizontalAlignment = 'left';
        ax(j).XLabel.Units = 'normalized';
        ax(j).XLabel.Position = [.5, -.125, 0];
        ax(j).YLabel.Units = 'normalized';
        ax(j).YLabel.Position = [-.076, .5, 0];
    end
    objects = findall(f, '-property', 'FontSize');
    title_handles = [ax.Title];

    for j = 1:numel(objects)
        if ~any(objects(j) == title_handles)
            objects(j).FontSize = objects(j).FontSize * 1.10;
        end
    end
    tighten_fig3_ylabels(ax(1:3), .64);
    tighten_fig3_ylabels(ax(1:3), .40);
    drawnow;
end

function t = fc_endpoint_probability_label(a, x, y, role, font, font_size)
    % Shared Fig 3B/S2 endpoint labels: physical spacing, collision-aware sides.
    % Only displayed precision changes; data coordinates and probabilities do not.
    assert(ismember(role, {'start', 'end'}));
    f = ancestor(a, 'figure');
    width = f.Position(3) * a.Position(3);
    height = f.Position(4) * a.Position(4);
    to_x = @(v)(v - a.XLim(1)) / diff(a.XLim) * width;

    if strcmp(a.YDir, 'reverse')
        to_y = @(v)(a.YLim(2) - v) / diff(a.YLim) * height;
    else
        to_y = @(v)(v - a.YLim(1)) / diff(a.YLim) * height;
    end
    digits = 1;

    if (x ~= 0 && round(x, 1) == 0) || (x ~= 100 && round(x, 1) == 100)
        digits = 2;
    end
    t = text(a, to_x(x), to_y(y), sprintf('%.*f%%', digits, x), 'Units', 'centimeters', ...
        'FontName', font, 'FontSize', font_size, 'VerticalAlignment', 'middle', ...
        'Clipping', 'off', 'Interpreter', 'none', 'Tag', 'EndpointProbability');
    directions = [-1, 1];

    if strcmp(role, 'end')
        directions = [1, -1];
    end
    gap = .24;
    placed = false;

    for side = directions
        t.Position = [to_x(x) + side * gap, to_y(y), 0];

        if side < 0
            t.HorizontalAlignment = 'right';
        else
            t.HorizontalAlignment = 'left';
        end
        drawnow;
        box = t.Extent;

        % Text Extent contains leading above/below the printed glyphs. Do not
        % mistake that blank font padding for visible overlap with a nearby bar.
        ink_padding = font_size / 72 * 2.54 * .09;
        box(2) = box(2) + ink_padding;
        box(4) = box(4) - 2 * ink_padding;

        if box(1) < .025 || box(1) + box(3) > width - .025
            continue
        end
        blocked = false;
        patches = findall(a, 'Type', 'patch');

        for k = 1:numel(patches)
            px = to_x(patches(k).XData);
            py = to_y(patches(k).YData);

            if overlap(box, [min(px), min(py), range(px), range(py)])
                blocked = true;
                break
            end
        end

        if blocked
            continue
        end
        lines = findall(a, 'Type', 'line');

        for k = 1:numel(lines)
            px = to_x(lines(k).XData);
            py = to_y(lines(k).YData);

            if strcmp(lines(k).Marker, 'o')
                radius = lines(k).MarkerSize / 2 / 72 * 2.54 + .015;
                obstacle = [px(1) - radius, py(1) - radius, 2 * radius, 2 * radius];
            else
                obstacle = [min(px) - .015, min(py) - .015, range(px) + .03, range(py) + .03];
            end

            if overlap(box, obstacle)
                blocked = true;
                break
            end
        end

        if blocked
            continue
        end
        texts = findall(a, 'Type', 'text');

        for k = 1:numel(texts)
            other = texts(k);

            if other == t || ~ismember(string(other.Tag), ["PathogenComparison", "EndpointProbability"])
                continue
            end
            units = other.Units;
            other.Units = 'centimeters';
            obstacle = other.Extent;
            other.Units = units;

            if overlap(box, obstacle)
                blocked = true;
                break
            end
        end

        if ~blocked
            placed = true;
            break
        end
    end
    assert(placed, 'No collision-free endpoint label position for %.12g%% (%s).', x, role);
    assert(abs(t.Position(2) - to_y(y)) < 1e-10);
    assert(abs(abs(t.Position(1) - to_x(x)) - gap) < 1e-10);
end

function yes = overlap(a, b)
    yes = a(1) < b(1) + b(3) && a(1) + a(3) > b(1) && a(2) < b(2) + b(4) && a(2) + a(4) > b(2);
end

function spacing = tighten_fig3_ylabels(ax, fraction)
    % Reduce the measured label-to-tick gap without moving tick labels or data.
    strings = cell(numel(ax), 1);
    tick_left = zeros(numel(ax), 1);

    for k = 1:numel(ax)
        strings{k} = ax(k).YLabel.String;
        ax(k).YLabel.String = '';
    end
    drawnow;

    for k = 1:numel(ax)
        tick_left(k) = -ax(k).TightInset(1) / ax(k).Position(3);
        ax(k).YLabel.String = strings{k};
    end
    drawnow;
    spacing = zeros(numel(ax), 2);

    for k = 1:numel(ax)
        ax(k).YLabel.Units = 'normalized';
        e = ax(k).YLabel.Extent;
        p = ax(k).YLabel.Position;
        gap = tick_left(k) - (e(1) + e(3));
        spacing(k, 1) = gap;

        if gap > 0
            p(1) = p(1) + fraction * gap;
            ax(k).YLabel.Position = p;
        end
        spacing(k, 2) = max(0, gap) * (1 - fraction);
    end
    drawnow;
end
