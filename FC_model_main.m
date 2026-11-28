% FC_model_main
% MATLAB code for the manuscript:
% Alternate care sites to reduce hospital strain in the early stages of
% future pandemics: a modeling study
%
% Purpose: compare hospital-overload outcomes with and without temporary
% community care capacity under specified pathogen and capacity scenarios.
% The analysis explores conditional intervention benefits, not forecasts of
% a particular future outbreak. Facility-based isolation is a model mechanism.
%
% Workflow: initialize the run; define and sample parameters; reuse saved results
% or simulate; export Excel tables and PNG figures. Local functions are grouped by purpose and
% sorted alphabetically within each group.
%
% Matching completed results are reused automatically; otherwise simulations run.
% FORCE_RERUN=true explicitly bypasses the matching-result cache.
% Output contains dated result MAT files, an Excel workbook and PNG figures.
% Intermediate checkpoints are kept under Output/process for interrupted runs.
% Parameter samples are generated in memory; rejection counts are retained.
% Simulations use independent, reproducible process streams
% while baseline and intervention share the same sampled parameter rows.
% Competing exits use the Euler-multinomial total-hazard probability.
% The default workflow runs Fig3 and occupancy/initialization sensitivity checks.
% The selected time step is one hour; legacy Fig4/FigS3 routines are not run by default.
% Difference intervals are paired normal-approximation Monte Carlo confidence
% intervals for mean effects, not percentile ranges of individual effects.
%
%% S0. Set up the run
% Check MATLAB and toolbox versions; set random seeds, cache policy,
% and the output directory before starting the analyses.

clearvars;                    % Clear workspace to avoid variable conflicts       
clc;                          % Clear command window for clean output
RUN_FIG3_ONLY = true;         % Fig3 plus occupancy and capacity-duration outcomes
PROCESS_SEED = 192;           % Reproducible trajectory random streams
PARAMETER_SEED = 192;         % Reproducible parameter sampling
rng(PARAMETER_SEED);
start_time = tic;             % Start the elapsed-time timer
FORCE_RERUN = false;          % Normally reuse matching completed results

% Verified environment: MATLAB R2026b Update 1 (26.2.0.3433840).
% Required toolboxes: Statistics and Machine Learning Toolbox 26.2;
% Parallel Computing Toolbox 26.2. No external MATLAB packages are required.
% Excel export uses writecell with UseExcel=false; Microsoft Excel is not required.
% Versions below describe this machine; matching the verified environment is
% recommended for reproduction, rather than silently assuming that it matches.
fprintf('MATLAB %s\n',version);
required_toolboxes={'Statistics and Machine Learning Toolbox','Parallel Computing Toolbox'};
installed_toolboxes=ver;
for dependency=1:numel(required_toolboxes)
    info=installed_toolboxes(strcmp({installed_toolboxes.Name},required_toolboxes{dependency}));
    assert(~isempty(info),'FCModel:MissingToolbox','Required toolbox missing: %s',required_toolboxes{dependency});
    fprintf('%s %s %s\n',info.Name,info.Version,info.Release);
end
% Save simulation results and generated figures in Output
code_folder = fileparts(mfilename('fullpath'));
output_folder = fullfile(code_folder, 'Output');
if ~exist(output_folder, 'dir')
    mkdir(output_folder);
end

%% S1. Define parameters
% Define pathogen inputs and simulation scenarios, then generate valid
% parameter samples for the main and supplementary analyses.
% Parameter dictionary
% Variable : [name, baseline, lower, upper, distribution, source, note]
% source: 'literature' = from published data, 'pct_variation' = baseline ± pct assumption,  'calculated' = 'derived' 
% R0    =	'Basic reproduction number'
% ps    =	'Proportion of severe and dead case, %'
% pa    =	'Ascertained proportion'
% k     =	'Relative transmissibility in incubation period'
% 1/δ   =	'Mean incubation period, days'
% 1/γ   =	'Mean duration of infectiousness, days'
% 1/ϕ_H =	'Mean time from symptom onset to admission, days'
% 1/τ_m =	'Mean duration from admission to resolved, days'
% 1/τ_p =	'Mean duration from admission to severe stage, days'
% 1/τ_h =	'Mean duration from severe stage to resolved, days'
% T1    =	'Mean duration from symptom onset to death, days'
% T2    =	'Mean duration from symptom onset to recovery (severe cases), days'
% T3    =	'Mean duration from symptom onset to recovery (mild cases), days'
% P1    =	'Case fatality rate, %'
% P2    =	'Proportion of severe non-fatal case, %'
% P3    =	'Proportion of non-severe case, %'
% D1    =	'Mean duration from admission to death, days'
% D2    =	'Mean duration of admission to recovery of severe cases, days'
% D3    =	'Mean duration from symptom onset to resolved across mixed mild and severe cases, days'
% D4    =	'Mean duration from symptoms onset to severe stage, days'

%% S1.1 Specify pathogen parameters
% Specify baseline values, uncertainty ranges, sampling distributions,
% and sources for the four reference pathogens.
% Virus 1 = 'Flu'
v1 = {
    'R0',       1.31,  1.25,  1.38,  'PERT',      'literature',    'Tuite et al 2010';                  % Checked
    'ps',       0.045, 0.038, 0.052, 'Beta',      'literature',    'Tuite et al 2010';                  % Checked
    'pa',       0.187, 0.013, 0.326, 'Beta',      'literature',    'Meadows et al 2020';                % Checked
    'k',        0,     0,     0,     'None',      'literature',    'ECDC, 2009';                        % Checked
    '1/delta',  2.62,  2.28,  3.12,  'Lognormal', 'literature',    'Tuite et al 2010';                  % Checked
    '1/gamma',  NaN,   NaN,   NaN,   'None',      'calculated',    'T1 .* P1 + T2 .* P2 + T3 .* P3';    % Checked
    '1/phi_H',  4,     3.44,  4.56,  'Lognormal', 'literature',    'Kumar et al 2009';                  % Checked
    '1/tau_m',  3.5,   NaN,   NaN,   'PERT',      'pct_variation', 'Balcan et al 2009';                 % Checked
    '1/tau_p',  1.5,   NaN,   NaN,   'PERT',      'pct_variation', 'Balcan et al 2009';                 % Checked
    '1/tau_h',  NaN,   NaN,   NaN,   'None',      'calculated',    '(T1 .* P1 + T2 .* P2)./(P1 + P2) - 1/phi_H - 1/tau_p'; % Checked
    'T1',       NaN,   NaN,   NaN,   'None',      'calculated',    'D1 + 1/phi_H';                      % Checked
    'T2',       NaN,   NaN,   NaN,   'None',      'calculated',    'D2 + 1/phi_H';                      % Checked
    'T3',       NaN,   NaN,   NaN,   'None',      'calculated',    '1/tau_m + 1/phi_H';                 % Checked
    'P1',       0.003, 0.001, 0.005, 'Beta',      'literature',    'Tuite et al 2010';                  % Checked
    'P2',       NaN,   NaN,   NaN,   'None',      'calculated',    'ps - P1';                           % Checked
    'P3',       NaN,   NaN,   NaN,   'None',      'calculated',    '1 - ps';                            % Checked
    'D1',       14.0,  12.43, 15.57, 'Lognormal', 'literature',    'Kumar et al 2009';                  % Checked
    'D2',       6.5,   NaN,   NaN,   'PERT',      'pct_variation', 'Balcan et al 2009';                 % Checked
    'D3',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D4',       NaN,   NaN,   NaN,   'None',      'None',          'None'                               % Checked
};

% Virus 2 = 'Ebola'
v2 = {
    'R0',       1.95,  1.74,  2.15,  'PERT',      'literature',    'Muzembo et al 2024';                % Checked
    'ps',       NaN,   NaN,   NaN,   'None',      'calculated',    'P1 + P2';                           % Checked
    'pa',       0.6,   0.4,   0.8,   'Beta',      'literature',    'Kucharski et al 2015';              % Checked
    'k',        0,     0,     0,     'None',      'literature',    'Malvy et al 2019';                  % Checked   
    '1/delta',  9.7,   8.83,  10.57, 'Lognormal', 'literature',    'WHO team 2014';                     % Checked
    '1/gamma',  NaN,   NaN,   NaN,   'None',      'calculated',    'T1 .* P1 + T2 .* P2 + T3 .* P3';    % Checked
    '1/phi_H',  3.2,   1.8,   4.6,   'Lognormal', 'literature',    'Kucharski et al 2015';              % Checked
    '1/tau_m',  NaN,   NaN,   NaN,   'None',      'calculated',    'T3 - 1/phi_H';                      % Checked
    '1/tau_p',  NaN,   NaN,   NaN,   'None',      'calculated',    'D4 - 1/phi_H';                      % Checked
    '1/tau_h',  NaN,   NaN,   NaN,   'None',      'calculated',    '(T1 .* P1 + T2 .* P2)./(P1 + P2) - 1/phi_H - 1/tau_p'; % Checked
    'T1',       7.5,   6.95,  8.05,  'Lognormal', 'literature',    'WHO team 2014';                     % Checked
    'T2',       NaN,   NaN,   NaN,   'None',      'calculated',    '(D3 .*(P2 + P3) - T3 .* P3) ./ P2'; % Checked
    'T3',       12,    NaN,   NaN,   'PERT',      'pct_variation', 'Malvy et al 2014'                   % Checked
    'P1',       0.708, 0.686, 0.728, 'Beta',      'literature',    'WHO team 2014';                     % Checked
    'P2',       NaN,   NaN,   NaN,   'None',      'calculated',    '1 - P1 - P3';                       % Checked
    'P3',       0.111, NaN,   NaN,   'PERT',      'pct_variation', 'Timothy et al 2019';                % Checked
    'D1',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D2',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D3',       16.4,  15.62, 17.18, 'Lognormal', 'literature',    'WHO team 2014';                     % Checked
    'D4',       7,     NaN,   NaN,   'PERT',      'pct_variation', 'Malvy et al 2014'                   % Checked
};

% Virus 3 = 'SARS2'
v3 = {
    'R0',       2.68,  2.47,  2.86,  'PERT',      'literature',    'Wu et al 2020';                     % Checked
    'ps',       NaN,   NaN,   NaN,   'None',      'calculated',    'P1 + P2';                           % Checked
    'pa',       0.23,  0.14,  0.42,  'Beta',      'literature',    'Hao et al 2020';                    % Checked
    'k',        0.125, 0,     0.25,  'Uniform',   'literature',    'Prem et al 2020';                   % Checked   
    '1/delta',  6.4,   5.6,   7.7,   'Lognormal', 'literature',    'Backer et al 2020';                 % Checked
    '1/gamma',  NaN,   NaN,   NaN,   'None',      'calculated',    'T1 .* P1 + T2 .* P2 + T3 .* P3';    % Checked
    '1/phi_H',  6.5,   6.15,  6.85,  'Lognormal', 'literature',    'Kraemer et al 2020';                % Checked
    '1/tau_m',  NaN,   NaN,   NaN,   'None',      'calculated',    'T3 - 1/phi_H';                      % Checked
    '1/tau_p',  NaN,   NaN,   NaN,   'None',      'calculated',    'D4 - 1/phi_H';                      % Checked
    '1/tau_h',  NaN,   NaN,   NaN,   'None',      'calculated',    '(T1 .* P1 + T2 .* P2)./(P1 + P2) - 1/phi_H - 1/tau_p'; % Checked
    'T1',       24.0,  NaN,   NaN,   'PERT',      'pct_variation', 'Reddy et al 2020';                  % Checked
    'T2',       20.6,  NaN,   NaN,   'PERT',      'pct_variation', 'Reddy et al 2020';                  % Checked
    'T3',       10.0,  NaN,   NaN,   'PERT',      'pct_variation', 'Reddy et al 2020';                  % Checked
    'P1',       0.038, NaN,   NaN,   'PERT',      'pct_variation', 'WHO-China Joint Mission 2020';      % Checked
    'P2',       0.162, NaN,   NaN,   'PERT',      'pct_variation', 'WHO-China Joint Mission 2020';      % Checked
    'P3',       NaN,   NaN,   NaN,   'None',      'calculated',    '1 - P1 - P2';                       % Checked
    'D1',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D2',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D3',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D4',       8.0,   7.48,  8.52,  'Lognormal', 'literature',    'Sisay et al 2022'                   % Checked
};

% Virus 4 = 'SARS1'
v4 = {
    'R0',       2.70,  2.20,  3.70,  'PERT',      'literature',    'Riley et al 2003';                  % Checked
    'ps',       NaN,   NaN,   NaN,   'None',      'calculated',    'P1 + P2';                           % Checked
    'pa',       0.6,   0.4,   0.8,   'Beta',      'assumption',    'Same as Ebola';                     % Checked
    'k',        0.05,  0,     0.10,  'Uniform',   'literature',    'Lloyd et al 2003';                  % Checked   
    '1/delta',  6.37,  5.29,  7.75,  'Lognormal', 'literature',    'Donnelly et al 2004';               % Checked
    '1/gamma',  NaN,   NaN,   NaN,   'None',      'calculated',    'T1 .* P1 + T2 .* P2 + T3 .* P3';    % Checked
    '1/phi_H',  3.45,  2.0,   4.9,   'Lognormal', 'literature',    'Anderson et al 2004';               % Checked
    '1/tau_m',  NaN,   NaN,   NaN,   'None',      'calculated',    'T3 - 1/phi_H';                      % Checked
    '1/tau_p',  3.0,   2.0,   4.0,   'Lognormal', 'literature',    'Tsang et al 2004';                  % Checked
    '1/tau_h',  NaN,   NaN,   NaN,   'None',      'calculated',    '(T1 .* P1 + T2 .* P2)./(P1 + P2) - 1/phi_H - 1/tau_p'; % Checked
    'T1',       23.7,  22.0,  25.3,  'Lognormal', 'literature',    'Leung et al 2004';                  % Checked
    'T2',       NaN,   NaN,   NaN,   'None',      'calculated',    '(D3 .*(P2 + P3) - T3 .* P3) ./ P2'; % Checked
    'T3',       14.0,  NaN,   NaN,   'PERT',      'pct_variation', 'Schneider et al 2012';              % Checked
    'P1',       0.172, NaN,   NaN,   'PERT',      'pct_variation', 'Leung et al 2004';                  % Checked
    'P2',       NaN,   NaN,   NaN,   'None',      'calculated',    '1 - P1 - P3';                       % Checked
    'P3',       0.36,  NaN,   NaN,   'PERT',      'pct_variation', 'Tsui et al 2003';                   % Checked
    'D1',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked
    'D2',       NaN,   NaN,   NaN,   'None',      'None',          'None';                              % Checked 
    'D3',       26.5,  25.8,  27.2,  'Lognormal', 'literature',    'Leung et al 2004';                  % Checked
    'D4',       NaN,   NaN,   NaN,   'None',      'None',          'None'                               % Checked 
};

%% S1.2 Set simulation scenarios
% Set population size, time grid, hospital and facility capacities,
% and parameter grids for sensitivity and hypothetical-pathogen analyses.
% Population, initial conditions, and simulation time
Pop = 100000;                      % Total population
dt = 1/24;                         % One-hour time step in days
Ini_E = 20;                        % Initial exposed count E0; sensitivity tested separately
validateattributes(Ini_E,{'numeric'},{'scalar','integer','positive','<=',Pop});
t = 0:dt:100;                      % 100 elapsed days, including the initial state
y0 = [Pop - Ini_E, Ini_E, zeros(1,9)];
% State order: S, E, U, A, F1, F2, F3, H1, H2, H3, R

% Hospital and temporary-facility capacity
Cap_H = [57, 140, 283, 446, 736];  % Hospital beds per 100,000 population
baseline_occupancy = 0.714;        % Reference occupancy for fixed-input comparisons
occupancy_spec = struct('lower',.40,'upper',.95,'mean',baseline_occupancy, ...
    'concentration',6,'seed',271127); % Bounded Beta uncertainty assumption; not a global empirical fit
fc_impl_prop = [0:0.04:0.48, 0.5]; % Facility beds relative to total hospital beds

% Representative sensitivity scenarios
representative_h_indices = [1,1,5,2]; % H1N1pdm09, Ebola, SARS-CoV-2, SARS-CoV-1
alternative_occupancy_concentration = 3; % Same bounds and mean; greater uncertainty
initialization_settings = [100000,5;100000,40;50000,10;200000,40]; % Columns: population, exposed

% Parameter-sampling settings
NS = 10000;                       % Parameter samples per pathogen
pct_variation = 0.20;             % PERT variation for parameters without bounds
viruses = {v1, v2, v3, v4};
virus_names = {'Flu', 'Ebola', 'SARS2', 'SARS1'};

% Sensitivity and hypothetical-pathogen scenarios
pa_baseline = 0.23;               % Ascertainment reference for sensitivity analysis
t_care_baseline = 6.5;            % Care-seeking reference in days
pa_range = sort([0:0.05:1, pa_baseline]);
t_care_range = 1:0.5:7;
R0_values = linspace(1.25, 3.70, 10);
ps_values = linspace(0.038, 0.967, 10); % Proportion severe

%% S1.3 Sample valid parameters
% Sample parameter tuples, calculate derived quantities, and reject
% invalid combinations; retain rejection counts and construct hybrid samples.
% Generate parameter samples in memory from S1 definitions
% The random seed in S0 controls reproducibility; no parameter MAT is read or written.
fprintf('Generating parameter samples for %d pathogens with NS=%d...\n', numel(viruses), NS);
% SARS2 samples must support every care-seeking time in the sensitivity grid.
care_grid_max = [NaN,NaN,max(t_care_range),NaN];
Par_profile = sample_parameters(viruses, virus_names, NS, pct_variation,true,care_grid_max);
sampling_audit = cellfun(@(p) struct('name',p.name,'accepted',p.n_samples, ...
    'rejected',p.rejected_draws,'rounds',p.repair_rounds, ...
    'care_grid_max',p.care_grid_max),Par_profile);
baseline_matrix = [Par_profile{1}.baseline(1:10), ...
                   Par_profile{2}.baseline(1:10), ...
                   Par_profile{3}.baseline(1:10), ...
                   Par_profile{4}.baseline(1:10)];
