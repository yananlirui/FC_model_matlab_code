# Alternate care sites and hospital strain model

MATLAB code accompanying *Exploring the impact of alternate care sites on hospital
strain in the early stages of future pandemics: a modeling study*.

## Overview

The model evaluates whether alternate care sites (ACSs) can reduce hospital strain
during the first 100 days of an epidemic. It represents transmission, disease
progression, admission to ACSs or traditional hospitals, transfers between care
settings, and recovery or death using an 11-compartment stochastic model.

Analyses include four representative pathogen profiles—H1N1pdm09, Ebola,
SARS-CoV-2 and SARS-CoV-1—and potential future PHEIC-level pathogen scenarios.
The latter combine 10 levels of transmissibility with 10 levels of disease
severity; the four historical pathogens inform parameter construction rather
than form four additional groups in that scenario grid.

The main analyses use 10,000 simulations per scenario, a population of 100,000,
an initial exposed proportion of 0.02%, and a time step of **1/4 day**.
Traditional hospital capacity is 57, 140, 283, 446 or 736 beds per 100,000
population. Available beds account for background occupancy sampled from
Beta(14.6364, 5.8474); ACS capacity is expressed relative to total traditional
hospital capacity. Parameter definitions and assumptions are described in the
manuscript and Supplementary Appendix.

## Files

```text
FC_model_matlab_code/
├── FC_model_main.m                  # Main entry: plot saved results or simulate
├── README.md
├── functions/
│   ├── parameter_preparation/       # Parameter definitions and frozen-input loading
│   ├── model_execution/             # Simulation, outcome checks and statistics
│   └── figures_and_tables/          # Figures and Excel export
└── output/                          # Saved results, frozen inputs and PNG figures
```

`output/FC_model_final_results.mat` contains individual outcomes and statistical
summaries needed for the supplied figures and tables. The corresponding Excel
workbook presents the figure data and supplementary tables.
`output/job_inputs.mat` contains the frozen production parameters, occupancy
samples and parameter-substitution inputs. The other input MAT files support
parameter preparation and reference values; they are loaded automatically.

Scenario definitions, random-stream settings and checksums are read internally
from `functions/parameter_preparation/FC_model_reproducibility.json`.
Readers do not need to edit this file or configure server tasks.

## Requirements

| Software | Use |
|---|---|
| MATLAB R2026b | Model execution, statistical analysis and plotting |
| Statistics and Machine Learning Toolbox | Random sampling and statistical functions |
| Parallel Computing Toolbox | Optional parallel simulation |
| Python 3 with `openpyxl` | Excel workbook export |

The saved-results workflow has been checked locally on Windows. The current Excel
exporter also uses Windows .NET; Microsoft Excel itself is not required.
Times New Roman should be installed to reproduce the figure fonts.
Neither running mode requires access to the authors' servers.

Install the Python dependency, if needed:

```bash
python -m pip install openpyxl
```

If MATLAB cannot find Python, specify its executable before exporting a workbook:

```matlab
setenv('FC_MODEL_PYTHON','C:/Python312/python.exe'); % Replace with your Python path.
```

## Download the code and saved data

**Install Git LFS before cloning.** The final result MAT (approximately 728 MB)
and production input MAT (approximately 58 MB) are stored using Git LFS.
The complete checkout is approximately 0.8 GB.

```bash
git lfs install
git clone https://github.com/yananlirui/FC_model_matlab_code.git
cd FC_model_matlab_code
git lfs pull
```

Before running MATLAB, check that the two MAT files have been downloaded as
binary data rather than small text files containing Git LFS pointers.

## Running the code

Open MATLAB in the directory containing `FC_model_main.m`. The main file provides
two modes:

| Mode | Action |
|---|---|
| `plot` | Read saved results and regenerate figures; export the workbook if absent |
| `simulate` | Rerun the model from frozen parameters and create a separate result dataset |

### Use the saved results

```matlab
FC_MODEL_MODE = 'plot';
FC_model_main
```

