# FC_model: alternate care sites and hospital strain

MATLAB code and saved results accompanying *Exploring the impact of alternate
care sites on hospital strain in the early stages of future pandemics:
a modeling study*.

## Research purpose and significance

During the early stages of an epidemic, demand for hospital care can exceed
available capacity. Alternate care sites (ACSs) provide additional care capacity,
but their benefits depend on disease characteristics, hospital resources, and
the scale of the emerging outbreak. Understanding these interactions can help
inform preparedness planning and decisions about ACS deployment.

This study uses an 11-compartment stochastic transmission model to investigate
how ACSs affect hospital overload, the cumulative time at hospital capacity,
and cumulative infections during the first 100 days of an epidemic. It examines
representative pathogen profiles, variation in healthcare capacity, potential
future PHEIC-level pathogen scenarios, and sensitivity to key model settings.
The purpose is to identify the conditions under which ACSs can provide benefit
and to quantify the associated uncertainty.

H1N1pdm09, Ebola, SARS-CoV-2, and SARS-CoV-1 inform the representative analyses
and parameter construction. Potential future PHEIC-level pathogens are
hypothetical unknown pathogens whose transmissibility and severity vary across
a scenario grid; they are not four additional historical-pathogen strata.

The main analyses use a **1/4-day** time step, 10,000 simulations per scenario,
a population of 100,000, and 20 initially exposed individuals. Parameter
definitions and model assumptions are described in the manuscript and
Supplementary Appendix.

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

## Code organization and relationships

`FC_model_main.m` is the entry point. It selects the running mode, checks the
required settings, and coordinates the modules below. Readers normally run
the main script rather than call individual modules.

| File | Main responsibility | Inputs and outputs |
|---|---|---|
| `FC_model_main.m` | Select the workflow and coordinate its stages; protect supplied results | User-selected mode and settings -> presentation outputs or a new reproduction project |
| `fc01_prepare_parameters.m` | Define parameter distributions and derived relationships; load and validate released frozen inputs | Frozen-input MAT and reproducibility metadata -> parameter samples, reference profiles, and scenario inputs |
| `fc02_run_epidemic_simulations.m` | Execute the core transmission model, stochastic transitions, admissions, transfers, capacity constraints, and simulation scheduling | Frozen parameters, scenarios, and random streams -> individual outcomes and checked result blocks |
| `fc03_analyze_simulation_results.m` | Read and validate outcomes; calculate intervention effects and statistical intervals; assemble final results | Completed simulation outcomes -> statistical summaries, paired comparisons, and the final result MAT |
| `fc04_generate_figures.m` | Generate the eight supplied manuscript and supplementary figures | Saved results and frozen reference inputs -> PNG figures |
| `fc05_generate_tables.m` | Generate the results workbook, including the supplementary results tables, using MATLAB only | Saved statistics and frozen-input metadata -> formatted workbook |
| `fc_project_files.m` | Provide shared path handling and SHA-256 utilities | File paths and files -> resolved paths and integrity checks |

`FC_model_reproducibility.json` records the task definitions, random-stream
settings, and file checksums used by the reproduction workflow.

The diagram shows the workflow and data flow. The main script coordinates the
stages; the two presentation modules independently read saved results.

```mermaid
flowchart TD
    Main[FC_model_main.m] --> Mode{Run mode}
    Mode -->|Mode 1: default| Saved[Provided saved MAT files]
    Saved --> Figures[04: generate figures]
    Saved --> Tables[05: generate tables]
    Mode -->|Mode 2: explicit confirmation| Parameters[01: frozen parameter inputs]
    Parameters --> Simulations[02: epidemic simulations]
    Simulations --> Analysis[03: result analysis]
    Analysis --> NewResults[New saved results]
    NewResults --> Figures
    NewResults --> Tables
```

In Mode 1, modules 01-03 are not executed: existing statistical results are
presented directly. In Mode 2, the main script coordinates 01 -> 02 -> 03 and
then calls 04 and 05 using the newly generated results. Module 02 also calls
module 03's outcome-reading and statistical helpers when assembling completed
blocks. Modules 02 and 03 obtain frozen definitions through module 01; shared
file utilities support input validation, execution, analysis, and presentation
records. Neither presentation module starts simulations or recomputes CIs.

The frozen-input MAT contains parameter samples and IDs, the corrected production
severity grid, occupancy samples, reference baselines, task definitions, random
streams, and pairing metadata. The results MAT contains individual saved outcomes,
paired comparisons, statistical summaries, confidence intervals, and Bootstrap
audit data. Repeated scenario inputs are stored once and can be restored without
loss through the result reader. 

## Download the complete data

**Install Git LFS before cloning.** Both MAT files are stored with Git LFS.
The result MAT is approximately 359 MiB and the frozen-input MAT approximately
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
results workbook if it does not already exist. An existing workbook is preserved.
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