HybridVirus = sample_hybrid_parameters(baseline_matrix, virus_names, NS);
Par_profile{5} = HybridVirus;

% Display sampling results
for i = 1:length(Par_profile)
    fprintf('\n=== %s ===\n', Par_profile{i}.name);
    disp(Par_profile{i});
end

%% S2. Load or simulate results
% Reuse a complete matching result before scheduling any new simulations.
if RUN_FIG3_ONLY
    parameter_inputs=struct('samples',{cellfun(@(p)p.samples,Par_profile(1:4),'UniformOutput',false)}, ...
        'y0',y0,'Cap_H',Cap_H,'sampling_audit',sampling_audit, ...
        'model_revision','20261125_competing_exits_v1','occupancy_spec',occupancy_spec);
    local_cluster=parcluster('Processes');
    settings=struct('NS',NS,'dt',dt,'F_ratios',fc_impl_prop,'process_seed',PROCESS_SEED, ...
        'initialization_settings',initialization_settings,'h_indices',representative_h_indices, ...
        'alternative_occupancy_concentration',alternative_occupancy_concentration, ...
        'workers',max(1,min(local_cluster.NumWorkers,feature('numcores')-2)));
    if FORCE_RERUN
        saved_result=''; %#ok<UNRCH> User-controlled rerun setting.
    else
        saved_result=find_matching_fig3_results(output_folder,parameter_inputs,settings);
    end
    if ~isempty(saved_result)
        fprintf('Reusing complete saved results: %s\n',saved_result);
        main_complete=true;initialization_complete=true;
    else
        warning('FCModel:LongRun','No matching complete results; fresh simulations can take many hours.');
        process_folder=fullfile(output_folder,'process',sprintf('seed%d_NS%d',PROCESS_SEED,NS));
        if FORCE_RERUN
            process_folder=[process_folder,'_',char(datetime('now','Format','yyyyMMdd_HHmmss'))]; %#ok<UNRCH> User-controlled rerun setting.
        end
        main_result=run_fig3_analysis(parameter_inputs,settings,fullfile(process_folder,'Fig3'));
        main_complete=isfile(main_result);initialization_complete=false;
        if main_complete
            init_result=run_initialization_analysis(parameter_inputs,settings,fullfile(process_folder,'Initialization'));
            initialization_complete=isfile(init_result);
        end
    end
else
fprintf('==================== Combined Analysis Started ====================\n'); %#ok<UNRCH> Legacy full-model path when RUN_FIG3_ONLY=false.
fprintf('Date: %s\n\n', char(datetime('now','Format','dd-MMM-yyyy HH:mm:ss')));

% Reuse only complete results matching this code revision and all run inputs.
run_config=struct('revision','20261127_independent_trajectories_v2','NS',NS, ...
    'process_seed',PROCESS_SEED,'random_method','independent_trajectory_streams','transition_method','euler_multinomial_competing_v1','parameter_seed',PARAMETER_SEED,'viruses',{viruses}, ...
    'pct_variation',pct_variation,'Pop',Pop,'y0',y0,'t',t,'dt',dt, ...
    'Cap_H',Cap_H,'baseline_occupancy',baseline_occupancy, ...
    'fc_impl_prop',fc_impl_prop,'pa_range',pa_range,'t_care_range',t_care_range, ...
    'pa_baseline',pa_baseline,'t_care_baseline',t_care_baseline, ...
    'R0_values',R0_values,'ps_values',ps_values);
RUN_SIMULATION=true;
cached_path='';
if ~FORCE_RERUN
    candidates=dir(fullfile(output_folder,'**','fc_model_result_*.mat'));
    [~,cache_order]=sort([candidates.datenum],'descend');
    for cache_idx=cache_order
        candidate_path=fullfile(candidates(cache_idx).folder,candidates(cache_idx).name);
        try
            candidate=load(candidate_path);
            required_fields={'Fig3_results','Fig4_results','FigS3_results','run_config'};
            if all(isfield(candidate,required_fields)) && isequaln(candidate.run_config,run_config) && ...
                    isequal(size(candidate.Fig3_results),[4,5]) && ...
                    isequal(size(candidate.Fig4_results),[numel(pa_range),numel(t_care_range)]) && ...
                    isequal(size(candidate.FigS3_results),[numel(R0_values),numel(ps_values)]) && ...
                    all(~cellfun(@isempty,candidate.Fig3_results(:))) && ...
                    all(~cellfun(@isempty,candidate.Fig4_results(:))) && ...
                    all(~cellfun(@isempty,candidate.FigS3_results(:)))
                cached_results=candidate;cached_path=candidate_path;
                RUN_SIMULATION=false;break;
            end
        catch cache_error
            warning('FCModel:UnreadableCache','Skipped %s: %s',candidate_path,cache_error.message);
        end
    end
end
if RUN_SIMULATION
    warning('FCModel:LongRun', ...
        ['No matching completed results found, or FORCE_RERUN is enabled. ', ...
         'Starting the full simulation: this can take many hours. ', ...
         'Runtime depends on the scenario grid, replication count, and available workers.']);
end
if RUN_SIMULATION
    % ========== FIGURE 3: Main Simulation (4 viruses × 5 capacities) ==========
    fprintf('========== FIGURE 3: Main Simulation ==========\n');
    fig3_start = tic;
    Fig3_results = cell(4, 5);          % {virus, capacity}
    
    for virus = 1:4
        fprintf('Processing Virus %d/4...\n', virus);
        Par_sam0 = Par_profile{virus}.samples;
        
        for th = 1:5
            H_cap = Cap_H(th) * (1 - baseline_occupancy);            % Traditional hospital capacity after reduction
            Results = zeros(length(fc_impl_prop), 13);  % 13-column result matrix
            
            for i = 1:length(fc_impl_prop)
                F_cap = Cap_H(th) * fc_impl_prop(i);    % fc hospital capacity
                XH1 = zeros(NS, 1);                     % Capacity exceedance indicator
                XH2 = zeros(NS, 1);                     % Total infected population
                
                % Parallel simulation over all parameter sets
                parfor Pnum = 1:NS
                    Par_row = Par_sam0(Pnum,:);
                    Par_bas0 = Par_row(1:10)';
                    X1 = independent_trajectory(t, y0, dt, H_cap, F_cap, Par_bas0, (((virus-1)*length(Cap_H)+(th-1))*length(fc_impl_prop)+(i-1))*NS+Pnum, PROCESS_SEED);
                    XH1(Pnum) = any(sum(X1(:, 8:10), 2) >= H_cap);  % H1+H2+H3 >= capacity
                    XH2(Pnum) = Pop - X1(end, 1);                   % Total infected = Pop - final S
                end
                
                % Calculate statistics
                p = mean(XH1);                                      % Probability of capacity exceedance
                CI = p + [-1.96, 1.96] * sqrt(p*(1-p)/NS);          % 95% CI for proportion
                inf_mean = mean(XH2,'omitnan');                     % Mean infected population
                inf_CI = prctile(XH2, [2.5, 97.5]);                 % Outcome percentile range (not the mean Monte Carlo CI)
                
                if i == 1
                    % Reference group (FC = 0)
                    [p0, XH20, XH10] = deal(p, XH2, XH1);
                    Results(i, :) = [p, CI, inf_mean, inf_CI, zeros(1,6), fc_impl_prop(i)];
                else
                    % Difference from reference group
                    diff_p = p - p0;                               % Difference in probability
                    diff_CI = diff_p + [-1.96, 1.96] * std(XH1-XH10,0)/sqrt(NS);
                    diff_inf = mean(XH2 - XH20, 'omitnan');        % Mean difference in infected
                    diff_inf_CI = diff_inf + [-1.96,1.96]*std(XH2-XH20,0)/sqrt(NS);
                    Results(i, :) = [p, CI, inf_mean, inf_CI, diff_p, diff_CI, diff_inf, diff_inf_CI, fc_impl_prop(i)];
                end
            end
            Fig3_results{virus, th} = Results;
            save(fullfile(output_folder,'checkpoint_fig3.mat'),'Fig3_results','sampling_audit','-v7.3');
            fprintf('  Capacity %d/5 done\n', th);
        end
    end
    fprintf('Fig3 completed. Time: %.2f seconds\n\n', toc(fig3_start));
    
    % ========== FIGURE 4: Sensitivity Analysis (22×13 cell) ==========
    fprintf('========== FIGURE 4: Sensitivity Analysis ==========\n');
    fig4_start = tic;
    Par_sam0 = Par_profile{3}.samples;  % Use SARS2 parameters
    Fig4_results = cell(length(pa_range), length(t_care_range));  % 22×13 cell
    
    for i_pa = 1:length(pa_range)
        pa = pa_range(i_pa);
        for i_tc = 1:length(t_care_range)
            t_care = t_care_range(i_tc);
            
            % Results matrix: 4 rows (FC=0%, FC=50%) × 14 columns
            Results = zeros(4, 14);
            for i = 1:4  
                if i<=2
                    Cap_FH = Cap_H(3); % Use median capacity (283 beds) 
                    fc_prop = (i - 1) * 0.5;
                else
                    Cap_FH = Cap_H(5); % Use median capacity (736 beds)
                    fc_prop = (i - 3) * 0.5;
                end
                
                H_cap = Cap_FH * (1 - baseline_occupancy);     
                F_cap = Cap_FH * fc_prop;
                XH1     = zeros(NS, 1);
                XH2     = zeros(NS, 1);
                parfor Pnum = 1:NS
                    Par_row = Par_sam0(Pnum,:);
                    Par_bas0 = Par_row(1:10)';
                    % Extract additional parameters for sensitivity analysis
                    T1 = Par_row(11); T2 = Par_row(12); T3 = Par_row(13);
                    P1 = Par_row(14); P2 = Par_row(15); D4 = Par_row(20);
                    
                    % Calculate derived parameters
                    tau_m = T3 - t_care;
                    tau_p = D4 - t_care;
                    tau_h = (T1*P1 + T2*P2)/(P1 + P2) - t_care - tau_p;
                    
                    % Update parameters: pa, t_care, tau_m, tau_p, tau_h
                    if ~(pa == pa_baseline && t_care == t_care_baseline)
                        Par_bas0([3, 7:10]) = [pa, t_care, tau_m, tau_p, tau_h];
                    end
                    X1 = independent_trajectory(t, y0, dt, H_cap, F_cap, Par_bas0, 100000000+(((i_pa-1)*length(t_care_range)+(i_tc-1))*4+(i-1))*NS+Pnum, PROCESS_SEED);
                    XH1(Pnum) = any(sum(X1(:, 8:10), 2) >= H_cap);
                    XH2(Pnum) = Pop - X1(end, 1);
                end
                
                % Calculate statistics
                p  = mean(XH1);
                CI = p + [-1.96, 1.96] * sqrt(p*(1-p)/NS);
                inf_mean = mean(XH2,'omitnan');
                inf_CI = prctile(XH2, [2.5, 97.5]);
                
                if fc_prop == 0
                    % Reference group (FC = 0)
                    [p0, XH20, XH10] = deal(p, XH2, XH1);
                    Results(i, :) = [p, CI, inf_mean, inf_CI, zeros(1,6), fc_prop, Cap_FH];
                else
                    % Difference from reference (FC=50% vs FC=0%)
                    diff_p = p - p0;
                    diff_CI = diff_p + [-1.96, 1.96] * std(XH1-XH10,0)/sqrt(NS);
                    diff_inf = mean(XH2 - XH20, 'omitnan');
                    diff_inf_CI = diff_inf + [-1.96,1.96]*std(XH2-XH20,0)/sqrt(NS);
                    Results(i, :) = [p, CI, inf_mean, inf_CI, diff_p, diff_CI, diff_inf, diff_inf_CI, fc_prop, Cap_FH];
                end
            end
            Fig4_results{i_pa, i_tc} = Results;
        end
        fprintf('pa = %.2f done (%d/%d)\n', pa, i_pa, length(pa_range));
        save(fullfile(output_folder,'checkpoint_fig4.mat'),'Fig4_results','sampling_audit','-v7.3');
    end
    fprintf('Fig4 completed. Time: %.2f seconds\n\n', toc(fig4_start));

    % ========== FIGURE S3: Unknown Virus Analysis (10×10 cell) ==========
    fprintf('========== FIGURE S3: Unknown Virus Analysis ==========\n');
    figS3_start = tic;

    Par_sam0 = Par_profile{3}.samples;       % Use SARS2 as template
    FigS3_results = cell(length(R0_values), length(ps_values));  % 10×10 cell
    
    for i_R0 = 1:length(R0_values)
        R0 = R0_values(i_R0);
        for i_ps = 1:length(ps_values)
            ps = ps_values(i_ps);
            
            % Results matrix: 4 rows (FC=0%, FC=50%) × 14 columns
            Results = zeros(4, 14);
            for i = 1:4  
                if i<=2
                    Cap_FH = Cap_H(3); % Use median capacity (283 beds) 
                    fc_prop = (i - 1) * 0.5;
                else
                    Cap_FH = Cap_H(5); % Use median capacity (736 beds)
                    fc_prop = (i - 3) * 0.5;
                end
                
                H_cap = Cap_FH * (1 - baseline_occupancy);     
                F_cap = Cap_FH * fc_prop;
                XH1     = zeros(NS, 1);
                XH2     = zeros(NS, 1);
                
                parfor Pnum = 1:NS
                    Par_row = Par_sam0(Pnum,:);
                    Par_bas0 = Par_row(1:10)';
                    % Update R0 and ps for unknown virus scenario 
                    Par_bas0(1) = R0;  % Set R0
                    Par_bas0(2) = ps;  % Set proportion severe
                    X1 = independent_trajectory(t, y0, dt, H_cap, F_cap, Par_bas0, 200000000+(((i_R0-1)*length(ps_values)+(i_ps-1))*4+(i-1))*NS+Pnum, PROCESS_SEED);
                    XH1(Pnum) = any(sum(X1(:, 8:10), 2) >= H_cap);
                    XH2(Pnum) = Pop - X1(end, 1);
                end
                
                % Calculate statistics
                p = mean(XH1);
                CI = p + [-1.96, 1.96] * sqrt(p*(1-p)/NS);
                inf_mean = mean(XH2,'omitnan');
                inf_CI = prctile(XH2, [2.5, 97.5]);
                
                if fc_prop == 0
                    % Reference group (FC = 0)
                    [p0, XH20, XH10] = deal(p, XH2, XH1);
                    Results(i, :) = [p, CI, inf_mean, inf_CI, zeros(1,6), fc_prop, Cap_FH];
                else
                    % Difference from reference (FC=50% vs FC=0%)
                    diff_p = p - p0;
                    diff_CI = diff_p + [-1.96, 1.96] * std(XH1-XH10,0)/sqrt(NS);
                    diff_inf = mean(XH2 - XH20, 'omitnan');
                    diff_inf_CI = diff_inf + [-1.96,1.96]*std(XH2-XH20,0)/sqrt(NS);
                    Results(i, :) = [p, CI, inf_mean, inf_CI, diff_p, diff_CI, diff_inf, diff_inf_CI, fc_prop, Cap_FH];
                end
            end
            FigS3_results{i_R0, i_ps} = Results;
        end
        fprintf('R0 = %.2f done (%d/%d)\n', R0, i_R0, length(R0_values));
        save(fullfile(output_folder,'checkpoint_figS3.mat'),'FigS3_results','sampling_audit','-v7.3');
    end
    fprintf('FigS3 completed. Time: %.2f seconds\n\n', toc(figS3_start));
    
    % ========== Save All Results ==========
    timestamp = char(datetime('now','Format','yyyyMMdd_HHmmss')); 
    filename  = sprintf('fc_model_result_%s.mat', timestamp);
    save_path = fullfile(output_folder, filename);
    result_revision = '20261125_competing_exits_v1';
    save(save_path, 'Fig3_results', 'Fig4_results', 'FigS3_results', 'result_revision', 'sampling_audit', 'PROCESS_SEED', 'run_config', '-v7.3');

    total_time = toc(start_time);
    fprintf('\n==================== ALL COMPLETED ====================\n');
    fprintf('Results saved to: %s\n', save_path);
    fprintf('Total run time: %.2f seconds (%.2f minutes)\n', total_time, total_time/60);
    
else
    fprintf('Loading matching results: %s\n',cached_path);
    Fig3_results=cached_results.Fig3_results;
    Fig4_results=cached_results.Fig4_results;
    FigS3_results=cached_results.FigS3_results;
end

end

%% S3. Export tables and figures
% Regenerate Excel and PNG outputs without rewriting a matching saved MAT file.
if RUN_FIG3_ONLY
    if main_complete&&initialization_complete
        if ~isempty(saved_result)
            export_fig3_results({saved_result},output_folder,false);
        else
            export_fig3_results({main_result},output_folder,true);
            temporary_result=fullfile(output_folder,'Fig3_Merged_Results.mat');
            export_initialization_results(init_result,temporary_result,output_folder);
            dated_name=sprintf('FC_model_results_seed%d_%s.mat',PROCESS_SEED,char(datetime('now','Format','yyyyMMdd')));
            saved_result=fullfile(output_folder,dated_name);
            if isfile(saved_result)
                saved_result=fullfile(output_folder,sprintf('FC_model_results_seed%d_%s.mat',PROCESS_SEED, ...
                    char(datetime('now','Format','yyyyMMdd_HHmmss'))));
            end
            movefile(temporary_result,saved_result,'f');
        end
        fprintf('Results ready in %s\nSaved results: %s\n',output_folder,saved_result);
    else
        fprintf('Stopped after saving a block. Remove STOP_AFTER_BLOCK and rerun to continue.\n');
    end
else

% Write Table1, Table2, and TableS to separate Excel worksheets, then
% export the analysis figures and hybrid-parameter distributions as PNGs.
% Export tables before plotting; each table has its own worksheet.
[table1,table2,tableS]=generate_result_tables(Fig3_results); %#ok<UNRCH> Optional legacy analysis setting.
excel_path=fullfile(output_folder,'FC_Model_Tables.xlsx');
headers={'Hospital capacity / pathogen','FC 0%','FC 8%','FC 16%','FC 32%','FC 50%'};
row_labels=cell(25,1);
for capacity_idx=1:5
    row_labels{(capacity_idx-1)*5+1}=sprintf('%g hospital beds per 100,000',Cap_H(capacity_idx));
    row_labels((capacity_idx-1)*5+(2:5))=virus_names(:);
