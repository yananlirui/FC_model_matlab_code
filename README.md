# FC_model: alternate care sites and hospital strain

MATLAB code and saved results accompanying *Exploring the impact of alternate
care sites on hospital strain in the early stages of future pandemics:
a modeling study*.

## Study and analyses

An 11-compartment stochastic transmission model represents disease progression,
admission to traditional hospitals or alternate care sites (ACSs), transfers,
recovery, and death over 100 days. The main analyses use a **1/4-day** time step,
10,000 simulations per scenario, a population of 100,000, and 20 initially
exposed individuals. Traditional hospital capacity is 57, 140, 283, 446, or 736
beds per 100,000 population. Background occupancy follows Beta(14.6364, 5.8474).

Four representative pathogen profiles inform parameter construction and
representative analyses. They are not four additional strata of the potential
future PHEIC-level pathogen grid. That grid combines 10 transmissibility levels,
10 severity levels, five hospital capacities, and two ACS settings, with 10,000
simulations per scenario (10,000,000 simulations).

## Project files

```text
FC_model_main.m
README.md
functions/
    fc01_prepare_parameters.m
    fc02_run_epidemic_simulations.m
    fc03_analyze_simulation_results.m
    fc04_generate_figures.m
    fc05_generate_tables.m
    fc_project_files.m
    FC_model_reproducibility.json
output/
    FC_model_frozen_inputs.mat
    FC_model_final_results.mat
    FC_model_final_results.xlsx
    Fig3_Overload_probability.png
    Fig4_ACS_effectiveness.png
    Fig5_Future_pathogens.png
    FigS1_Potential_future_pathogen_parameter_distributions.png
    FigS2_Parameter_substitution.png
    FigS3_ACS_avoiding_overload.png
    FigS4_Probability_of_avoiding_hospital_overload.png
    FigS5_Sensitivity_analysis.png
```

Module 01 reads the released frozen inputs. Module 02 contains the transmission
model and simulation runner. Module 03 validates and analyzes simulation results.
Modules 04 and 05 generate all manuscript figures and tables. The unnumbered
module provides shared file and checksum utilities. Integrity records are in
`functions/FC_model_reproducibility.json`.

The frozen-input MAT contains parameter samples and IDs, the corrected production
severity grid, occupancy samples, reference baselines, task definitions, random
streams, and pairing metadata. The results MAT contains individual saved outcomes,
paired comparisons, statistical summaries, confidence intervals, and Bootstrap
audit data. Repeated scenario inputs are stored once and can be restored without
loss through the result reader. Neither file is an external-workbook template.

## Download the complete data

**Install Git LFS before cloning.** Both MAT files are stored with Git LFS.
The result MAT is approximately 361 MiB and the frozen-input MAT approximately
76 MiB; use the downloaded release sizes/checksums as the authoritative values.

```bash
git lfs install
git clone https://github.com/yananlirui/FC_model_matlab_code.git
cd FC_model_matlab_code
git lfs pull
git lfs fsck
```

Do not use an ordinary source ZIP as a substitute for this procedure unless it
contains the actual LFS objects. The MAT files must be binary data, not small
text files beginning with `version https://git-lfs.github.com/spec/v1`.

## Software requirements

- MATLAB R2026b; local validation used R2026b Update 1 on Windows (PCWIN64).
- Statistics and Machine Learning Toolbox for simulation and statistical analysis.
- Parallel Computing Toolbox only when parallel simulation is requested.
- Times New Roman for matching the supplied figure typography.

The workbook writer is entirely MATLAB-based and creates its data, formatting,
and layout from scratch using XML/ZIP processing. It requires no Python,
Microsoft Excel, external Excel template, COM, ActiveX, or .NET. Linux and macOS
have not been validated for this release. No authors' server access is needed.

## Mode 1: reproduce figures and tables from saved results (default)

From the project directory in MATLAB:

```matlab
FC_model_main
```

This reads the saved MAT files, generates all eight figures, and creates the
10-sheet workbook if it does not already exist. An existing workbook is preserved.
It does not draw parameters, run transmission simulations, or recompute statistics
or confidence intervals. To write a separate presentation copy:

```matlab
FC_MODEL_MODE = 'plot';
FC_MODEL_PLOT_DEST = fullfile(pwd, 'presentation_copy');
FC_model_main
```

