# Alternate care sites and hospital strain model

MATLAB code accompanying *Alternate care sites to reduce hospital strain in the
early stages of future pandemics: a modeling study*.

## Overview

The stochastic compartmental model evaluates whether expanding care capacity
through alternate care sites can reduce pressure on traditional hospitals during
the first 100 days of an epidemic. It considers four reference pathogen profiles
(H1N1pdm09, Ebola, SARS-CoV-2 and SARS-CoV-1), five hospital-capacity levels and
different levels of additional care capacity.

The primary outcome is **hospital overload probability**, operationally defined
as the probability that traditional hospitals reach full capacity within 100 days
of epidemic onset. Additional outputs include the intervention-associated reduction
in this probability, cumulative time at hospital capacity, day-100 capacity status
and cumulative infections. The study evaluates conditional intervention effects;
it is not calibrated to forecast a specific future outbreak.

This repository contains the current revision workflow for Figure 3 and the
associated occupancy and initialization sensitivity analyses. Legacy Figure 4 and
hypothetical-pathogen routines remain in the main script but are outside the
default workflow and have not been rerun under the new occupancy specification.

## Files

```text
FC_model_matlab_code/
├── FC_model_main.m                   # Parameters and main entry point
├── FC_model_fig3_run.m               # Figure 3 simulations and checkpoints
├── FC_model_fig3_export.m            # Figure 3 tables and PNG figures
├── FC_model_initialization_run.m     # Initialization sensitivity simulations
├── FC_model_initialization_export.m  # Initialization tables
├── README.md
└── Output/                          # Generated results, tables and figures
```

Epidemiological parameter definitions, distributions and literature sources are
embedded in section S1 of `FC_model_main.m`. No patient-level dataset is required.
The standalone server-deployment branch of `FC_model_fig3_run.m` accepts a local
`host_config.m`; this file is not needed when running through the main script.

## Requirements

The numerical workflow has been checked with **MATLAB R2026b Update 1
(26.2.0.3433840)** on Windows and Ubuntu, with:

| MATLAB toolbox | Version |
|---|---|
| Statistics and Machine Learning Toolbox | 26.2 |
| Parallel Computing Toolbox | 26.2 |

Both toolboxes must be installed and licensed. No external MATLAB packages are
required. Excel export uses `UseExcel=false` or MATLAB's file-writing functions;
Microsoft Excel is not required. Times New Roman is requested for figures.
Linux servers require a working headless graphics environment.

The workflow uses a local process pool and leaves two detected logical cores
unused where possible. Reduce the worker allocation in S2 when using a shared
machine. No specialized computing hardware is required, but fresh runs on a
small computer can take substantially longer than on a large server.

## Running the script

Open MATLAB in the directory containing the scripts and run:

```matlab
run('FC_model_main.m')
```

From a terminal with MATLAB on the executable path:

```bash
matlab -batch "run('FC_model_main.m')"
```

Use a fresh MATLAB session: the main script clears workspace variables. Paths
are resolved from the script location. Close the output Excel workbook before
regenerating it.

**A fresh run requires many hours.** The workflow contains 280 main Figure 3
conditions, 16 representative occupancy checks and 32 initialization conditions,
with 10,000 replications each: 3.28 million trajectories in total. The duration
depends on the available workers and hardware. For context, a 224-condition
partition took approximately 8 hours 45 minutes with 174 workers; the full
single-machine workflow has not been timed as one uninterrupted run.

## Settings and workflow

Section **S0** defines the random seeds and cache policy. Section **S1** contains
the epidemiological parameters and analysis settings:

- Population: 100,000; reference initial exposed population: 20.
- Time horizon: 100 days; time step: one hour (`1/24` day).
- Traditional hospital capacity: 57, 140, 283, 446 or 736 beds per 100,000 people.
- Alternate care site capacity: 0%-48% in 4-percentage-point increments, plus 50%,
  expressed relative to total traditional hospital beds.
- Main occupancy assumption: a bounded Beta distribution on 40%-95%, with
  mean 71.4% and concentration 6. The scaled Beta shape parameters are approximately
  3.42545 and 2.57455.

The occupancy distribution is an explicit uncertainty assumption, **not a fitted
global distribution**. Occupancy is drawn once per parameter row and held constant
over the trajectory. Baseline and intervention use the same sampled input row,
including occupancy, with independent reproducible trajectory random streams.
Available hospital capacity is `total beds * (1 - occupancy)`; alternate care
site capacity is calculated from total beds and does not change with occupancy.

Representative occupancy checks compare the main distribution with fixed 71.4%
occupancy and a broader bounded Beta distribution with the same bounds and mean
(concentration 3). They use baseline and 50% additional capacity for four
pathogen/capacity combinations: H1N1pdm09/57 beds, Ebola/57 beds,
SARS-CoV-2/736 beds and SARS-CoV-1/140 beds per 100,000 people.

Initialization checks use these same representative combinations at fixed 71.4%
occupancy, to isolate initialization effects. They consider 5 or 40 exposed people
in a population of 100,000, and populations of 50,000 or 200,000 while preserving
an initial exposed proportion of 0.02% and the same beds per 100,000 people.
The reference population of 100,000 with 20 exposed people is taken from the
fixed-occupancy Figure 3 checks.

## Saved results and resuming

Each scenario is divided into blocks of 1,000 replications. Blocks are first
written to a temporary MAT file and then renamed. Matching saved blocks are reused
when the same workflow is run again. A complete matching partition is reused
without repeating its simulations.

For a graceful stop, create an empty file named `STOP_AFTER_BLOCK` in the relevant
simulation output directory. The current block finishes and saves before exit.
Remove the flag and rerun the same workflow to resume. Initialization uses its
own output directory and stop flag. Do not start two simultaneous processes that
write to the same output directory.

Changing run inputs requires a new output directory or moving existing
checkpoints elsewhere; mismatching cached configurations are rejected. Preserve
existing results before requesting a fresh simulation. Progress JSON files are
advisory: a transient lock on a progress file does not invalidate saved results
or stop the simulation.

## Outputs

Final outputs are written under `Output/Fig3_Sampled_Occupancy/`:

- **MAT:** `Fig3_Merged_Results.mat`, containing trajectory-level outcomes,
  configuration, parameter-sampling audit, Figure 3 summaries and initialization
  summaries after the initialization export has completed.
- **Excel:** `Fig3_Tables.xlsx`, with separate sheets for `Table2`,
  `Fig3_AllRatios`, `Occupancy_Assumptions`, `Capacity_Duration`, `Notes` and
  `Initialization`.
- **Figures:** `Fig3_Avoiding_Overload.png` and `Fig3_Reduction.png`, using the
  original Figure 3 color scheme and four-panel layout. No duplicate PDFs are
  generated.

Cumulative time at capacity counts left-endpoint intervals on `[0, 100)`;
the day-100 state is reported separately. Duration means include simulations
with zero time at capacity. Intervals for probabilities and mean intervention
effects describe Monte Carlo precision; infection-count percentile ranges
describe variation across simulations. These are not guarantees of predictive
accuracy for a future epidemic.

Intermediate blocks and local process-pool files are generated during execution
and are not included in the source repository.

## Code organization

| Main-script section | Contents |
|---|---|
| S0 | Environment, dependencies, random seeds and output location |
| S1 | Parameter definitions, scenarios and valid parameter sampling |
| S2 | Simulation execution and reuse of matching saved results |
| S3 | Tables and figures for the legacy analysis branch |
| S4 | Local functions grouped by purpose |

The default revised Figure 3 workflow is called from the main script and uses the
dedicated simulation and export files listed above.