end
writecell([headers;row_labels,table1],excel_path,'Sheet','Table1','UseExcel',false,'WriteMode','overwritesheet');
writecell([headers;row_labels,table2],excel_path,'Sheet','Table2','UseExcel',false,'WriteMode','overwritesheet');
writecell([headers;row_labels,tableS],excel_path,'Sheet','TableS','UseExcel',false,'WriteMode','overwritesheet');
fprintf('Tables saved to: %s\n',excel_path);
fig_S2 = plot_hybrid_virus_histograms(HybridVirus);
exportgraphics(fig_S2, fullfile(output_folder,'Hybrid_Virus_Histograms.png'),'Resolution',300);
fig3 = plot_overload_curves(Fig3_results);
exportgraphics(fig3, fullfile(output_folder,'Fig3.png'),'Resolution',300);
fig3s = plot_overload_probability_bars(Fig3_results);
exportgraphics(fig3s, fullfile(output_folder,'Fig3_Overload_Bars.png'),'Resolution',300);
fig4 = plot_sensitivity_heatmap(Fig4_results, pa_range, t_care_range, ...
    pa_baseline, t_care_baseline);
exportgraphics(fig4, fullfile(output_folder,'Fig4.png'),'Resolution',300);
figS3 = plot_hypothetical_pathogen_results(FigS3_results, R0_values, ps_values);
exportgraphics(figS3, fullfile(output_folder,'FigS3.png'),'Resolution',300);


end

%% S4. Local functions
% All calculation, simulation and export functions are defined in this file.

%% S4.1 Calculate and sample parameters

function [alpha, beta] = calculate_beta_parameters(mu, L, U)
    % Estimate standard deviation from range (assuming normal approximation)
    sigma = (U - L) / 3.92;
    % Method of moments for Beta distribution
    scale = mu * (1 - mu) / sigma^2 - 1;
    alpha = mu * scale;
    beta = (1 - mu) * scale;
end

function samples = calculate_derived_parameters(samples, param_names, calc_indices, calc_formulas)
% PROCESS_CALCULATED_PARAMS Process calculated parameters with dependency sorting

    n_params = length(param_names);
    n_calc = length(calc_indices);
    
    % Create mapping from parameter name to column index
    param_to_idx = containers.Map(param_names, 1:n_params);
    
    % Step 1: Extract dependencies for each calculated parameter
    deps = cell(n_calc, 1);
    for i = 1:n_calc
        formula = calc_formulas{i};
        
        % Extract dependencies by matching parameter names exactly
        % Instead of regex, check each parameter name against the formula
        deps{i} = {};
        for j = 1:length(param_names)
            param_name = param_names{j};
            % Check if parameter name appears in formula (as whole word)
            % Use regexp with word boundaries
            pattern = ['\<', regexptranslate('escape', param_name), '\>'];
            if ~isempty(regexp(formula, pattern, 'once'))
                deps{i}{end+1} = param_name;
            end
        end
        
        % Debug: print dependencies
        if ~isempty(deps{i})
            fprintf('    %s depends on: %s\n', param_names{calc_indices(i)}, strjoin(deps{i}, ', '));
        else
            fprintf('    %s depends on: (no dependencies found)\n', param_names{calc_indices(i)});
        end
    end
    
    % Step 2: Topological sort
    order = [];
    remaining = 1:n_calc;
    max_iter = n_calc * n_calc;
    iter = 0;
    
    while ~isempty(remaining) && iter < max_iter
        iter = iter + 1;
        found = false;
        
        for i = 1:length(remaining)
            idx = remaining(i);
            p_idx = calc_indices(idx);
            
            % Check if all dependencies are ready
            all_ready = true;
            for j = 1:length(deps{idx})
                dep_name = deps{idx}{j};
                
                % Find parameter index
                if param_to_idx.isKey(dep_name)
                    dep_param_idx = param_to_idx(dep_name);
                    
                    % Check if dependency is a calculated parameter
                    dep_calc_pos = find(calc_indices == dep_param_idx);
                    
                    if ~isempty(dep_calc_pos)
                        % Dependency is calculated - check if already processed
                        if ~ismember(dep_calc_pos, order)
                            all_ready = false;
                            break;
                        end
                    end
                else
                    warning('  Parameter "%s" not found for formula of %s', ...
                        dep_name, param_names{p_idx});
                    all_ready = false;
                    break;
                end
            end
            
            if all_ready
                order = [order, idx]; %#ok<AGROW> Small bounded parameter-dependency list.
                remaining(i) = [];
                found = true;
                break;
            end
        end
        
        if ~found && ~isempty(remaining)
            warning('  Circular dependency detected. Processing remaining in order:');
            for i = 1:length(remaining)
                fprintf('    %s\n', param_names{calc_indices(remaining(i))});
            end
            order = [order, remaining]; %#ok<AGROW> Small bounded parameter-dependency list.
            break;
        end
    end
    
    % Step 3: Print calculation order
    fprintf('  Calculation order:\n');
    for i = 1:length(order)
        fprintf('    %d. %s\n', i, param_names{calc_indices(order(i))});
    end
    
    % Step 4: Compile and execute in sorted order
    for i = 1:length(order)
        idx = order(i);
        p_idx = calc_indices(idx);
        formula = calc_formulas{idx};
        param_name = param_names{p_idx};
        
        % Replace parameter names with sample column references
        processed = formula;
        for j = 1:n_params
            param_name_j = param_names{j};
            % Escape special regex characters in parameter name
            escaped_name = regexptranslate('escape', param_name_j);
            pattern = ['\<', escaped_name, '\>'];
            replacement = sprintf('samples(:, %d)', j);
            processed = regexprep(processed, pattern, replacement);
        end
        
        % Ensure element-wise operations
        processed = strrep(processed, '^', '.^');
        
        % Create and execute function
        try
            func = str2func(['@(samples) ', processed]);
            result = func(samples);
            
            % Validate result
            if size(result, 1) == size(samples, 1)
                samples(:, p_idx) = result;
                fprintf('    ✓ %s = %s\n', param_name, formula);
            else
                warning('  Dimension mismatch for %s: got %d, expected %d', ...
                    param_name, size(result, 1), size(samples, 1));
                samples(:, p_idx) = NaN(size(samples, 1), 1);
            end
            
        catch ME
            warning('  Error calculating %s: %s', param_name, ME.message);
            samples(:, p_idx) = NaN(size(samples, 1), 1);
        end
    end
end

function [mu_log, sigma_log] = calculate_lognormal_parameters(mean_val, L, U)
    % LOGNORMAL2PARAMS Convert mean and 95% CI to lognormal distribution parameters
    % Input:
    %   mean_val - mean on original scale
    %   L        - lower bound of 95% CI
    %   U        - upper bound of 95% CI
    % Output:
    %   mu_log   - mean of log-transformed distribution
    %   sigma_log - standard deviation of log-transformed distribution
    
    % Estimate sigma on log scale from 95% CI
    sigma_log = (log(U) - log(L)) / 3.92;
    
    % Calculate mu on log scale
    % For lognormal: mean = exp(mu_log + sigma_log^2/2)
    % Therefore: mu_log = log(mean_val) - sigma_log^2/2
    mu_log = log(mean_val) - 0.5 * sigma_log^2;
end

function NewVirus = sample_hybrid_parameters(virus_data, virus_names, n_samples)
% SAMPLE_HYBRID_PARAMETERS Generate PERT samples from 4 existing viruses to create a hybrid virus
%   NewVirus = SAMPLE_HYBRID_PARAMETERS(virus_data, virus_names, n_samples)
%   takes baseline values from 4 viruses for each parameter, treats them as 
%   min, max, and mode (from 4 values), and generates PERT distribution samples.
%
%   Inputs:
%       virus_data   - 10x4 matrix, each column is a virus, each row is a parameter
%       virus_names  - Cell array of 4 virus names
%       n_samples    - Number of samples to generate
%
%   Outputs:
%       NewVirus     - Struct containing sampling results for the hybrid virus

    % Input validation
    [n_params, n_viruses] = size(virus_data);
    assert(n_viruses == 4, 'Input matrix must have exactly 4 columns (4 viruses)');
    assert(length(virus_names) == 4, 'virus_names must have 4 elements');
    
    % Initialize output
    NewVirus = struct();
    NewVirus.name = 'Hybrid_Virus';
    NewVirus.source_viruses = virus_names;
    NewVirus.n_samples = n_samples;
    NewVirus.sampling_date = char(datetime('now','Format','dd-MMM-yyyy HH:mm:ss'));
    
    % Store parameter names (assuming same order as original)
    param_names = {'R0', 'ps', 'pa', 'k', '1/delta', '1/gamma', ...
                   '1/phi_H', '1/tau_m', '1/tau_p', '1/tau_h'};
    NewVirus.param_names = param_names;
    
    % Store baseline matrix (original values from 4 viruses)
    NewVirus.baseline_matrix = virus_data;  % 10x4 matrix
    NewVirus.baseline_source = sprintf('Values from %s, %s, %s, %s', virus_names{:});
    
    % Initialize storage for PERT parameters and samples
    pert_min = zeros(n_params, 1);
    pert_max = zeros(n_params, 1);
    pert_mode = zeros(n_params, 1);
    pert_samples = zeros(n_params, n_samples);
    pert_alpha = zeros(n_params, 1);
    pert_beta = zeros(n_params, 1);
    
    lambda = 4;  % Standard PERT shape parameter
    
    % Generate PERT samples for each parameter
    for i = 1:n_params
        % Get 4 values from 4 viruses for current parameter
        values = virus_data(i, :);
        
        % Sort to identify min, max, and mode (use middle two for mode)
        sorted_vals = sort(values);
        min_val = sorted_vals(1);
        max_val = sorted_vals(4);
        mode_val = mean(sorted_vals(2:3));  % Average of middle two values
        
        % Store PERT parameters
        pert_min(i) = min_val;
        pert_max(i) = max_val;
        pert_mode(i) = mode_val;
        
        % Calculate Beta distribution shape parameters
        pert_alpha(i) = 1 + lambda * (mode_val - min_val) / (max_val - min_val);
        pert_beta(i) = 1 + lambda * (max_val - mode_val) / (max_val - min_val);
        
        % Generate samples: Beta -> scale to [min, max]
        beta_samples = betarnd(pert_alpha(i), pert_beta(i), [1, n_samples]);
        pert_samples(i, :) = min_val + (max_val - min_val) * beta_samples;
    end
    
    % Store PERT parameters
    NewVirus.pert_min = pert_min;
    NewVirus.pert_max = pert_max;
    NewVirus.pert_mode = pert_mode;
    NewVirus.pert_alpha = pert_alpha;
    NewVirus.pert_beta = pert_beta;
    NewVirus.lambda = lambda;
    
    % Store samples
    NewVirus.samples = pert_samples;  % n_params x n_samples
    
    % Calculate sample statistics
    NewVirus.sample_mean = mean(pert_samples, 2);
    NewVirus.sample_median = median(pert_samples, 2);
    NewVirus.sample_lower = prctile(pert_samples, 2.5, 2);
    NewVirus.sample_upper = prctile(pert_samples, 97.5, 2);
    
    % Create summary table
    summary_table = table(param_names', pert_min, pert_mode, pert_max, ...
        pert_alpha, pert_beta, NewVirus.sample_mean, ...
        NewVirus.sample_lower, NewVirus.sample_upper, ...
        'VariableNames', {'Parameter', 'Min', 'Mode', 'Max', ...
        'Alpha', 'Beta', 'Sample_Mean', 'Sample_Lower_2.5pct', 'Sample_Upper_97.5pct'});
    NewVirus.summary_table = summary_table;
    
    % Display summary
    fprintf('\n=== Hybrid Virus Created ===\n');
    fprintf('Source viruses: %s, %s, %s, %s\n', virus_names{:});
    fprintf('Number of parameters: %d\n', n_params);
    fprintf('Number of samples: %d\n', n_samples);
    fprintf('PERT shape parameter lambda: %.1f\n', lambda);
    disp(summary_table);
end