To access individual outcomes with their original scenario fields restored:

```matlab
addpath('functions');
r = fc03_analyze_simulation_results('load_saved_results', ...
    fullfile('output', 'FC_model_final_results.mat'));
```

## Mode 2: run full simulations and reproduce all results

**WARNING:** Full reproduction involves a large number of stochastic
simulations and is highly computationally intensive. Depending on
the available computational resources, completing all analyses
may require a substantial amount of time.

```matlab
FC_MODEL_MODE = 'simulate';
FC_MODEL_SIMULATION_SPEC = struct( ...
    'destination', fullfile(pwd, 'new_reproduction_run'), ...
    'confirm_full_run', true, ...
    'workers', 0);
FC_model_main
```

Mode 2 executes 01 -> 02 -> 03 -> 04 -> 05 using the released frozen samples,
original random-stream namespace and paired design. It does not automatically
resample parameters. Without explicit confirmation, it displays a plan only.
A new independent output directory is required; supplied results are protected.
`workers = 0` selects serial execution. Positive values request a local pool;
choose a count appropriate for available CPU and memory.

The complete workflow requires 14,360,000 newly computed trajectories, accounting
for baseline reuse. No verified end-to-end runtime for this assembled workflow
is available, so no runtime estimate is claimed. To resume the same version,
retain the destination and set `resume = true`. Verified committed blocks are
reused; mismatched or uncommitted files are not silently overwritten.

If presentation fails after analysis completes, use Mode 1 with
`FC_MODEL_RESULTS_ROOT` set to the new reproduction project's root directory.
This resumes figure/table generation without restarting simulations or statistics.
Clear stale `FC_MODEL_*` settings before selecting a different workflow.

## Excel workbook: ten sheets in display order

| Sheet | Contents / manuscript use | Previous sheet(s) |
|---|---|---|
| README | Workbook guide, provenance, and sheet mapping | README |
| Table S5 | Capacity-time means and ACS effects, manuscript formatting and full-precision details | Table S5 |
| Table S6 | Cumulative-infection means and ACS effects, manuscript formatting and full-precision details | Table S6 |
| Representative_Outcome_Means | 280 scenarios and three outcomes; filter `acs_ratio = 0` for 20 Fig3A baselines | Fig4_Overload; Fig3A |
| ACS_Intervention_Effects | 260 paired comparisons for overload probability, capacity time, and infections; Fig4/FigS3 | Fig4_Infections |
| Substitution_Sequence | 120 sequential-substitution records; Fig3B | Fig3B |
| Substitution_Contributions | 90 contribution records; FigS2 | Fig3_Contributions |
| Future_Pathogen_Probabilities | 1,000 scenarios; overload/avoidance probabilities and CIs joined by condition ID; FigS4 | Fig5_Probability; FigS4_Probability |
| Future_Pathogen_Effects | 500 saved paired ACS effects and CIs; Fig5 | Fig5_Reduction |
| Sensitivity_Analysis | 60 records with panel, units, reference setting, and task provenance; FigS5 | FigS5A; FigS5B; FigS5C |

The former `Fig4_Infections` sheet included three outcomes, not infections alone.
Paired future-pathogen effects are preserved independently and are not derived
from marginal probability confidence intervals.

## Statistics and reproducibility

Single overload probabilities use Wilson score 95% confidence intervals.
Paired binary probability differences use Newcombe's paired method 10.
Continuous means and intervention effects use 10,000 percentile-bootstrap
resamples, with paired resampling for ACS comparisons. Relative infection
reductions use the ratio of mean outcomes. These are Monte Carlo confidence
intervals, not intervals describing the distribution of individual trajectories.

Transmission draws use Threefry with seed 192 and task/parameter-specific
substreams. Matched ACS comparisons retain parameter IDs and paired streams.
Frozen-input and maintained-code SHA-256 checks remain active. Formatting and
file organization do not change model equations, parameters, or statistical
estimates. Internal work files and historical backups are not release dependencies.

Private machine paths and execution-partition names in provenance metadata are
replaced by neutral aliases. Original artifact digests remain historical records;
current public-file digests are recorded separately in the reproducibility manifest.
All numerical outcomes, parameter samples, identifiers and seeds are unchanged.