In a fresh MATLAB session, running `FC_model_main` alone also selects `plot`.
This regenerates Figures 3–5 and Supplementary Figures S1–S5 in `output/`.
The supplied MAT and Excel workbook are preserved. If the workbook is missing,
it is exported from the saved statistics using the supplied formatting template.
Figures use stable filenames and are replaced when regenerated.

This mode does not rerun transmission simulations, redraw parameters or
recalculate confidence intervals. To save the regenerated figures elsewhere,
set `FC_MODEL_PLOT_DEST` to a different directory before running the main file.

### Generate new simulation results

Choose a new, absolute destination path and explicitly confirm the full run:

```matlab
FC_MODEL_MODE = 'simulate';
FC_MODEL_SIMULATION_SPEC = struct( ...
    'destination','D:/FC_model_independent_run', ...
    'confirm_full_run',true, ...
    'workers',0);
FC_model_main
```

Replace the example destination with a suitable location. `workers = 0` runs
serially; a positive value requests that number of local parallel workers.
Choose a worker count appropriate for the computer's available CPU and memory.
Without `confirm_full_run = true`, this mode displays the run plan and performs
no simulations.

The complete workflow comprises **14,360,000 new simulation trajectories**:

| Analysis | Newly computed trajectories |
|---|---:|
| Fig S5C: five time steps, four reference profiles, two ACS settings | 400,000 |
| Fig 4, Fig S3 and Tables S5/S6: remaining representative scenarios | 2,720,000 |
| Fig 3B and Fig S2: parameter substitutions | 600,000 |
| Fig 5 and Fig S4: potential future pathogen scenarios | 10,000,000 |
| Fig S5A/B: nonreference population and initial-exposure settings | 640,000 |
| **Total** | **14,360,000** |

Fig 4 contains 280 scenarios in total. Eight matching scenarios (80,000
trajectories) reuse the 1/4-day results from Fig S5C. Fig 3A and the reference
settings in Fig S5A/B are extracted from Fig 4 rather than simulated again.
The Fig 5 design is 10 transmissibility levels × 10 severity levels × five
hospital capacities × two ACS settings × 10,000 simulations.

The new destination receives an independent code/input snapshot, simulation
blocks, and its own `output/FC_model_final_results.mat` and `.xlsx`.
Original results are not overwritten. Run the main file in that new directory
with `FC_MODEL_MODE = 'plot'` to draw its figures.

The runner saves blocks with SHA-256 checksums. To resume, use the same destination
and set `resume = true` in `FC_MODEL_SIMULATION_SPEC`; verified committed blocks
are reused. An incomplete block or interrupted statistical assembly may require
inspection before continuing. Full-run duration depends on hardware and worker
count. This newly assembled full-run entry has passed plan and syntax checks,
but has not been rerun end-to-end at production scale.

## Outputs and statistical methods

- **MAT:** frozen-input identifiers, individual outcome data, paired comparisons,
  statistical summaries and saved bootstrap results for figure/table reproduction.
- **Excel:** 14 worksheets containing figure data, Table S5 (time at hospital
  capacity) and Table S6 (cumulative infections), including full-precision results.
- **PNG:** Figures 3–5 and Supplementary Figures S1–S5. Fig S5A examines population
  size, Fig S5B initial exposed proportion, and Fig S5C simulation time step.

Single hospital-overload probabilities use 95% Wilson score confidence intervals.
Paired absolute probability differences use Newcombe's paired method 10.
Continuous means and ACS effects use 10,000 percentile-bootstrap resamples,
with matched row resampling for intervention comparisons. Relative infection
reductions are calculated from the ratio of mean outcomes.

Transmission simulations use Threefry with seed 192 and scenario/parameter-specific
substreams. Paired ACS scenarios use matching frozen rows and random streams.
Bootstrap seeds and results are retained in the saved MAT. Confidence intervals
describe Monte Carlo estimation precision, not the distribution of individual
simulation outcomes.

The saved-results workflow has reproduced all eight supplied PNGs pixel for pixel
and all 13 data worksheets of the Excel workbook. Exact graphical rendering and
stochastic replication across different MATLAB versions or platforms have not
been established.