function Par_profile = sample_parameters(viruses, virus_names, NS, pct_variation, enforce_validity, care_grid_max)
% SAMPLE_PARAMETERS Generate parameter samples for multiple viruses
%   Par_profile = SAMPLE_PARAMETERS(viruses, virus_names, NS, pct_variation)
%   performs Monte Carlo sampling of parameters for each virus based on
%   specified distributions and calculates derived parameters.
%
%   Inputs:
%       viruses        - Cell array containing parameter data for each virus
%       virus_names    - Cell array of virus names
%       NS             - Number of samples to generate
%       pct_variation  - Percentage variation for PERT distributions without bounds
%
%   Outputs:
%       Par_profile    - Cell array of structures with sampling results

    if nargin < 5
        enforce_validity = true;
    end
    if nargin < 6
        care_grid_max = NaN(size(viruses));
    end
    % Initialize results container
    Par_profile = cell(length(viruses), 1);
    
    % Process each virus
    for v_idx = 1:length(viruses)
        fprintf('Processing %s...\n', virus_names{v_idx});
        virus_data = viruses{v_idx};
        n_params = size(virus_data, 1);
        
        % Extract parameter names
        param_names = virus_data(:, 1);
        
        % Initialize sampling results matrix
        samples = zeros(NS, n_params);
        
        % Store parameter metadata
        baseline_vals = zeros(n_params, 1);
        lower_vals = zeros(n_params, 1);
        upper_vals = zeros(n_params, 1);
        dist_vals = cell(n_params, 1);
        source_vals = cell(n_params, 1);
        note_vals = cell(n_params, 1);
        dist_params_vals = cell(n_params, 1);  % Store distribution parameters
        
        % Store sample statistics
        sample_mean_vals = zeros(n_params, 1);
        sample_lower_vals = zeros(n_params, 1);
        sample_upper_vals = zeros(n_params, 1);
        
        % Track calculated parameters
        calc_indices = [];
        calc_formulas = {};
        
        % Sample each parameter
        for p_idx = 1:n_params
            name     = param_names{p_idx};
            baseline = virus_data{p_idx, 2};
            lower    = virus_data{p_idx, 3};
            upper    = virus_data{p_idx, 4};
            dist     = virus_data{p_idx, 5};
            source   = virus_data{p_idx, 6};
            note     = virus_data{p_idx, 7};
            
            % Store metadata
            baseline_vals(p_idx) = baseline;
            dist_vals{p_idx} = dist;
            source_vals{p_idx} = source;
            note_vals{p_idx} = note;
            
            % Handle pct_variation source
            if strcmpi(source, 'pct_variation')
                lower_calc = baseline * (1 - pct_variation);
                upper_calc = baseline * (1 + pct_variation);
                lower_vals(p_idx) = lower_calc;
                upper_vals(p_idx) = upper_calc;
            else
                lower_vals(p_idx) = lower;
                upper_vals(p_idx) = upper;
            end
            
            % Case 1: PERT with lower & upper both available
            if strcmpi(dist, 'PERT') && ~isnan(lower_vals(p_idx)) && ~isnan(upper_vals(p_idx))
                dist_params_vals{p_idx} = sprintf('PERT (%.3f, %.3f, %.3f)', baseline, lower_vals(p_idx), upper_vals(p_idx));
                samples(:, p_idx) = sample_pert(baseline, lower_vals(p_idx), upper_vals(p_idx), NS);
                continue;
            end
            
            % Case 2: PERT with NaN lower & upper (use pct_variation)
            if strcmpi(dist, 'PERT') && (isnan(lower) || isnan(upper))
                lower_calc = baseline * (1 - pct_variation);
                upper_calc = baseline * (1 + pct_variation);
                lower_vals(p_idx) = lower_calc;
                upper_vals(p_idx) = upper_calc;
                dist_params_vals{p_idx} = sprintf('PERT (%.3f, %.3f, %.3f)', baseline, lower_calc, upper_calc);
                samples(:, p_idx) = sample_pert(baseline, lower_calc, upper_calc, NS);
                continue;
            end
            
            % Case 3: Beta distribution
            if strcmpi(dist, 'Beta')
                [alpha, beta] = calculate_beta_parameters(baseline, lower_vals(p_idx), upper_vals(p_idx));
                dist_params_vals{p_idx} = sprintf('Beta (%.3f, %.3f)', alpha, beta);
                samples(:, p_idx) = betarnd(alpha, beta, NS, 1);
                continue;
            end
            
            % Case 4: Lognormal with lower & upper both available
            if strcmpi(dist, 'Lognormal') && ~isnan(lower_vals(p_idx)) && ~isnan(upper_vals(p_idx))
                [mu_log, sigma_log] = calculate_lognormal_parameters(baseline, lower_vals(p_idx), upper_vals(p_idx));
                dist_params_vals{p_idx} = sprintf('Lognormal (%.3f, %.3f)', mu_log, sigma_log);
                samples(:, p_idx) = lognrnd(mu_log, sigma_log, NS, 1);
                continue;
            end
            
            % Case 5: Uniform distribution
            if strcmpi(dist, 'Uniform')
                if ~isnan(lower_vals(p_idx)) && ~isnan(upper_vals(p_idx))
                    dist_params_vals{p_idx} = sprintf('Uniform (%.3f, %.3f)', lower_vals(p_idx), upper_vals(p_idx));
                    samples(:, p_idx) = lower_vals(p_idx) + (upper_vals(p_idx) - lower_vals(p_idx)) * rand(NS, 1);
                else
                    error('Uniform distribution requires lower and upper for %s', name);
                end
                continue;
            end
            
            % Case 6: None with baseline = 0
            if strcmpi(dist, 'None') && isnumeric(baseline) && baseline == 0
                dist_params_vals{p_idx} = 'Fixed (0)';
                samples(:, p_idx) = zeros(NS, 1);
                continue;
            end
            
            % Case 7: None with source = "calculated"
            if strcmpi(dist, 'None') && strcmpi(source, 'calculated')
                dist_params_vals{p_idx} = 'Calculated';
                calc_indices = [calc_indices, p_idx]; %#ok<AGROW> Small bounded parameter-dependency list.
                calc_formulas{end+1} = note; %#ok<AGROW> Small bounded parameter-dependency list.
                continue;
            end
            
            % Fallback: use baseline
            if ~isnan(baseline)
                dist_params_vals{p_idx} = sprintf('Fixed (%.3f)', baseline);
                samples(:, p_idx) = baseline * ones(NS, 1);
            else
                dist_params_vals{p_idx} = 'NaN';
                samples(:, p_idx) = NaN(NS, 1);
            end
        end
        
        % Process calculated parameters with topological sorting
        if ~isempty(calc_indices)
            % First, get the topological order for sampling
            samples = calculate_derived_parameters(samples, param_names, ...
                calc_indices, calc_formulas);
            
            % Second, calculate baseline for calculated parameters using baseline values
            % Extract dependencies and sort
            n_calc = length(calc_indices);
            deps = cell(n_calc, 1);
            for i = 1:n_calc
                formula = calc_formulas{i};
                tokens = regexp(formula, '[A-Za-z_][A-Za-z0-9_]*', 'match');
                deps{i} = unique(tokens);
            end
            
            % Topological sort for baseline calculation
            order = [];
            remaining = 1:n_calc;
            while ~isempty(remaining)
                found = false;
                for i = 1:length(remaining)
                    idx = remaining(i);
                    all_ready = true;
                    for j = 1:length(deps{idx})
                        dep_name = deps{idx}{j};
                        dep_idx = find(strcmp(param_names, dep_name), 1);
                        if ismember(dep_idx, calc_indices)
                            dep_calc_idx = find(calc_indices == dep_idx);
                            if ~ismember(dep_calc_idx, order)
                                all_ready = false;
                                break;
                            end
                        end
                    end
                    if all_ready
                        order = [order, idx]; %#ok<AGROW> Small bounded parameter-dependency list.
                        remaining(i) = [];
                        found = true;
                        break;
                    end
                end
                if ~found
                    order = [order, remaining]; %#ok<AGROW> Small bounded parameter-dependency list.
                    break;
                end
            end
            
            % Calculate baseline values in topological order
            baseline_row = baseline_vals';
            for i = 1:length(order)
                idx = order(i);
                p_idx = calc_indices(idx);
                formula = calc_formulas{idx};
                
                % Replace parameter names with their baseline values
                calc_formula = formula;
                for j = 1:n_params
                    param_name = param_names{j};
                    pattern = ['\<', regexptranslate('escape', param_name), '\>'];
                    replacement = num2str(baseline_row(j));
                    calc_formula = regexprep(calc_formula, pattern, replacement);
                end
                
                % Calculate baseline value
                try
                    baseline_vals(p_idx) = eval(calc_formula);
                    % Update baseline_row for subsequent calculations
                    baseline_row(p_idx) = baseline_vals(p_idx);
                    % Update dist_params for calculated parameter
                    dist_params_vals{p_idx} = sprintf('Calculated (%.3f)', baseline_vals(p_idx));
                catch
                    baseline_vals(p_idx) = NaN;
                    dist_params_vals{p_idx} = 'Calculated (Error)';
                end
            end
        end
        
        % Condition whole parameter tuples on the model's valid support.
        % This changes the joint prior: accepted marginal distributions can shift.
        % Never clip derived durations or silently reduce the requested sample size.
        rejected_draws = 0;
        repair_rounds = 0;
        if enforce_validity
            while true
                model_values = samples(:,1:10);
                invalid = any(~isfinite(model_values),2) | model_values(:,1)<0 | ...
                    any(model_values(:,2:3)<0 | model_values(:,2:3)>1,2) | ...
                    model_values(:,4)<0 | any(model_values(:,5:10)<=0,2);
                if isfinite(care_grid_max(v_idx))
                    % Use common joint support across all sensitivity scenarios.
                    t3_idx = find(strcmp(param_names,'T3'),1);
                    d4_idx = find(strcmp(param_names,'D4'),1);
                    invalid = invalid | samples(:,t3_idx)<=care_grid_max(v_idx) | ...
                        samples(:,d4_idx)<=care_grid_max(v_idx);
                end
                n_invalid = sum(invalid);
                if n_invalid == 0
                    break;
                end
                rejected_draws = rejected_draws + n_invalid;
                repair_rounds = repair_rounds + 1;
                if repair_rounds > 100 || rejected_draws > max(1000,10*NS)
                    error('FCModel:SamplingConstraints', ...
                        'Unable to obtain valid parameter tuples for %s within the rejection limit.',virus_names{v_idx});
                end
                % Reuse the same proposal distributions and derived formulas.
                replacement = sample_parameters(viruses(v_idx),virus_names(v_idx), ...
                    n_invalid,pct_variation,false);
                samples(invalid,:) = replacement{1}.samples;
            end
            fprintf('  Joint sampling: %d accepted, %d rejected proposals (%d rounds).\n', ...
                NS,rejected_draws,repair_rounds);
        end

        % Calculate sample statistics for all parameters
        for p_idx = 1:n_params
            sample_mean_vals(p_idx) = mean(samples(:, p_idx));
            sample_lower_vals(p_idx) = prctile(samples(:, p_idx), 2.5);
            sample_upper_vals(p_idx) = prctile(samples(:, p_idx), 97.5);
            
            % For calculated parameters, set lower/upper to sample percentiles
            if any(calc_indices == p_idx)
                lower_vals(p_idx) = sample_lower_vals(p_idx);
                upper_vals(p_idx) = sample_upper_vals(p_idx);
            end
        end
        
        % Create summary table
        summary_table = table(param_names, baseline_vals, lower_vals, upper_vals, ...
            dist_vals, dist_params_vals, source_vals, note_vals, ...
            sample_mean_vals, sample_lower_vals, sample_upper_vals, ...
            'VariableNames', {'Parameter', 'Baseline', 'Lower', 'Upper', ...
            'Distribution', 'Distribution_Parameters', 'Source', 'Note', ...
            'Sample_Mean', 'Sample_Lower_2.5pct', 'Sample_Upper_97.5pct'});
        
        % Store results with all metadata
        Par_profile{v_idx} = struct();
        Par_profile{v_idx}.name = virus_names{v_idx};
        Par_profile{v_idx}.param_names = param_names;
        Par_profile{v_idx}.samples = samples;
        Par_profile{v_idx}.baseline = baseline_vals;
        Par_profile{v_idx}.lower = lower_vals;
        Par_profile{v_idx}.upper = upper_vals;
        Par_profile{v_idx}.distribution = dist_vals;
        Par_profile{v_idx}.distribution_parameters = dist_params_vals;
        Par_profile{v_idx}.source = source_vals;
        Par_profile{v_idx}.note = note_vals;
        Par_profile{v_idx}.sample_mean = sample_mean_vals;
        Par_profile{v_idx}.sample_lower = sample_lower_vals;
        Par_profile{v_idx}.sample_upper = sample_upper_vals;
        Par_profile{v_idx}.summary_table = summary_table;
        Par_profile{v_idx}.n_samples = NS;
        Par_profile{v_idx}.rejected_draws = rejected_draws;
        Par_profile{v_idx}.repair_rounds = repair_rounds;
        Par_profile{v_idx}.care_grid_max = care_grid_max(v_idx);
        Par_profile{v_idx}.sampling_rule = 'Joint proposals conditioned on valid model parameters';
        Par_profile{v_idx}.sampling_date = char(datetime('now','Format','dd-MMM-yyyy HH:mm:ss'));
        
        fprintf('  Completed: %d parameters sampled\n', n_params);
    end
end

function samples = sample_pert(mode, lower, upper, NS)
    % PERT distribution sampling function
    
    % Validate inputs
    if mode <= lower || mode >= upper
        warning('Mode (%.3f) outside [lower, upper] = [%.3f, %.3f]. Using uniform distribution.', ...
            mode, lower, upper);
        samples = lower + (upper - lower) * rand(NS, 1);
        return;
    end
    
    % Calculate mean
    mu = (lower + 4*mode + upper) / 6;
    
    % Handle case where mode equals mu (symmetric case)
    if abs(mode - mu) < 1e-10
        % Use symmetric shape parameters (alpha = beta = 4)
        alpha = 4;
        beta = 4;
    else
        % Calculate shape parameters
        alpha = (mu - lower) * (2*mode - lower - upper) / ((mode - mu) * (upper - lower));
        beta = alpha * (upper - mu) / (mu - lower);
        
        % Ensure valid parameters
        if alpha <= 0 || beta <= 0 || isnan(alpha) || isnan(beta) || isinf(alpha) || isinf(beta)
            % Fall back to symmetric distribution
            alpha = 4;
            beta = 4;
        end
    end
    
    % Generate samples
    beta_samples = betarnd(alpha, beta, NS, 1);
    samples = lower + (upper - lower) * beta_samples;
end

%% S4.2 Load results and simulate trajectories

function config=configure_fig3_run(parameter_inputs,settings)
% Build the exact input signature used by simulations and saved-result reuse.
par_samples_shared=parameter_inputs.samples;y0=parameter_inputs.y0;
Cap_H=parameter_inputs.Cap_H;model_revision=parameter_inputs.model_revision;
assert(strcmp(model_revision,'20261125_competing_exits_v1'));
NS=settings.NS;block_size=min(1000,NS);dt=settings.dt;F_ratios=settings.F_ratios;
assert(sum(y0)==100000&&y0(2)==20&&numel(F_ratios)==14);
assert(all(cellfun(@(p)size(p,1)>=NS,par_samples_shared(1:4))));
% Distributional uncertainty assumptions, not an estimated global distribution.
occupancy_spec=parameter_inputs.occupancy_spec;
assert(occupancy_spec.lower>=0&&occupancy_spec.upper<1&&occupancy_spec.lower<occupancy_spec.mean ...
 &&occupancy_spec.mean<occupancy_spec.upper&&occupancy_spec.concentration>0);
q=(occupancy_spec.mean-occupancy_spec.lower)/(occupancy_spec.upper-occupancy_spec.lower);
occupancy_spec.alpha=q*occupancy_spec.concentration;
occupancy_spec.beta=(1-q)*occupancy_spec.concentration;
previous_stream=RandStream.getGlobalStream;
RandStream.setGlobalStream(RandStream('Threefry','Seed',occupancy_spec.seed));
occupancy_samples=occupancy_spec.lower+(occupancy_spec.upper-occupancy_spec.lower)*...
 betarnd(occupancy_spec.alpha,occupancy_spec.beta,NS,1);
alternative_samples=occupancy_spec.lower+(occupancy_spec.upper-occupancy_spec.lower)*betarnd(q*settings.alternative_occupancy_concentration,(1-q)*settings.alternative_occupancy_concentration,NS,1);
RandStream.setGlobalStream(previous_stream);
assert(all(occupancy_samples>occupancy_spec.lower&occupancy_samples<occupancy_spec.upper));
occupancy_sd=(occupancy_spec.upper-occupancy_spec.lower)*sqrt(q*(1-q)/(occupancy_spec.concentration+1));
assert(abs(mean(occupancy_samples)-occupancy_spec.mean)<max(.01,6*occupancy_sd/sqrt(NS)),'Unexpected occupancy sample mean');
% Queue columns: pathogen, hospital-capacity index, facility-ratio index,
% occupancy specification (1: bounded Beta; 2: fixed 71.4%; 3: wider bounded Beta).
all_queue=zeros(4*5*14+16,4);queue_index=0;
for v=1:4,for h=1:5,for f=1:14,queue_index=queue_index+1;all_queue(queue_index,:)=[v,h,f,1];end,end,end
representative_h=settings.h_indices;
for spec=2:3
 for v=1:4
  for f=[1,14]
   queue_index=queue_index+1;all_queue(queue_index,:)=[v,representative_h(v),f,spec];
  end
 end
