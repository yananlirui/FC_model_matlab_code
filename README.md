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
├── FC_model_main.m    # Parameters, model, analyses, checkpoints and exports
├── README.md
└── Output/            # Saved results, Excel workbook and PNG figures
```

Epidemiological parameter definitions, distributions and literature sources are
embedded in section S1 of `FC_model_main.m`. No patient-level dataset is required.
All 25 calculation, simulation, caching and plotting functions are local functions
inside `FC_model_main.m`. No additional MATLAB code file or host configuration is
required.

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

**The script first looks for complete saved results matching the current inputs.**
Matching results are reused to regenerate the Excel workbook and figures without
rerunning the simulations or rewriting the saved MAT file. If no matching complete
result is found, missing simulation blocks are computed.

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

Saved complete results use the filename:

```text
Output/FC_model_results_seed192_YYYYMMDD.mat
```

The latest complete file matching the process seed, parameter-sampling audit,
input signature, time step, population, capacity grid, occupancy specification and
initialization scenarios is reused. The script also recognizes compatible
`Fig3_Merged_Results.mat` files in existing output subfolders. Floating-point
summaries permit machine-roundoff differences; sampled occupancy vectors and
other settings must match exactly.

This source repository does not include simulation result files. If you have a
compatible saved result from the authors, place it in `Output/` and run the same
main script. The saved-results workflow regenerates tables and figures directly.

Intermediate results are kept under `Output/process/seed192_NS10000/`, with
separate Figure 3 and initialization folders. Each scenario is divided into
blocks of up to 1,000 replications. Blocks are first written to a temporary MAT
file and then renamed; matching blocks are skipped when resuming.

For a graceful stop, create an empty `STOP_AFTER_BLOCK` file inside the relevant
Figure 3 or initialization process folder. The current block is saved before
the script exits. Remove the flag and rerun the main script to continue.
Do not run two processes writing to the same process directory.

Set `FORCE_RERUN = true` in S0 to bypass complete-result reuse and use a fresh
timestamped process directory. Previously saved results are retained. When run
inputs change, incompatible checkpoints are rejected rather than overwritten;
move them elsewhere or request a fresh run.

Progress JSON files are advisory: a transient lock on a progress file does not
invalidate saved results or stop the simulation.

## Outputs

Final outputs are written under `Output/`:

- **MAT:** `FC_model_results_seed192_YYYYMMDD.mat`, containing trajectory-level outcomes,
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
| S2 | Complete-result reuse, simulation blocks and initialization checks |
| S3 | Excel tables, PNG figures and dated result files |
| S4 | Local functions grouped by purpose |

The default revised Figure 3 workflow is fully contained in the main script.
Local functions are grouped by purpose and sorted alphabetically within S4.1
(parameter calculations), S4.2 (result loading and simulations) and S4.3
(summaries and plots).

## Validation

The self-contained script has been checked by regenerating tables and figures
from the complete 10,000-replication, 100-day results without starting simulations.
A separate short smoke check used two replications and a two-day horizon across
all 296 main/occupancy conditions and 32 initialization conditions, followed by
reuse of that saved output. The smoke check validates the execution workflow;
it does not replace the full scientific simulations.