end
input_signature=zeros(4,3);
for v=1:4
 a=par_samples_shared{v}(1:NS,1:10);input_signature(v,:)=[sum(a,'all'),sum(a.^2,'all'),sum(a.*(1:NS)','all')];
end
run_config=struct('revision','20261127_sampled_occupancy_blocks_v1',...
 'model_revision',model_revision,'NS',NS,'block_size',block_size,'dt',dt,'horizon',100,...
 'F_ratios',F_ratios,'Cap_H',Cap_H,'population',sum(y0),'y0',y0,...
 'occupancy_spec',occupancy_spec,'occupancy_samples',occupancy_samples,'alternative_samples',alternative_samples,...
 'alternative_concentration',settings.alternative_occupancy_concentration,...
 'input_signature',input_signature,'all_queue',all_queue,'process_seed',settings.process_seed,...
 'stream_rule','global_scenario_zero_based*100000+rep',...
 'duration_rule','H>=available capacity at left endpoints on [0,100); day100 separate');
config=run_config;
end

function result_file=find_matching_fig3_results(output_dir,parameter_inputs,settings)
% Reuse only complete results matching every simulation input and audit.
result_file='';expected=configure_fig3_run(parameter_inputs,settings);
dated=dir(fullfile(output_dir,sprintf('FC_model_results_seed%d_*.mat',settings.process_seed)));
legacy=dir(fullfile(output_dir,'**','Fig3_Merged_Results.mat'));candidates=[dated;legacy];
if isempty(candidates),return;end
[~,order]=sort([candidates.datenum],'descend');
for j=order
 filename=fullfile(candidates(j).folder,candidates(j).name);
 try
  a=load(filename,'config','audit','Initialization');
  expected_initialization=unique([sum(parameter_inputs.y0),parameter_inputs.y0(2);settings.initialization_settings],'rows');
  initialization_matches=isfield(a,'Initialization')&&height(a.Initialization)==20 ...
    &&isequal(unique([a.Initialization.Population,a.Initialization.InitialExposed],'rows'),expected_initialization);
  if isfield(a,'config')&&isfield(a,'audit')&&initialization_matches ...
    &&height(a.Initialization)==20&&matching_run_configs(expected,a.config) ...
    &&isequaln(a.audit,parameter_inputs.sampling_audit)
   result_file=filename;return;
  end
 catch problem
  warning('FCModel:CacheSkipped','Skipping incompatible saved result %s: %s',filename,problem.message);
 end
end
end

function X=independent_trajectory(t,y0,dt,hc,fc,pars,stream_id,seed)
% One independent process stream per scenario/sample, unaffected by scheduling.
previous=RandStream.getGlobalStream;stream=RandStream('Threefry','Seed',seed);stream.Substream=stream_id;
RandStream.setGlobalStream(stream);cleanup=onCleanup(@()RandStream.setGlobalStream(previous));
X=simulate_fc_model(t,y0,dt,hc,fc,pars);
end

function result_file=run_fig3_analysis(parameter_inputs,settings,out_dir)
% Simulate missing blocks only; a stop flag leaves a resumable partial run.
run_config=configure_fig3_run(parameter_inputs,settings);
par_samples_shared=parameter_inputs.samples;y0=parameter_inputs.y0;Cap_H=parameter_inputs.Cap_H;
sampling_audit=parameter_inputs.sampling_audit;host_label='local';workers=settings.workers;process_seed=settings.process_seed;
NS=run_config.NS;block_size=run_config.block_size;dt=run_config.dt;time_grid=0:dt:100;
F_ratios=run_config.F_ratios;occupancy_samples=run_config.occupancy_samples;
alternative_samples=run_config.alternative_samples;queue=run_config.all_queue;all_queue=queue;
if ~exist(out_dir,'dir'),mkdir(out_dir);end
blocks_dir=fullfile(out_dir,'Blocks');if ~exist(blocks_dir,'dir'),mkdir(blocks_dir);end
manifest=fullfile(out_dir,'manifest.mat');
if isfile(manifest)
 old=load(manifest);assert(isequaln(old.run_config,run_config)&&isequaln(old.sampling_audit,sampling_audit));
 assert(isequal(old.queue,queue),'Assignment changed; use another output directory.');
else
 save(manifest,'run_config','sampling_audit','queue','host_label','workers','-v7.3');
end
finished_file=fullfile(out_dir,'complete.mat');
result_file=finished_file;
if isfile(finished_file)
 a=load(finished_file,'run_config','queue','completed');
 assert(isequaln(a.run_config,run_config)&&isequal(a.queue,queue)&&all(a.completed));
 fprintf('FIG3_MATCHING_RESULTS_REUSED %s\n',finished_file);return;
end
% Verify the recorded endpoint and basic state invariants before using workers.
assert(sum([0;10;10]>=10)*dt==2*dt);
for v=1:4
 p=par_samples_shared{v}(1,1:10)';
 X=independent_trajectory(0:dt:2,y0,dt,16.302,28.5,p,v,process_seed);
 Y=independent_trajectory(0:dt:2,y0,dt,16.302,28.5,p,v,process_seed);
 assert(isequal(X,Y)&&all(sum(X,2)==sum(y0))&&all(X>=0,'all')&&all(X==floor(X),'all'));
end
cluster=parcluster('Processes');cluster.NumWorkers=workers;
cluster.JobStorageLocation=fullfile(out_dir,'pool_jobs');
if ~exist(cluster.JobStorageLocation,'dir'),mkdir(cluster.JobStorageLocation);end
pool=gcp('nocreate');if isempty(pool),parpool(cluster,workers);else,assert(pool.NumWorkers==workers);end
pctRunOnAll('maxNumCompThreads(1);');
% Full-horizon pilot checks all four pathogens, both care conditions and bounds.
pilot_file=fullfile(out_dir,'pilot.mat');
if ~isfile(pilot_file)
 pilot_size=min(2000,NS);pilot_ok=false(pilot_size,1);pilot_clock=tic;
 parfor rep=1:pilot_size
  v=mod(rep-1,4)+1;fc=28.5*mod(floor((rep-1)/4),2);b=.4+.55*mod(floor((rep-1)/8),2);
  hc=57*(1-b);p=par_samples_shared{v}(rep,1:10)'; %#ok<PFBNS>
  X=independent_trajectory(time_grid,y0,dt,hc,fc,p,900000000+rep,process_seed);
  H=sum(X(:,8:10),2);d=sum(H(1:end-1)>=hc)*dt;
  pilot_ok(rep)=all(X>=0,'all')&&all(X==floor(X),'all')&&all(sum(X,2)==sum(y0))&&d>=0&&d<=100;
 end
 assert(all(pilot_ok),'Pilot failed.');pilot_seconds=toc(pilot_clock);
 save(pilot_file,'pilot_ok','pilot_seconds','run_config');
 fprintf('PILOT_PASS trajectories=%d seconds=%.3f %s\n',pilot_size,pilot_seconds,char(datetime('now')));
end
K=size(queue,1);nblocks=ceil(NS/block_size);overload=false(NS,K);days_at_capacity=zeros(NS,K,'single');
at_day100=false(NS,K);infected=zeros(NS,K,'uint32');completed=false(K,1);cell_seconds=zeros(K,1);
done_blocks=0;started=datetime('now');
for qi=1:K
 v=queue(qi,1);hi=queue(qi,2);fi=queue(qi,3);spec=queue(qi,4);
 global_id=(((v-1)*5+(hi-1))*14+(fi-1))*3+(spec-1);
 global_cell=find(ismember(all_queue,queue(qi,:),'rows'));assert(isscalar(global_cell));
 if spec==1,b=occupancy_samples;elseif spec==2,b=repmat(.714,NS,1);else,b=alternative_samples;end
 hc=Cap_H(hi)*(1-b);fc=Cap_H(hi)*F_ratios(fi);pars=par_samples_shared{v};
 for bi=1:nblocks
  first=(bi-1)*block_size+1;last=min(bi*block_size,NS);ids=first:last;chunk_size=numel(ids);
  destination=fullfile(blocks_dir,sprintf('cell_%03d_block_%02d.mat',global_cell,bi));
  if isfile(destination)
   a=load(destination);assert(isequal(a.condition,queue(qi,:))&&a.first==first&&a.last==last);
   o=a.o;d=a.d;e=a.e;ni=a.ni;elapsed=a.elapsed;
  else
   if isfile(fullfile(out_dir,'STOP_AFTER_BLOCK'))
    fprintf('GRACEFUL_STOP saved_blocks=%d %s\n',done_blocks,char(datetime('now')));
    delete(gcp('nocreate'));return;
   end
   fprintf('BLOCK_START cell=%d q=%d/%d block=%d/%d %s\n',global_cell,qi,K,bi,nblocks,char(datetime('now')));
   o=false(chunk_size,1);d=zeros(chunk_size,1,'single');e=false(chunk_size,1);ni=zeros(chunk_size,1,'uint32');timer=tic;
   block_hc=hc(ids);block_pars=pars(ids,1:10);block_stream_ids=global_id*100000+ids;
   parfor j=1:chunk_size
    X=independent_trajectory(time_grid,y0,dt,block_hc(j),fc,block_pars(j,:)',block_stream_ids(j),process_seed);
    H=sum(X(:,8:10),2);o(j)=any(H>=block_hc(j));d(j)=single(sum(H(1:end-1)>=block_hc(j))*dt);
    e(j)=H(end)>=block_hc(j);ni(j)=uint32(sum(y0)-X(end,1));
   end
   elapsed=toc(timer);assert(all(d>=0&d<=100)&&all(d(~o)==0));condition=queue(qi,:);
   pending=[destination,'.pending.mat'];save(pending,'o','d','e','ni','elapsed','condition','first','last');
   movefile(pending,destination,'f');
  end
  overload(ids,qi)=o;days_at_capacity(ids,qi)=d;at_day100(ids,qi)=e;infected(ids,qi)=ni;
  cell_seconds(qi)=cell_seconds(qi)+elapsed;done_blocks=done_blocks+1;
  status=struct('host',host_label,'state','running','completed_blocks',done_blocks,'assigned_blocks',K*nblocks,...
   'completed_cells',qi-1+(bi==nblocks),'assigned_cells',K,'cell',global_cell,'block',bi,...
   'last_block_seconds',elapsed,'simulation_seconds',sum(cell_seconds),'updated',char(datetime('now')));
  tmp_status=fullfile(out_dir,'status_next.json');fid=fopen(tmp_status,'w');fprintf(fid,'%s',jsonencode(status));fclose(fid);
  % Progress is advisory: a reader's file lock must never abort saved computation.
  [status_ok,status_message]=movefile(tmp_status,fullfile(out_dir,'status.json'),'f');
  if ~status_ok,warning('FCModel:StatusWrite','Progress update skipped: %s',status_message);end
  fprintf('BLOCK_DONE %d/%d seconds=%.3f %s\n',done_blocks,K*nblocks,elapsed,char(datetime('now')));
 end
 completed(qi)=true;
end
assert(all(completed));finished=datetime('now');
pending=fullfile(out_dir,'complete_next.mat');
save(pending,'overload','days_at_capacity','at_day100','infected','completed','cell_seconds',...
 'run_config','sampling_audit','queue','workers','host_label','started','finished','-v7.3');
movefile(pending,finished_file,'f');delete(gcp('nocreate'));
fprintf('FIG3_COMPLETE %s\n',char(finished));
end

function result_file=run_initialization_analysis(parameter_inputs,settings,output_dir)
% Confirm initial-exposure and population sensitivities at fixed occupancy.
% Use the reference occupancy to isolate initial-exposure and population effects.
% Each condition uses 10,000 replicates; output is resumable in 1,000-run blocks.
NS=settings.NS;workers=settings.workers;process_seed=settings.process_seed;
host_label='initialization';
par_samples_shared=parameter_inputs.samples;Cap_H=parameter_inputs.Cap_H;
sampling_audit=parameter_inputs.sampling_audit;model_revision=parameter_inputs.model_revision;
assert(all(cellfun(@(p)size(p,1)>=NS,par_samples_shared(1:4))));
dt=settings.dt;t=0:dt:100;block_size=min(1000,NS);
initialization_settings=settings.initialization_settings;h_indices=settings.h_indices;
queue=zeros(32,3);qi=0;
for v=1:4,for ci=1:4,for fi=1:2,qi=qi+1;queue(qi,:)=[v,ci,fi];end,end,end
run_config=struct('revision','20261127_initialization_confirmation_v1','NS',NS,'dt',dt,...
 'settings',initialization_settings,'h_indices',h_indices,'Cap_H',Cap_H,'occupancy',.714,'F_ratios',[0,.5],...
 'process_seed',process_seed,'queue',queue,'model_revision',model_revision);
out_dir=output_dir;if ~exist(out_dir,'dir'),mkdir(out_dir);end
blocks_dir=fullfile(out_dir,'Blocks');if ~exist(blocks_dir,'dir'),mkdir(blocks_dir);end
manifest=fullfile(out_dir,'manifest.mat');
if isfile(manifest)
 old=load(manifest);assert(isequaln(old.run_config,run_config)&&isequaln(old.sampling_audit,sampling_audit));
else
 save(manifest,'run_config','sampling_audit');
end
finished_file=fullfile(out_dir,'complete.mat');result_file=finished_file;
if isfile(finished_file)
 a=load(finished_file,'run_config','completed');assert(isequaln(a.run_config,run_config)&&all(a.completed));
 fprintf('INITIALIZATION_CONFIRMATION_REUSED\n');return;
end
cluster=parcluster('Processes');cluster.NumWorkers=workers;cluster.JobStorageLocation=fullfile(out_dir,'pool_jobs');
if ~exist(cluster.JobStorageLocation,'dir'),mkdir(cluster.JobStorageLocation);end
pool=gcp('nocreate');if isempty(pool),parpool(cluster,workers);else,assert(pool.NumWorkers==workers);end
pctRunOnAll('maxNumCompThreads(1);');
K=size(queue,1);O=false(NS,K);D=zeros(NS,K,'single');E=false(NS,K);I=zeros(NS,K,'uint32');
completed=false(K,1);seconds=zeros(K,1);done_blocks=0;started=datetime('now');
for qi=1:K
 v=queue(qi,1);ci=queue(qi,2);fi=queue(qi,3);n=initialization_settings(ci,1);e0=initialization_settings(ci,2);
 y=[n-e0,e0,zeros(1,9)];total_beds=Cap_H(h_indices(v))*n/1e5;
 hc=total_beds*(1-.714);fc=total_beds*.5*(fi-1);pars=par_samples_shared{v};
 for bi=1:ceil(NS/block_size)
  first=(bi-1)*block_size+1;last=min(bi*block_size,NS);ids=first:last;chunk_size=numel(ids);
  dest=fullfile(blocks_dir,sprintf('cell_%02d_block_%02d.mat',qi,bi));
  if isfile(dest)
   a=load(dest);assert(isequal(a.condition,queue(qi,:))&&a.first==first&&a.last==last);
   o=a.o;d=a.d;ep=a.ep;ni=a.ni;elapsed=a.elapsed;
  else
   if isfile(fullfile(out_dir,'STOP_AFTER_BLOCK'))
    fprintf('INITIALIZATION_GRACEFUL_STOP\n');delete(gcp('nocreate'));return;
   end
   o=false(chunk_size,1);d=zeros(chunk_size,1,'single');ep=false(chunk_size,1);ni=zeros(chunk_size,1,'uint32');
   block_pars=pars(ids,1:10);streams=400000000+(qi-1)*100000+ids;timer=tic;
   parfor j=1:chunk_size
    X=independent_trajectory(t,y,dt,hc,fc,block_pars(j,:)',streams(j),process_seed);
    hospital=sum(X(:,8:10),2);o(j)=any(hospital>=hc);
    d(j)=single(sum(hospital(1:end-1)>=hc)*dt);ep(j)=hospital(end)>=hc;ni(j)=uint32(n-X(end,1));
   end
   elapsed=toc(timer);assert(all(d>=0&d<=100)&&all(d(~o)==0));condition=queue(qi,:);
   pending=[dest,'.pending.mat'];save(pending,'o','d','ep','ni','elapsed','condition','first','last');movefile(pending,dest,'f');
  end
  O(ids,qi)=o;D(ids,qi)=d;E(ids,qi)=ep;I(ids,qi)=ni;seconds(qi)=seconds(qi)+elapsed;done_blocks=done_blocks+1;
  status=struct('host',host_label,'completed_blocks',done_blocks,'assigned_blocks',K*ceil(NS/block_size),...
   'cell',qi,'last_block_seconds',elapsed,'updated',char(datetime('now')));
  fid=fopen(fullfile(out_dir,'status_next.json'),'w');fprintf(fid,'%s',jsonencode(status));fclose(fid);
  [status_ok,status_message]=movefile(fullfile(out_dir,'status_next.json'),fullfile(out_dir,'status.json'),'f');
  if ~status_ok,warning('FCModel:StatusWrite','Progress update skipped: %s',status_message);end
  fprintf('INITIALIZATION_BLOCK_DONE %d/%d seconds=%.3f %s\n',done_blocks,K*ceil(NS/block_size),elapsed,char(datetime('now')));
 end
 completed(qi)=true;
end
finished=datetime('now');pending=fullfile(out_dir,'complete_next.mat');
save(pending,'O','D','E','I','completed','seconds','run_config','sampling_audit','queue','started','finished','-v7.3');
movefile(pending,finished_file,'f');delete(gcp('nocreate'));fprintf('INITIALIZATION_CONFIRMATION_COMPLETE\n');
end

function X=simulate_fc_model(t_range, y0, dt, H_cap, F_cap, Known_par)
% Draw transitions from the current trajectory random stream.
% Reject invalid inputs before a NaN trajectory can be counted as no overload.
validateattributes(Known_par, {'numeric'}, {'real','vector','numel',10,'finite'}, mfilename, 'Known_par');
if Known_par(1) < 0 || any(Known_par(2:3) < 0 | Known_par(2:3) > 1) || ...
        Known_par(4) < 0 || any(Known_par(5:10) <= 0)
    error('FCModel:InvalidParameters', 'R0 and k must be nonnegative, ps and pa in [0,1], and durations positive.');
end
validateattributes(dt, {'numeric'}, {'real','scalar','finite','positive'}, mfilename, 'dt');
validateattributes(t_range, {'numeric'}, {'real','vector','nonempty','finite'}, mfilename, 't_range');
if numel(t_range) > 1 && any(abs(diff(t_range)-dt) > 1e-10*max(1,abs(dt)))
    error('FCModel:InvalidTimeGrid', 't_range must increase uniformly in steps of dt.');
end
validateattributes(y0, {'numeric'}, {'real','vector','numel',11,'finite','nonnegative','integer'}, mfilename, 'y0');
if sum(y0) <= 0
    error('FCModel:InvalidPopulation', 'Initial total population must be positive.');
end
validateattributes(H_cap, {'numeric'}, {'real','scalar','finite','nonnegative'}, mfilename, 'H_cap');
validateattributes(F_cap, {'numeric'}, {'real','scalar','finite','nonnegative'}, mfilename, 'F_cap');
R0    = Known_par(1);
ps    = Known_par(2);
pa    = Known_par(3);
k     = Known_par(4);
delta = 1/Known_par(5);
gamma = 1/Known_par(6);
fi_H  = 1/Known_par(7);
Tao_m = 1/Known_par(8);
Tao_p = 1/Known_par(9);
Tao_h = 1/Known_par(10);
beta  = R0/(k/delta+1/gamma);%beta=R0/(k/delta+(1-alpha)/gamma+alpha/fi_H);

ns     = numel(t_range); % Include the initial state and every requested time point
X      = zeros(ns,11);
X(1,:) = y0;
% Competing exits share one total departure probability. Splitting separate
% exponentials changes the total rate and branch proportions at finite dt.
p_leave_E = -expm1(-delta*dt);
p_exp1 = (1-pa)*p_leave_E;
p_exp2 = pa*p_leave_E;
p_rec  = -expm1(-gamma*dt);
p_leave_A = -expm1(-fi_H*dt);
p_as1 = (1-ps)*p_leave_A;
p_as2 = ps*p_leave_A;
p_Tom  = -expm1(-Tao_m*dt);
p_Top  = -expm1(-Tao_p*dt);
p_Toh  = -expm1(-Tao_h*dt);
% Explicit Euler-multinomial updates use step-start counts and capacity.
% Newly entered individuals wait until the next step for another transition.
% Capacity is a routing threshold, not a hard cap: batch admissions may cross it.
% These approximations still require time-step sensitivity checks.
for t = 2:ns
    S =X(t-1,1);E =X(t-1,2);C =X(t-1,3);A=X(t-1,4);
    F1=X(t-1,5);F2=X(t-1,6);F3=X(t-1,7);
    H1=X(t-1,8);H2=X(t-1,9);H3=X(t-1,10);R=X(t-1,11);
    N=S+E+C+A+F1+F2+F3+H1+H2+H3+R;
    H=H1+H2+H3;F=F1+F2+F3;
   
    p_inf = -expm1(-beta*(k*E+C+A)/N*dt);
    Multi_S = binornd(S,p_inf); 
    Multi_E = mnrnd(E,[p_exp1,p_exp2,1-p_leave_E]);
    Multi_C = binornd(C,p_rec);
    Multi_F1 = binornd(F1,p_Tom);
    Multi_F2 = binornd(F2,p_Top);
    Multi_F3 = binornd(F3,p_Toh); 
    Multi_H1 = binornd(H1,p_Tom); 
    Multi_H2 = binornd(H2,p_Top); 
    Multi_H3 = binornd(H3,p_Toh);
    X(t,1) = S - Multi_S(1);
    X(t,2) = E + Multi_S(1) - Multi_E(1)- Multi_E(2);
    X(t,3) = C + Multi_E(1) - Multi_C(1);

    if F>=F_cap && H<H_cap
        %p_F=0;p_H1=1;p_H2=1;
        Multi_A = mnrnd(A,[p_as1,p_as2,1-p_leave_A]);
        X(t,4) = A + Multi_E(2) - Multi_A(1)-Multi_A(2);
        X(t,5) = F1- Multi_F1(1);
        X(t,6) = F2- Multi_F2(1);
        X(t,7) = F3- Multi_F3(1);
        X(t,8) = H1+ Multi_A(1) - Multi_H1(1);
        X(t,9) = H2+ Multi_A(2) - Multi_H2(1);
        X(t,10)= H3+ Multi_F2(1)+ Multi_H2(1)-Multi_H3(1);
        X(t,11)= R + Multi_C(1) + Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    elseif F>=F_cap && H>=H_cap
        %p_F=0;p_H1=0;p_H2=0;
        Multi_A =binornd(A,p_rec);
        X(t,4) = A + Multi_E(2) - Multi_A(1);
        X(t,5) = F1- Multi_F1(1);
        X(t,6) = F2- Multi_F2(1);
        X(t,7) = F3+ Multi_F2(1)- Multi_F3(1);
        X(t,8) = H1- Multi_H1(1);
        X(t,9) = H2- Multi_H2(1);
        X(t,10)= H3+ Multi_H2(1)- Multi_H3(1);
        X(t,11)= R + Multi_C(1)+ Multi_A(1)+ Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    elseif F<F_cap && H<H_cap
        %p_F=1;p_H1=0;p_H2=1;
        Multi_A = mnrnd(A,[p_as1,p_as2,1-p_leave_A]);
        X(t,4) = A + Multi_E(2) - Multi_A(1) -Multi_A(2);
        X(t,5) = F1+ Multi_A(1) - Multi_F1(1);
        X(t,6) = F2+ Multi_A(2) - Multi_F2(1);
        X(t,7) = F3- Multi_F3(1);
        X(t,8) = H1- Multi_H1(1);
        X(t,9) = H2- Multi_H2(1);
        X(t,10)= H3+ Multi_F2(1)+ Multi_H2(1)-Multi_H3(1);
        X(t,11)= R + Multi_C(1) + Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    elseif F<F_cap && H>=H_cap
        %p_F=1;p_H1=0;p_H2=0;
        Multi_A = mnrnd(A,[p_as1,p_as2,1-p_leave_A]);
        X(t,4) = A + Multi_E(2) - Multi_A(1) - Multi_A(2);
        X(t,5) = F1+ Multi_A(1) - Multi_F1(1);
        X(t,6) = F2+ Multi_A(2) - Multi_F2(1);
        X(t,7) = F3+ Multi_F2(1)- Multi_F3(1);
        X(t,8) = H1- Multi_H1(1);
        X(t,9) = H2- Multi_H2(1);
        X(t,10)= H3+ Multi_H2(1)-Multi_H3(1);
        X(t,11)= R + Multi_C(1) + Multi_F1(1)+Multi_H1(1)+Multi_F3(1)+Multi_H3(1);
    end
    if any(~isfinite(X(t,:))) || any(X(t,:) < 0)
        error('FCModel:InvalidTrajectory', 'Nonfinite or negative state at step %d; do not classify this run as no overload.', t);
    end
end
end

%% S4.3 Summarize and plot results

function export_fig3_results(result_files,output_dir,write_result_file)
% Merge matching completed partitions and export tables and original-style PNGs.
% Occupancy distributions represent explicit uncertainty assumptions.
if nargin<3,write_result_file=true;end
Initialization=[];
if ischar(result_files)||isstring(result_files),result_files=cellstr(result_files);end
if ~exist(output_dir,'dir'),mkdir(output_dir);end
queue=[];O=[];D=[];E=[];I=[];timing=[];
for k=1:numel(result_files)
 a=load(result_files{k});
 if isfield(a,'config')&&isfield(a,'O')
  a.run_config=a.config;a.sampling_audit=a.audit;a.overload=a.O;a.days_at_capacity=a.D;
  a.at_day100=a.E;a.infected=a.I;a.cell_seconds=a.timing;a.completed=true(size(a.queue,1),1);
  if isfield(a,'Initialization'),Initialization=a.Initialization;end
 end
 assert(all(a.completed),'Incomplete partition.');
 if k==1,config=a.run_config;audit=a.sampling_audit;
 else,assert(matching_run_configs(config,a.run_config)&&isequaln(audit,a.sampling_audit),'Partition inputs do not match.');end
 queue=[queue;a.queue];O=[O,a.overload];D=[D,a.days_at_capacity];E=[E,a.at_day100];I=[I,a.infected];timing=[timing;a.cell_seconds]; %#ok<AGROW>
end
assert(size(queue,1)==size(config.all_queue,1)&&size(unique(queue,'rows'),1)==size(queue,1));
assert(all(ismember(config.all_queue,queue,'rows')),'Missing scenarios');
NS=config.NS;assert(size(O,1)==NS);names={'H1N1pdm09','Ebola','SARS-CoV-2','SARS-CoV-1'};
Fig3_results=cell(4,5);main_rows=cell(0,13);table2_rows=cell(0,7);duration_rows=cell(0,15);
for v=1:4
 for hi=1:5
  M=zeros(14,13);base=find(ismember(queue,[v,hi,1,1],'rows'));assert(isscalar(base));
  for fi=1:14
   j=find(ismember(queue,[v,hi,fi,1],'rows'));assert(isscalar(j));
   x=double(O(:,j));inf=double(I(:,j));delta=x-double(O(:,base));delta_inf=inf-double(I(:,base));
   se=std(x)/sqrt(NS);ds=std(delta)/sqrt(NS);dis=std(delta_inf)/sqrt(NS);
   pci=max(0,min(1,mean(x)+[-1.96,1.96]*se));
   M(fi,:)=[mean(x),pci,mean(inf),prctile(inf,[2.5,97.5]),...
    mean(delta),mean(delta)+[-1.96,1.96]*ds,mean(delta_inf),mean(delta_inf)+[-1.96,1.96]*dis,config.F_ratios(fi)];
   main_rows(end+1,:)={names{v},config.Cap_H(hi),config.F_ratios(fi),NS,mean(x)*100,...
    pci(1)*100,pci(2)*100,-mean(delta)*100,(-mean(delta)-1.96*ds)*100,...
    (-mean(delta)+1.96*ds)*100,mean(inf),mean(double(D(:,j))),mean(E(:,j))*100}; %#ok<AGROW>
  end
  Fig3_results{v,hi}=M;
  table2_rows(end+1,:)={config.Cap_H(hi),names{v},sprintf('%.1f (%.1f-%.1f)',M(1,1:3)*100),...
   format_benefit_interval(M(3,:)),format_benefit_interval(M(5,:)),format_benefit_interval(M(9,:)),format_benefit_interval(M(14,:))}; %#ok<AGROW>
 end
end
Main=cell2table(main_rows,'VariableNames',{'Pathogen','HospitalBedsPer100k','FacilityRatio','Samples',...
 'OverloadPercent','OverloadMCLower','OverloadMCUpper','BenefitPP','BenefitMCLower','BenefitMCUpper',...
 'MeanInfections','MeanDaysAtCapacity','AtDay100Percent'});
Table2=cell2table(table2_rows,'VariableNames',{'HospitalBedsPer100k','Pathogen','BaselineOverloadPercent',...
 'Benefit8Percent','Benefit16Percent','Benefit32Percent','Benefit50Percent'});
spec_names={'Bounded_Beta_mean71.4_concentration6','Fixed_71.4','Bounded_Beta_mean71.4_concentration3'};
for j=1:size(queue,1)
 v=queue(j,1);hi=queue(j,2);fi=queue(j,3);spec=queue(j,4);
 b=find(ismember(queue,[v,hi,1,spec],'rows'));assert(isscalar(b));
 d=double(D(:,j));dd=double(D(:,b))-d;se=std(d)/sqrt(NS);ds=std(dd)/sqrt(NS);
 duration_rows(end+1,:)={names{v},config.Cap_H(hi),spec_names{spec},config.F_ratios(fi),...
  mean(d),max(0,mean(d)-1.96*se),min(100,mean(d)+1.96*se),mean(dd),...
  mean(dd)-1.96*ds,mean(dd)+1.96*ds,mean(E(:,j))*100,mean(O(:,j))*100,NS,config.dt,timing(j)}; %#ok<AGROW>
end
Duration=cell2table(duration_rows,'VariableNames',{'Pathogen','HospitalBedsPer100k','OccupancySpecification',...
 'FacilityRatio','MeanDaysAtCapacity','MeanDaysMCLower','MeanDaysMCUpper','DaysReduced',...
 'DaysReducedMCLower','DaysReducedMCUpper','AtDay100Percent','OverloadPercent','Samples','StepDays','RuntimeSeconds'});
representative_h=[1,1,5,2];occupancy_rows=cell(0,13);
for spec=1:3
 for v=1:4
 hi=representative_h(v);b=find(ismember(queue,[v,hi,1,spec],'rows'));j=find(ismember(queue,[v,hi,14,spec],'rows'));
 assert(isscalar(b)&&isscalar(j));pb=double(O(:,b));pi=double(O(:,j));effect=pb-pi;
 es=std(effect)/sqrt(NS);dd=double(D(:,b))-double(D(:,j));ds=std(dd)/sqrt(NS);
 occupancy_rows(end+1,:)={names{v},config.Cap_H(hi),.5,spec_names{spec},mean(pb)*100,mean(pi)*100,...
 mean(effect)*100,(mean(effect)-1.96*es)*100,(mean(effect)+1.96*es)*100,...
 mean(dd),mean(dd)-1.96*ds,mean(dd)+1.96*ds,NS}; %#ok<AGROW>
 end
end
Occupancy=cell2table(occupancy_rows,'VariableNames',{'Pathogen','HospitalBedsPer100k','FacilityRatio',...
 'OccupancySpecification','BaselineOverloadPercent','InterventionOverloadPercent','BenefitPP',...
 'BenefitMCLower','BenefitMCUpper','DaysReduced','DaysReducedMCLower','DaysReducedMCUpper','Samples'});
workbook=fullfile(output_dir,'Fig3_Tables.xlsx');
writetable(Table2,workbook,'Sheet','Table2');writetable(Main,workbook,'Sheet','Fig3_AllRatios');
writetable(Occupancy,workbook,'Sheet','Occupancy_Assumptions');writetable(Duration,workbook,'Sheet','Capacity_Duration');
o=config.occupancy_spec;
Notes=table({'Step';'Horizon';'Parameters';'Occupancy main';'Occupancy alternatives';'Capacity';'Duration';'Intervals'},...
 {'1 hour';'100 days';'Identical parameter rows across baseline and intervention';...
 sprintf('Bounded Beta: lower %.3f, upper %.3f, mean %.3f, concentration %g; scenario assumption, not empirical fit',o.lower,o.upper,o.mean,o.concentration);...
 'Representative scenarios: fixed 71.4% and broader bounded Beta with same mean and bounds, concentration 3';...
 'Available hospital beds = total beds*(1-occupancy); alternate-site beds = total beds*facility ratio';...
 'Time at/above available capacity on [0,100); day100 separate; means include zero-duration runs';...
 'Normal-approximation Monte Carlo confidence intervals for means; infection percentiles describe simulation variability'},...
 'VariableNames',{'Setting','Explanation'});writetable(Notes,workbook,'Sheet','Notes');
if write_result_file
save(fullfile(output_dir,'Fig3_Merged_Results.mat'),'Fig3_results','queue','O','D','E','I','timing',...
 'config','audit','Main','Occupancy','Duration','Table2','-v7.3');
end
if ~isempty(Initialization),writetable(Initialization,workbook,'Sheet','Initialization');end
plot_fig3_results(Fig3_results,output_dir);
fprintf('FIG3_EXPORT_COMPLETE: %d cells, Excel tables and 2 PNGs.\n',size(queue,1));
end

function export_initialization_results(initialization_file,fig3_file,output_dir)
% Append initialization summaries to the Fig3 workbook and merged result file.
init=load(initialization_file);ref=load(fig3_file);target=output_dir;
assert(all(init.completed)&&isequaln(init.sampling_audit,ref.audit));
assert(init.run_config.NS==ref.config.NS);
names={'H1N1pdm09','Ebola','SARS-CoV-2','SARS-CoV-1'};NS=init.run_config.NS;rows=cell(0,24);
for v=1:4
 h=init.run_config.h_indices(v);beds=init.run_config.Cap_H(h);
 b=find(ismember(ref.queue,[v,h,1,2],'rows'));f=find(ismember(ref.queue,[v,h,14,2],'rows'));
 assert(isscalar(b)&&isscalar(f));reference=double(ref.O(:,b))-double(ref.O(:,f));
 for ci=0:4
  if ci==0
   n=100000;e0=20;pb=double(ref.O(:,b));pi=double(ref.O(:,f));
   db=double(ref.D(:,b));di=double(ref.D(:,f));
   ib=double(ref.I(:,b));ii=double(ref.I(:,f));group='Reference';
  else
   n=init.run_config.settings(ci,1);e0=init.run_config.settings(ci,2);
   jb=find(ismember(init.queue,[v,ci,1],'rows'));jf=find(ismember(init.queue,[v,ci,2],'rows'));
   assert(isscalar(jb)&&isscalar(jf));pb=double(init.O(:,jb));pi=double(init.O(:,jf));
   db=double(init.D(:,jb));di=double(init.D(:,jf));ib=double(init.I(:,jb));ii=double(init.I(:,jf));
   if ci<=2,group='Initial_exposed';else,group='Population_fixed_fraction';end
  end
  effect=pb-pi;change=effect-reference;es=std(effect)/sqrt(NS);cs=std(change)/sqrt(NS);
  dd=db-di;ds=std(dd)/sqrt(NS);actualbeds=beds*n/1e5;
  rows(end+1,:)={names{v},group,n,e0,100*e0/n,beds,actualbeds,actualbeds*(1-.714),NS,...
   mean(pb)*100,mean(pi)*100,mean(effect)*100,(mean(effect)-1.96*es)*100,(mean(effect)+1.96*es)*100,...
   mean(change)*100,(mean(change)-1.96*cs)*100,(mean(change)+1.96*cs)*100,mean(db),mean(di),mean(dd),...
   mean(dd)-1.96*ds,mean(dd)+1.96*ds,mean(ib)/n*100,mean(ii)/n*100}; %#ok<AGROW>
 end
end
Initialization=cell2table(rows,'VariableNames',{'Pathogen','Group','Population','InitialExposed','InitialExposedPercent',...
 'BedsPer100k','TotalHospitalBeds','AvailableHospitalBeds','Samples','BaselineOverloadPercent','InterventionOverloadPercent',...
 'BenefitPP','BenefitMCLower','BenefitMCUpper','ChangeFromReferencePP','ChangeMCLower','ChangeMCUpper',...
 'BaselineMeanDays','InterventionMeanDays','DaysReduced','DaysReducedMCLower','DaysReducedMCUpper',...
 'BaselineAttackPercent','InterventionAttackPercent'});
writetable(Initialization,fullfile(target,'Fig3_Tables.xlsx'),'Sheet','Initialization');
save(fullfile(target,'Fig3_Merged_Results.mat'),'Initialization','-append');
fprintf('INITIALIZATION_EXPORT_COMPLETE\n');
end

function text=format_benefit_interval(row)
text=sprintf('%.1f (%.1f-%.1f)',-row(7)*100,-row(9)*100,-row(8)*100);
end

function [table1, table2, tableS] = generate_result_tables(Fig3_results)
% Generate three formatted tables from Fig3_results
% Input: Fig3_results - 5-column cell array
% Output: table1 - 25×5 cell array (mode a: r=1 uses cols1-3, else cols7-9)
%         table2 - 25×5 cell array (mode a1: always uses cols1-3)
%         tableS - 25×5 cell array (mode a2: r=1 uses cols4-6, else col10/col4 ratio)

ratios = [0, 0.08, 0.16, 0.32, 0.50];
table1 = cell(25,5);
table2 = cell(25,5);
tableS = cell(25,5);

for col = 1:5
    data_col = Fig3_results(:, col);
    t1_0 = cell(4,5);
    t2_0 = cell(4,5);
    tS_0 = cell(4,5);
    
    for row = 1:4
        M = data_col{row};  % 14×13 matrix
        
        for r = 1:5
            % Find row matching target ratio
            idx = find(abs(M(:,13) - ratios(r)) < 0.001, 1);
            if isempty(idx), continue; end
            
            % Common values for table1 and table2 (columns 1-3)
            val1 = abs(M(idx,1)); 
            val2 = abs(M(idx,2)); 
            val3 = abs(M(idx,3));
            str_common = sprintf('%.1f%% (%.1f-%.1f%%)', val1*100, val2*100, val3*100);
            
            % Table2 (original a1): always use cols 1-3
            t2_0{row,r} = str_common;
            
            % Table1 (original a): use cols 1-3 for r=1, otherwise cols 7-9
            if r == 1
                t1_0{row,r} = str_common;
            else
                t1_0{row,r} = sprintf('%.1f%% (%.1f-%.1f%%)', ...
                    abs(M(idx,7))*100, abs(M(idx,9))*100, abs(M(idx,8))*100);
            end
            
            % TableS (original a2): use cols 4-6 for r=1, otherwise col10/col4 ratio
            if r == 1
                tS_0{row,r} = sprintf('%.0f (%.0f-%.0f)', ...
                    abs(M(idx,4)), abs(M(idx,5)), abs(M(idx,6)));
            else
                tS_0{row,r} = sprintf('%.1f%%', abs(M(idx,10))/abs(M(idx,4))*100);
            end
        end
    end
    % Assemble 5-column blocks into final 25×5 arrays
    table1(col*5-3:col*5, :) = t1_0;
    table2(col*5-3:col*5, :) = t2_0;
    tableS(col*5-3:col*5, :) = tS_0;
end
end

function tf=matching_run_configs(a,b)
% Allow platform roundoff only in arithmetic input summaries; sampled vectors,
% scenario definitions, seeds and all other configuration fields must match exactly.
x=a.input_signature;y=b.input_signature;
summary_matches=isequal(size(x),size(y))&&all(abs(x-y)<=128*eps(max(1,max(abs(x),abs(y)))),'all');
a=rmfield(a,'input_signature');b=rmfield(b,'input_signature');
tf=summary_matches&&isequaln(a,b);
end

function [CI_lower, CI_upper] = mean_ci_from_mean_sd(mean_val, SD, n, alpha)
    % MEAN_CI_FROM_MEAN_SD  Calculate confidence interval for the mean
    %
    % Inputs:
    %   mean_val - sample mean
    %   SD       - sample standard deviation
    %   n        - sample size
    %   alpha    - significance level (default: 0.05 for 95% CI)
    %
    % Outputs:
    %   CI_lower - lower bound
    %   CI_upper - upper bound

    % mean_ci_from_mean_sd(9.7, 5.5, 155)
    % mean_ci_from_mean_sd(7.5, 6.8, 594)
    % mean_ci_from_mean_sd(16.4, 6.5, 267)
    % mean_ci_from_mean_sd(6.5, 4.2, 554)
    
    if nargin < 4
        alpha = 0.05;
    end
    
    z = norminv(1 - alpha/2);  % 1.96 for alpha=0.05
    SE = SD / sqrt(n);
    radius = z * SE;
    
    CI_lower = mean_val - radius;
    CI_upper = mean_val + radius;
    
    fprintf('\n=== Mean Confidence Interval Calculation ===\n');
    fprintf('Mean: %.2f\n', mean_val);
    fprintf('SD: %.2f\n', SD);
    fprintf('n: %d\n', n);
    fprintf('SE: %.4f\n', SE);
    fprintf('z: %.4f\n', z);
    fprintf('95%% CI: [%.3f, %.3f]\n', CI_lower, CI_upper);
end

function [CI_lower, CI_upper] = median_ci_from_iqr(median_val, Q1, Q3, n, varargin)
    % MEDIAN_CI_FROM_IQR  Estimate 95% CI for median from median, IQR, and sample size
    %
    % Inputs:
    %   median_val - sample median
    %   Q1         - 25th percentile (first quartile)
    %   Q3         - 75th percentile (third quartile)
    %   n          - sample size
    %
    % Optional name-value pairs:
    %   'alpha'    - confidence level (default: 0.05 for 95% CI)
    %   'method'   - 'logistic' (default) or 'normal'
    %
    % Outputs:
    %   CI_lower   - lower bound of confidence interval
    %   CI_upper   - upper bound of confidence interval
    %
    % Example:
    %   [L, U] = median_ci_from_iqr(12, 5, 22, 168)
    %   [L, U] = median_ci_from_iqr(4, 2, 7, 168)
    %   [L, U] = median_ci_from_iqr(14, 6, 20, 168)
    %   [L, U] = median_ci_from_iqr(8, 7, 12, 194)
    
    % Parse inputs
    p = inputParser;
    addRequired(p, 'median_val', @isnumeric);
    addRequired(p, 'Q1', @isnumeric);
    addRequired(p, 'Q3', @isnumeric);
    addRequired(p, 'n', @(x) isnumeric(x) && x > 0);
    addParameter(p, 'alpha', 0.05, @(x) isnumeric(x) && x > 0 && x < 1);
    addParameter(p, 'method', 'logistic', @(x) ismember(x, {'logistic', 'normal'}));
    parse(p, median_val, Q1, Q3, n, varargin{:});
    
    alpha = p.Results.alpha;
    method = p.Results.method;
    z = norminv(1 - alpha/2);  % 1.96 for alpha=0.05
    
    % Calculate IQR width
    IQR_width = Q3 - Q1;
    
    % Estimate standard error of the median
    switch method
        case 'logistic'
            % Logistic distribution approximation (most common in medical stats)
            % For logistic: SD = IQR / ln(3) ≈ IQR / 1.0986
            % f(median) = 1/(4*SD) → SE = 1/(2*f(median)*sqrt(n)) = IQR/(1.35*sqrt(n))
            SE_median = IQR_width / (1.35 * sqrt(n));
        case 'normal'
            % Normal approximation: SD ≈ IQR / 1.35
            % f(median) = 1/(sqrt(2*pi)*SD) ≈ 0.54/IQR
            SE_median = IQR_width / (1.08 * sqrt(n));
        otherwise
            error('Unknown method');
    end
    
    % Calculate confidence interval
    CI_lower = median_val - z * SE_median;
    CI_upper = median_val + z * SE_median;
    
    % Display results
    fprintf('\n=== Median Confidence Interval Calculation ===\n');
    fprintf('Median: %.1f\n', median_val);
    fprintf('IQR: [%.1f, %.1f] (width = %.1f)\n', Q1, Q3, IQR_width);
    fprintf('Sample size: n = %d\n', n);
    fprintf('Method: %s\n', method);
    fprintf('Standard error of median: %.4f\n', SE_median);
    fprintf('z = %.4f (for %.1f%% CI)\n', z, (1-alpha)*100);
    fprintf('95%% CI for median: [%.4f, %.4f]\n', CI_lower, CI_upper);
    
end

function plot_fig3_results(Fig3_results,folder)
data=struct('Fig3_results',{Fig3_results});
colors={[.894,.102,.110],[.216,.494,.722],[.302,.686,.290],[.596,.306,.639],[1,.498,0]};
labels={'Low (57/100,000 population)','Low-middle (140/100,000 population)',...
 'Moderate (283/100,000 population)','Moderate-high (446/100,000 population)','High (736/100,000 population)'};
titles={'(A) Low transmissibility and low severity (H1N1pdm09)',...
 '(B) Low transmissibility and high severity (Ebola)',...
 '(C) High transmissibility and low severity (SARS-CoV-2)',...
 '(D) High transmissibility and high severity (SARS-CoV-1)'};
tags={'Fig3_Avoiding_Overload','Fig3_Reduction'};
for mode=1:2
 target=fullfile(folder,[tags{mode},'.png']);
 fig=figure('Visible','off','Position',[100,100,1400,1300],'Color','white');
 for v=1:4
  ax=axes(fig,'Position',[.115+.47*mod(v-1,2),.565-.465*floor((v-1)/2),.365,.355]);hold(ax,'on');
  for hi=1:5
   M=data.Fig3_results{v,hi};fc=M(:,13);
   if mode==1,x=1-M(:,1);else,x=-M(:,7)*100;end
   % Same semi-transparent filled region and line treatment as original Fig3.
   fill(ax,[x;flip(x)],[fc;zeros(size(fc))],colors{hi},'FaceAlpha',.15,...
    'EdgeColor','none','HandleVisibility','off');
   plot(ax,x,fc,'Color',colors{hi},'LineWidth',2.2,'DisplayName',labels{hi});
  end
  ylim(ax,[0,.5]);yticks(ax,0:.1:.5);yticklabels(ax,{'0%','10%','20%','30%','40%','50%'});
  if mode==1
   xlim(ax,[0,1]);xticks(ax,0:.1:1);xticklabels(ax,arrayfun(@(q)sprintf('%g%%',q),0:10:100,'UniformOutput',false));
   xlabeltext='Probability of avoiding overload';
  else
   xlim(ax,[0,60]);xticks(ax,0:10:60);xlabeltext='Reduction in overload probability (pp)';
  end
  set(ax,'FontName','Times New Roman','FontSize',16,'Box','off','LineWidth',1.2,...
   'TickDir','out','TickLength',[.02,.02],'GridLineStyle','--','GridAlpha',.3);
  grid(ax,'on');
  xtickangle(ax,0);
  heading=title(ax,titles{v},'FontName','Times New Roman','FontSize',17,'FontWeight','bold');
  heading.Units='normalized';heading.Position=[.5,1.055,0];
  if v>=3,xlabel(ax,xlabeltext,'FontName','Times New Roman','FontSize',17,'FontWeight','bold');end
  if mod(v,2)==1
   ylabel(ax,{'Alternate care site capacity','(% of traditional hospital capacity)'},...
    'FontName','Times New Roman','FontSize',17,'FontWeight','bold');
  end
  if v==1
   % Explicit positions avoid MATLAB compressing multiline legend entries.
   legend(ax,'off');
   left=.035;if mode==2,left=.43;end
   text(ax,left,.965,'Traditional hospital capacity level','Units','normalized',...
    'FontName','Times New Roman','FontSize',15,'FontWeight','bold',...
    'VerticalAlignment','top','Clipping','off');
   for item=1:5
    yy=.86-(item-1)*.08;
    plot(ax,[left,left+.07]*diff(xlim(ax))+min(xlim(ax)),[yy,yy]*.5,...
     'Color',colors{item},'LineWidth',2.2,'HandleVisibility','off','Clipping','off');
    text(ax,left+.085,yy,labels{item},'Units','normalized',...
     'FontName','Times New Roman','FontSize',14,'VerticalAlignment','middle',...
     'Clipping','off');
   end
  end
 end
 set(fig,'PaperPositionMode','auto');
 temporary_png=[tempname,'.png'];print(fig,temporary_png,'-dpng','-r300');close(fig);
 movefile(temporary_png,target,'f');
end
end

function fig = plot_hybrid_virus_histograms(HybridVirus)
% Plot histograms for the last 8 parameters of the hybrid virus
% Mark original virus baseline values on x-axis with different colors
%
% Input:
%   HybridVirus - Structure with fields:
%       .samples          - 10 x n_samples matrix
%       .param_names      - Cell array of parameter names
%       .source_viruses   - Cell array of virus names
%       .baseline_matrix  - 10 x 4 matrix
%       .pert_min         - Minimum perturbation values (10 x 1)
%       .pert_max         - Maximum perturbation values (10 x 1)
%
% Output:
%   fig - Figure handle

% Get hybrid virus data
samples         = HybridVirus.samples;          % 10 x n_samples matrix
param_names     = HybridVirus.param_names;
source_viruses  = HybridVirus.source_viruses;
baseline_matrix = HybridVirus.baseline_matrix;  % 10 x 4 matrix

% Parameters to plot (last 8: indices 3-10)
param_indices = 3:10;
n_params = length(param_indices);
% Sample count is implicit in the histogram input.

% Create figure with tighter subplot spacing
fig = figure('Position', [100, 100, 1400, 900]);

% Colors for original viruses
virus_colors = {'r', 'b', 'g', 'm'};

% Adjust subplot spacing - tighter layout
for i = 1:n_params
    p_idx = param_indices(i);
    param_name = param_names{p_idx};
    
    subplot(2, 4, i);
    
    % Plot histogram with counts (not probability)
    histogram(samples(p_idx, :), 30, 'FaceColor', [0.3, 0.6, 0.8], ...
              'EdgeColor', 'white', 'FaceAlpha', 0.7);
    hold on;
    
    % Mark original virus baseline values on x-axis
    baseline_values = baseline_matrix(p_idx, :);
    y_max = max(histcounts(samples(p_idx, :), 30)) * 1.25;
    
    for v = 1:4
        % Add vertical line
        line([baseline_values(v), baseline_values(v)], [0, y_max * 0.75], ...
             'Color', virus_colors{v}, 'LineWidth', 2.5, 'LineStyle', '--');
        
        % Check if this baseline value is too close to any previous one
        offset = 0;
        threshold = (max(baseline_values) - min(baseline_values)) * 0.05; % 5% of total range
        for prev_v = 1:v-1
            if abs(baseline_values(v) - baseline_values(prev_v)) < threshold
                % If current is to the right of previous, offset right; otherwise offset left
                if baseline_values(v) > baseline_values(prev_v)
                    offset = 0.05 * (max(baseline_values) - min(baseline_values));
                else
                    offset = -0.05 * (max(baseline_values) - min(baseline_values));
                end
                break;
            end
        end
        
        % Add virus name label with possible horizontal offset
        text(baseline_values(v) + offset, y_max * 0.82, source_viruses{v}, ...
             'HorizontalAlignment', 'center', 'FontSize', 14, ...
             'Color', virus_colors{v}, 'FontWeight', 'bold', ...
             'Rotation', 90);
    end
    
    hold off;
    
    % Set x-axis label based on parameter
    if contains(param_name, 'pa') || contains(param_name, 'k')
        xlabel('Proportion', 'FontSize', 20);
    else
        xlabel('Days', 'FontSize', 20);
    end
    
    if mod(i, 4) == 1
        ylabel('Count', 'FontSize', 20);
    end

    title(param_name, 'FontSize', 20, 'FontWeight', 'bold');
    
    grid on;
    box on;
    set(gca, 'FontSize', 18);
    ylim([0, y_max]);
    xrg = (HybridVirus.pert_max(p_idx) - HybridVirus.pert_min(p_idx)) * 0.1;
    xlim([HybridVirus.pert_min(p_idx) - xrg, HybridVirus.pert_max(p_idx) + xrg]);
end

% Tighten subplot spacing
set(gcf, 'Color', 'white');
for i = 1:n_params
    subplot(2, 4, i);
    pos = get(gca, 'Position');
    % Reduce gaps between subplots
    pos(1) = 0.06 + mod(i-1, 4) * 0.235;   % Adjust horizontal position
    pos(2) = 0.54 - floor((i-1)/4) * 0.45; % Adjust vertical position
    pos(3) = 0.20;  % Width
    pos(4) = 0.35;  % Height
    set(gca, 'Position', pos);
end

% Add suptitle
sgtitle('Hybrid Virus Parameter Distributions (PERT Sampling from 4 Source Viruses)', ...
        'FontSize', 22, 'FontWeight', 'bold');

% Save figure (commented out - uncomment if needed)
% set(gcf, 'Units', 'inches', 'PaperPosition', [0 0 10 6]);
% saveas(gcf, fullfile(output_folder, 'Hybrid_Virus_Histograms.png'));

end

function fig = plot_hypothetical_pathogen_results(FigS3_results, R0_values, ps_values)
% ========== Plot Figure S2: Unknown Virus Analysis ==========
% Plot probability of hospital capacity exceedance as function of R0 and ps
% Subplot 1: FC = 0%, Subplot 2: FC = 50%
%
% Input arguments:
%   FigS3_results - Cell array containing probability results
%                   Format: {i,j} = [P_FC0, P_FC50] or [P_FC0; P_FC50]
%   R0_values - Vector of R0 parameter values
%   ps_values - Vector of ps parameter values (proportion of severe cases)
%
% Output:
%   fig - Figure handle

% Input validation
if nargin < 3
    error('Error: All three input arguments (FigS3_results, R0_values, ps_values) are required.');
end

% Validate FigS3_results is a cell array
if ~iscell(FigS3_results)
    error('Error: FigS3_results must be a cell array.');
end

% Validate R0_values and ps_values are vectors
if ~isvector(R0_values) || ~isvector(ps_values)
    error('Error: R0_values and ps_values must be vectors.');
end

% Check dimensions match
n_R0_expected = length(R0_values);
n_ps_expected = length(ps_values);
[n_R0_actual, n_ps_actual] = size(FigS3_results);

if n_R0_actual ~= n_R0_expected || n_ps_actual ~= n_ps_expected
    warning('Dimension mismatch: FigS3_results is %dx%d but R0_values and ps_values suggest %dx%d', ...
            n_R0_actual, n_ps_actual, n_R0_expected, n_ps_expected);
end

% Extract probability for both FC scenarios
n_R0 = size(FigS3_results, 1);
n_ps = size(FigS3_results, 2);
probS2_all = zeros(n_R0, n_ps, 4);  % 3D array: [R0, ps, fc_idx]

for i = 1:n_R0
    for j = 1:n_ps
        % Check if cell contains valid data
        if isempty(FigS3_results{i, j})
            warning('Empty cell at position (%d, %d), skipping...', i, j);
            continue;
        end
        probS2_all(i, j, 1) = FigS3_results{i, j}(3, 1) * 100;  % FC = 0%
        probS2_all(i, j, 2) = FigS3_results{i, j}(4, 1) * 100;  % FC = 50%
        probS2_all(i, j, 3) = FigS3_results{i, j}(1, 1) * 100;  % FC = 0%
        probS2_all(i, j, 4) = FigS3_results{i, j}(2, 1) * 100;  % FC = 50%
    end
end

% Create figure with 1x2 subplots
fig = figure('Position', [250, 100, 1000, 900]);
fc_titles = {'(A) Cap_H = 736/100,000 population, FC = 0%', ...
    '(B) Cap_H = 736/100,000 population, FC = 50%', ...
    '(C) Cap_H = 283/100,000 population, FC = 0%', ...
    '(D) Cap_H = 283 /100,000 population, FC = 50%'};

for fc_idx = 1:4
    subplot(2, 2, fc_idx);
    pos_x = 0.03 + 0.40 * mod(fc_idx-1, 2);
    pos_y = 0.55 - 0.47 * floor((fc_idx-1)/2);
    set(gca, 'Position', [pos_x, pos_y, 0.50, 0.39]);
    prob_percent = probS2_all(:, :, fc_idx);
    
    % Filled contour
    contourf(R0_values, ps_values, prob_percent', 20, 'LineColor', 'none');
    hold on;
    
    % Contour lines with labels
    [M, c] = contour(R0_values, ps_values, prob_percent', [10, 30, 50, 70, 90], ...
                     'ShowText', 'on', 'LineColor', [0.5 0.5 0.5], 'LineWidth', 0.6);
    clabel(M, c, 'FontSize', 11, 'Color', [0.3 0.3 0.3], 'FontName', 'Times New Roman');

    % Colorbar
    cmap_full = parula(256);
    cmap_mid  = cmap_full(80:250,:);
    colormap(cmap_mid); 
    clim([0, 100]);
    if mod(i, 3)==1
        bar_c = colorbar; 
        set(bar_c, Position = [0.895,0.08,0.017,0.860]);
        annotation('textbox',[0.863,0.915,0.1,0.1], String = sprintf('Overload\n probability (%%)'),...
            HorizontalAlignment='center', VerticalAlignment='middle', ...
            FontName = 'Times New Roman', FontSize = 15, EdgeColor='none');
        set(bar_c, 'FontSize', 13, 'FontName', 'Times New Roman');
    end 

    % Labels and title
    if fc_idx > 2
        xlabel('R_0 (Basic reproduction number)', 'FontSize', 13, 'FontName', 'Times New Roman');
    end
    
    if mod(fc_idx, 2) == 1
        ylabel('p_s (Proportion of severe cases)', 'FontSize', 13, 'FontName', 'Times New Roman');
    end
    
    title(fc_titles{fc_idx}, 'FontSize', 14, 'FontWeight', 'bold', 'FontName', 'Times New Roman');

    % Axis settings
    set(gca, 'FontSize', 15, 'FontName', 'Times New Roman');
    set(gca, 'YDir', 'normal');
    xlim([min(R0_values), max(R0_values)]);
    ylim([min(ps_values), max(ps_values)]);
    axis square;
end

% Print statistics to command window
fprintf('\n========== FigS2 Results Summary ==========\n');
fprintf('Parameter ranges:\n');
fprintf('  R_0: [%.2f, %.2f]\n', R0_values(1), R0_values(end));
fprintf('  p_s: [%.1f%%, %.1f%%]\n', ps_values(1)*100, ps_values(end)*100);
fprintf('\nProbability of capacity exceedance:\n');
fprintf('  FC = 0%%:  Range [%.1f%%, %.1f%%]\n', ...
        min(probS2_all(:,:,1), [], 'all'), max(probS2_all(:,:,1), [], 'all'));
fprintf('  FC = 50%%: Range [%.1f%%, %.1f%%]\n', ...
        min(probS2_all(:,:,2), [], 'all'), max(probS2_all(:,:,2), [], 'all'));
fprintf('==========================================\n');

% ========== Extract R0 values at 10% and 90% probability contours ==========
% fprintf('\n========== R0 VALUES AT 10%% AND 90%% PROBABILITY ==========\n');
% 
% for fc_idx = 1:4  % 4 subplots
%     if fc_idx == 1
%         prob_data = probS2_all(:, :, 1);
%         cap_label = 'Cap_H=736, FC=0%';
%     elseif fc_idx == 2
%         prob_data = probS2_all(:, :, 2);
%         cap_label = 'Cap_H=736, FC=50%';
%     elseif fc_idx == 3
%         prob_data = probS2_all(:, :, 3);
%         cap_label = 'Cap_H=283, FC=0%';
%     else
%         prob_data = probS2_all(:, :, 4);
%         cap_label = 'Cap_H=283, FC=50%';
%     end
% 
%     fprintf('\n--- %s ---\n', cap_label);
% 
%     for prob = [10, 90]
%         % Extract contour line at target probability
%         [M, c] = contour(R0_values, ps_values, prob_data', [prob prob]);
% 
%         if ~isempty(c)
%             idx = 1;
%             all_R0 = [];
%             all_ps = [];
%             % Parse contour matrix
%             while idx < size(M, 2)
%                 num_pts = M(2, idx);
%                 if num_pts > 0
%                     pts = M(:, idx+1:idx+num_pts);
%                     all_R0 = [all_R0; pts(1,:)'];
%                     all_ps = [all_ps; pts(2,:)'];
%                     idx = idx + num_pts + 1;
%                 else
%                     break;
%                 end
%             end
% 
%             % Find R0 at minimum and maximum ps
%             [~, min_idx] = min(all_ps);
%             [~, max_idx] = max(all_ps);
% 
%             fprintf('  P=%d%%: min p_s=%.4f -> R0=%.4f, max p_s=%.4f -> R0=%.4f\n', ...
%                 prob, all_ps(min_idx), all_R0(min_idx), all_ps(max_idx), all_R0(max_idx));
%         end
%     end
% end
% fprintf('========================================================\n');

end

function fig = plot_overload_curves(Fig3_results_cell)
% Plot hospital capacity exceedance probability curves (beautified version)
%
% Input:
%   Fig3_results_cell - 4x5 cell array containing results for each virus and capacity threshold
%
% Output:
%   fig - Figure handle

% Create figure window with clean white background
fig = figure('Position', [100, 100, 1200, 950], 'Color', 'white');

% Use aesthetically pleasing color scheme (from colorbrewer2.org Set1)
colors = {[0.894, 0.102, 0.110], ...  % Red
          [0.216, 0.494, 0.722], ...  % Blue
          [0.302, 0.686, 0.290], ...  % Green
          [0.596, 0.306, 0.639], ...  % Purple
          [1.000, 0.498, 0.000]};     % Orange

% Capacity labels for legend
capacity_labels = {'Low (57/100,000 population)', ...
                   'Low-middle (140/100,000 population)', ...
                   'Moderate (283/100,000 population)', ...
                   'Moderate-high (446/100,000 population)', ...
                   'High (736/100,000 population)'};

% Virus names with detailed descriptions
virus_names = {'(A) Low transmissibility and low severity (H1N1pdm09)', ...
               '(B) Low transmissibility and high severity (Ebola)', ...
               '(C) High transmissibility and low severity (SARS-CoV-2)', ...
               '(D) High transmissibility and high severity (SARS-CoV-1)'};

% Y-axis label
y_label = sprintf('Community care facility capacity \n (%% of traditional hospital capacity)');

% Loop through all 4 viruses
for virus = 1:4
    subplot(2, 2, virus);
    pos_x = 0.11 + 0.46 * mod(virus-1, 2);
    pos_y = 0.55 - 0.47 * floor((virus-1)/2);
    set(gca, 'Position', [pos_x, pos_y, 0.39, 0.39]);
    hold on;
    
    % Plot curves for different hospital capacities
    for th = 1:5
        Results = Fig3_results_cell{virus, th};
        p = Results(:, 1);              % Column 1: Probability p
        fc = Results(:, end);           % Last column: fc_impl_prop
        
        % Plot smooth curve with beautiful colors
        plot(p, fc, 'Color', colors{th}, 'LineWidth', 2.5, ...
             'DisplayName', capacity_labels{th});
        
        % Add subtle filled area below the curve for visual appeal
        fill([p; flip(p)], [fc; zeros(size(fc))], colors{th}, ...
             'FaceAlpha', 0.15, 'EdgeColor', 'none', ...
             'HandleVisibility', 'off');
    end
    
    hold off;
    
    % Configure axes
    % set(gca, 'XDir', 'reverse');        % Reverse x-axis direction
    xlim([0, 1]);
    xticks(0:0.1:1); % Set x-axis ticks as percentages (10% intervals)
    xticklabels({'0%', '10%', '20%', '30%', '40%', '50%', '60%', '70%', '80%', '90%', '100%'});
    xtickangle(0);                      % Horizontal x-axis labels

    % Set y-axis ticks dynamically based on data range
    ylimits = ylim;
    y_max = ylimits(2);
    yticks(0:0.1:y_max);
    yticklabels(arrayfun(@(x) sprintf('%d%%', x*100), 0:0.1:y_max, 'UniformOutput', false));
    ytickangle(0);

    % Set x-label only for subplots 3 and 4 (bottom row)
    if virus == 3 || virus == 4
        xlabel('Overload probability', 'FontSize', 16, 'FontWeight', 'bold');
    end
    
    % Set y-label only for subplots 1 and 3 (left column)
    if virus == 1 || virus == 3
        ylabel(y_label, 'FontSize', 16, 'FontWeight', 'bold');
    end
    
    t = title(virus_names{virus}, 'FontSize', 18, 'FontWeight', 'bold');
    t.Position(2) = t.Position(2) + 0.01;  % Move title up
    
    % Beautify axes appearance - remove top and right borders
    set(gca, 'FontSize', 16, 'FontName', 'Times New Roman', ...
             'Box', 'off', 'LineWidth', 1.2, ...
             'TickDir', 'out', 'TickLength', [0.02, 0.02]);
    grid on;
    set(gca, 'GridLineStyle', '--', 'GridAlpha', 0.3);
    
    % Add legend in top-left corner only for the first subplot
    if virus == 1
        lgd = legend('Location', 'northeast', 'FontSize', 16, 'Box', 'off');
        lgd.Title.String = 'Traditional hospital capacity level';
        lgd.Title.FontSize = 16;
        lgd.Title.FontWeight = 'bold';
        set(lgd, 'String', capacity_labels);    
    else
        legend off;
    end
end

end

function fig = plot_overload_probability_bars(Fig3_results_cell)
% Plot overload probability bar charts (beautified version)
%
% Input:
%   Fig3_results_cell - 4x5 cell array containing results for each virus and capacity threshold
%                       Each cell is a 14x7 matrix, first three columns: [mean, lower, upper]
%                       Column 7: fc_impl_prop = [0:0.04:0.48 0.5] (14 values total)
%
% Output:
%   fig - Figure handle

% Row indices to extract (corresponding to fc_impl_prop = 0, 0.08, 0.16, 0.32, 0.50)
target_props = [0, 0.08, 0.16, 0.32, 0.50];
fc_prop_full = [0:0.04:0.48 0.5];

% Find row indices
target_rows = zeros(1, length(target_props));
for i = 1:length(target_props)
    target_rows(i) = find(abs(fc_prop_full - target_props(i)) < 1e-10);
end

% Virus names and colors
viruses = {'Influenza', 'Ebola', 'SARS-CoV-2', 'SARS-CoV-1'};
virus_colors = {[0.216, 0.494, 0.722], ...  % Blue
                [0.894, 0.102, 0.110], ...  % Red
                [0.302, 0.686, 0.290], ...  % Green
                [0.596, 0.306, 0.639]};     % Purple

% Traditional hospital capacity set
Cap_H = [57, 140, 283, 446, 736];

% Create figure
fig = figure('Position', [300, 100, 1000, 1000], 'Color', 'white');

% Loop over each subplot (5 rows of Cap_H)
for col = 1:5
    subplot(5, 1, col);
    
    % Store data for current column (4 viruses)
    means = zeros(4, 5);
    lows  = zeros(4, 5);
    highs = zeros(4, 5);
    
    for virus_idx = 1:4
        data_matrix = Fig3_results_cell{virus_idx, col};
        means(virus_idx, :) = data_matrix(target_rows, 1)';
        lows(virus_idx, :)  = data_matrix(target_rows, 2)';
        highs(virus_idx, :) = data_matrix(target_rows, 3)';
    end
    
    % Draw grouped bar chart
    x = 1:4;
    bar_width = 0.14;
    x_offset = linspace(-0.28, 0.28, 5);
    
    hold on;
    
    for virus_idx = 1:4
        x_pos = x(virus_idx) + x_offset;
        
        for prop_idx = 1:5
            % Create bar
            bar(x_pos(prop_idx), means(virus_idx, prop_idx), bar_width, ...
                'FaceColor', virus_colors{virus_idx}, ...
                'EdgeColor', 'white', ...
                'LineWidth', 0.5, ...
                'FaceAlpha', 0.8);
            
            % Add error bar
            errorbar(x_pos(prop_idx), means(virus_idx, prop_idx), ...
                     means(virus_idx, prop_idx) - lows(virus_idx, prop_idx), ...
                     highs(virus_idx, prop_idx) - means(virus_idx, prop_idx), ...
                     'Color', [0.2, 0.2, 0.2], ...
                     'LineStyle', 'none', ...
                     'LineWidth', 1.2, ...
                     'CapSize', 8);
        end
    end
    hold off;
    
    % Set plot properties
    xlim([0.5, 4.5]);
    ylim([0, 1]);
    xticks(1:4);
    xticklabels(viruses);
    xtickangle(0);
    
    ylabel('Overload probability', 'FontSize', 13, 'FontWeight', 'bold');
    title(sprintf('Traditional hospital capacity: %d beds per 100,000 population', Cap_H(col)), ...
          'FontSize', 28, 'FontWeight', 'bold');
    
    % Beautify axes appearance
    set(gca, 'FontSize', 11, 'FontName', 'Arial', ...
             'Box', 'off', 'LineWidth', 1.2, ...
             'TickDir', 'out', 'TickLength', [0.01, 0.01]);
    grid on;
    set(gca, 'GridLineStyle', '--', 'GridAlpha', 0.25);
    
    % Set y-axis ticks as percentages
    yticks(0:0.2:1);
    yticklabels({'0%', '20%', '40%', '60%', '80%', '100%'});
    ylim([0, 1]);
end

% Add text note about Fangcang proportions (bottom of figure)
annotation('textbox', [0.05, 0.02, 0.7, 0.03], ...
           'String', 'Note: For each pathogen, bars from left to right represent implementation proportions: 0%, 8%, 16%, 32%, and 50%', ...
           'FontSize', 12, ...
           'FontName', 'Arial', ...
           'HorizontalAlignment', 'right', ...
           'LineStyle', 'none', ...
           'FontWeight', 'normal');

end

function fig = plot_sensitivity_heatmap(Fig4_results, pa_range, t_care_range, ...
    pa_baseline, t_care_baseline)
% ========== Plot Figure 4: Sensitivity Analysis Heatmap ==========
% Plot probability of hospital capacity exceedance as function of pa and t_care
% Subplot 1: FC = 0%, Subplot 2: FC = 50%
%
% Input arguments:
%   Fig4_results - Cell array containing probability results
%                  Format: {i,j} = [P_FC0, P_FC50] or [P_FC0; P_FC50]
%   pa_range - Vector of p_a parameter values
%   t_care_range - Vector of t_care parameter values
%
% Output:
%   fig - Figure handle
% Set baseline parameters
% Reference values are supplied from S1.

% Extract probability for both FC scenarios
n_pa = size(Fig4_results, 1);
n_tc = size(Fig4_results, 2);
prob_all = zeros(n_pa, n_tc, 4);  % 3D array: [pa, tc, fc_idx]

for i = 1:n_pa
    for j = 1:n_tc
        prob_all(i, j, 1) = Fig4_results{i, j}(3, 1) * 100;  % FC = 0%
        prob_all(i, j, 2) = Fig4_results{i, j}(4, 1) * 100;  % FC = 50%
        prob_all(i, j, 3) = Fig4_results{i, j}(1, 1) * 100;  % FC = 0%
        prob_all(i, j, 4) = Fig4_results{i, j}(2, 1) * 100;  % FC = 50%
    end
end

% Find baseline indices
[~, idx_pa] = min(abs(pa_range - pa_baseline));
[~, idx_tc] = min(abs(t_care_range - t_care_baseline));
baseline_values = squeeze(prob_all(idx_pa, idx_tc, :));

% Create figure with 2x2 subplots
fig = figure('Position', [250, 100, 1000, 900]);
fc_titles = {'(A) Cap_H = 736/100,000 population, FC = 0%', ...
    '(B) Cap_H = 736/100,000 population, FC = 50%', ...
    '(C) Cap_H = 283/100,000 population, FC = 0%', ...
    '(D) Cap_H = 283 /100,000 population, FC = 50%'};

for fc_idx = 1:4
    subplot(2, 2, fc_idx);
    pos_x = 0.03 + 0.40 * mod(fc_idx-1, 2);
    pos_y = 0.55 - 0.47 * floor((fc_idx-1)/2);
    set(gca, 'Position', [pos_x, pos_y, 0.50, 0.39]);

    prob_percent = prob_all(:, :, fc_idx);
    % Filled contour
    contourf(pa_range, t_care_range, prob_percent', 20, 'LineColor', 'none');
    hold on;
    
    % Contour lines with labels
    [M, c] = contour(pa_range, t_care_range, prob_percent', [10, 30, 50, 70, 90], ...
                     'ShowText', 'on', 'LineColor', [0.5 0.5 0.5], 'LineWidth', 0.6);
    clabel(M, c, 'FontSize', 10, 'Color', [0.3 0.3 0.3], 'FontName', 'Times New Roman');
    
    % Colorbar
    cmap_full = parula(256);
    cmap_mid  = cmap_full(80:250,:);
    colormap(cmap_mid); 
    clim([0, 100]);
    if mod(i, 3)==1
        bar_c = colorbar; 
        set(bar_c, Position = [0.895,0.08,0.017,0.860]);
        annotation('textbox',[0.863,0.915,0.1,0.1], String = sprintf('Overload\n probability (%%)'),...
            HorizontalAlignment='center', VerticalAlignment='middle', ...
            FontName = 'Times New Roman', FontSize = 15, EdgeColor='none');
        set(bar_c, 'FontSize', 13, 'FontName', 'Times New Roman');
    end 
    
    % Labels and title
    if fc_idx > 2
        xlabel('p_a (Proportion of cases who are eventually ascertained)', 'FontSize', 13, 'FontName', 'Times New Roman');
    end
    
    if mod(fc_idx, 2) == 1
        ylabel('1/{\phi}_H (Time from symptom onset to admission, days)', 'FontSize', 13, 'FontName', 'Times New Roman');
    end
    
    title(fc_titles{fc_idx}, 'FontSize', 14, 'FontWeight', 'bold', 'FontName', 'Times New Roman');
    
    % Axis settings
    set(gca, 'FontSize', 15, 'FontName', 'Times New Roman');
    set(gca, 'YDir', 'normal');
    xlim([min(pa_range), max(pa_range)]);
    ylim([min(t_care_range), max(t_care_range)]);
    axis square;
    
    % Mark baseline point
    plot(pa_baseline, t_care_baseline, 'rp', 'MarkerSize', 16, 'LineWidth', 2, 'MarkerFaceColor', 'r');
    
    % Dashed lines to axes
    plot([pa_baseline, pa_baseline], [min(t_care_range), t_care_baseline], ...
         'r--', 'LineWidth', 1.2, 'Color', [0.8 0.2 0.2]);
    plot([min(pa_range), pa_baseline], [t_care_baseline, t_care_baseline], ...
         'r--', 'LineWidth', 1.2, 'Color', [0.8 0.2 0.2]);
    
    % Baseline annotation
    text(pa_baseline + 0.03, t_care_baseline - 0.15, ...
    sprintf(['Baseline (p_a = %.2f, 1/phi_H = %.1f days):\n', ...
             'Overload probability = %.1f%%'], ...
    pa_baseline, t_care_baseline, baseline_values(fc_idx)), ...
    'FontSize', 12, 'Color', 'r', 'FontName', 'Times New Roman', ...
    'FontWeight', 'bold');

    % Calculate new point coordinates
    pa_new = (pa_baseline + 1) / 2;
    t_care_new = (t_care_baseline + 1) / 2;

    % Find indices for new point
    [~, idx_pa_new] = min(abs(pa_range - pa_new));
    [~, idx_tc_new] = min(abs(t_care_range - t_care_new));
    new_point_value = prob_all(idx_pa_new, idx_tc_new, fc_idx);

     % Mark new point
    plot(pa_new, t_care_new, 'rp', 'MarkerSize', 14, 'LineWidth', 2, 'MarkerFaceColor', 'r');

     % Dashed lines to axes for new point (optional)
    plot([pa_new, pa_new], [min(t_care_range), t_care_new], ...
         'r--', 'LineWidth', 1.2, 'Color', [0.8 0.2 0.2]);
    plot([min(pa_range), pa_new], [t_care_new, t_care_new], ...
         'r--', 'LineWidth', 1.2, 'Color', [0.8 0.2 0.2]);

     % New point annotation (optional)
    text(pa_new - 0.22, t_care_new + 0.4, ...
         sprintf('New point (p_a = %.2f, 1/phi_H = %.1f days):\nOverload probability = %.1f%%', ...
         pa_new, t_care_new, new_point_value), ...
         'FontSize', 12, 'Color', 'r', 'FontName', 'Times New Roman', ...
         'FontWeight', 'bold', 'BackgroundColor', 'none');
    set(gca, 'FontName', 'Times New Roman')

end

% Print statistics to command window
fprintf('\n========== Sensitivity Analysis Results Summary ==========\n');
fprintf('Parameter ranges:\n');
fprintf('  p_a: [%.2f, %.2f] (baseline: %.2f), %d points\n', ...
        pa_range(1), pa_range(end), pa_baseline, length(pa_range));
fprintf('  t_care: [%.1f, %.1f] days (baseline: %.1f), %d points\n', ...
        t_care_range(1), t_care_range(end), t_care_baseline, length(t_care_range));
fprintf('\nProbability of capacity exceedance:\n');
fprintf('  FC = 0%%:  Range [%.1f%%, %.1f%%], Baseline: %.1f%%\n', ...
        min(prob_all(:,:,1), [], 'all'), max(prob_all(:,:,1), [], 'all'), baseline_values(1));
fprintf('  FC = 50%%: Range [%.1f%%, %.1f%%], Baseline: %.1f%%\n', ...
        min(prob_all(:,:,2), [], 'all'), max(prob_all(:,:,2), [], 'all'), baseline_values(2));
fprintf('  Reduction at baseline: %.1f percentage points\n', baseline_values(1) - baseline_values(2));
fprintf('================================================================\n');

end
