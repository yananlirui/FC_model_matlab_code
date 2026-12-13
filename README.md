# FC_model

Public release prepared on 14 December 2026 from the accepted 12 December results. Main analyses use a 1/4-day time step,
a 100-day observation period and the frozen empirical-Beta bed-occupancy inputs.
Four historical reference pathogens inform parameter construction and model validation;
they are not additional strata of the potential-future-pathogen Fig5 design.

## Directory layout

- `FC_model_main.m`: the sole main entry; running it redraws the saved figures without running simulations.
- `functions/parameter_preparation/`: parameter functions and one reproducibility record.
- `functions/model_execution/`: model, checks, named-task reproduction and statistics.
- `functions/figures_and_tables/`: eight figure entries, table export and its template.
- `output/`: eight PNGs, the final MAT/Excel pair and immutable frozen input MAT files.

The three function directories are flat. The public repository does not contain
an internal `working/` tree. Local scratch files may be created under `working/`
when exporting a workbook or explicitly saving a replay; they are Git-ignored.
Historical archives remain in the research workspace and are not on the MATLAB path.

## Quick start

Open MATLAB in the project root and run:

```matlab
FC_MODEL_MODE = 'plot';   % Default; this line may be omitted in a fresh session.
FC_model_main
```

No scenario settings, task IDs or server credentials are required. The main file
loads the frozen result MAT and redraws the eight figures in `output/`.
The final result workbook is already included; if it is missing, the main file
exports it from the saved statistics using the supplied workbook template.
Existing result MAT and Excel files are preserved. Plotting never draws new
parameters, reruns the transmission model or recomputes confidence intervals.

Recomputing all stochastic trajectories is a separate, explicit operation and can
require substantial computing time. The named-task example below shows how to
replay original simulations using their frozen parameters and random streams.
The scenario table is handled internally; readers do not need to prepare it.

## What can be reproduced

1. **Saved-data reproduction:** regenerate the eight figures and export the 14-sheet
   workbook from `output/FC_model_final_results.mat`. This does not run the model
   or resample confidence intervals.
2. **Model reproduction:** `run_frozen_task` executes a named scenario using the
   original frozen rows and the original Threefry process substreams. It supports
   native reference scenarios, parameter substitutions, future-pathogen scenarios,
   initial-exposure/population sensitivities and all five FigS5C time steps.
3. **Statistical reproduction:** `fc_statistics` implements the saved CI policy.
   The MAT contains individual endpoints, paired IDs, joint binary counts and
   continuous Bootstrap seeds/replicates. Original full trajectories stay on the
   source servers; they are not needed for new simulations from the frozen inputs.

The accepted local tests reproduce selected trajectories, complete Bootstrap
replicates and all 500 Fig5 paired binary CIs. They are not a fresh run of every
production trajectory and do not prove exact results across MATLAB versions.

### FigS5 publication mapping

The current figure and Excel sheets use A = population size, B = initial exposed
proportion, and C = simulation time step. The graph-ready MAT table is
`statistics.sensitivity_display`; `X_unit` specifies persons, percent, or days.
`statistics.sensitivity` retains the original experimental design identifiers
for provenance. `Original_design_panel`, `Original_X_value` and unchanged paired
task IDs link the display table to those source records. Original task names are
not renamed when figure panels are reordered. This mapping changes no outcome,
confidence interval, frozen parameter or random-number stream.
## Software requirements

Use MATLAB R2026b with the matching Statistics and Machine Learning Toolbox.
Parallel Computing Toolbox is needed only when a user explicitly parallelises
production work. The numerical kernel has no network dependency.

The current Excel export implementation requires Windows and the .NET framework.
The model kernel and plotting functions do not use this Excel-specific dependency.
Excel presentation uses the approved Python/openpyxl helper after MATLAB
writes the saved statistics, to preserve the approved S5/S6 styles and exact
numeric XML literals. Set `FC_MODEL_PYTHON` if the Python executable is not on the
normal path (for example, `setenv('FC_MODEL_PYTHON','C:/Python312/python.exe')`
in MATLAB). Install the helper dependency with `python -m pip install openpyxl`.
Microsoft Excel and R are not required. PNG pixel hashes can vary
with fonts, renderer and platform even when all plotted numbers agree.

## Download the complete repository

Repository: https://github.com/yananlirui/FC_model_matlab_code

The final result MAT is stored with Git LFS to preserve its original bytes without
adding a large result blob to normal Git history. Install Git LFS before cloning:

```sh
git lfs install
git clone https://github.com/yananlirui/FC_model_matlab_code.git
cd FC_model_matlab_code
git lfs pull
```

Check that `output/FC_model_final_results.mat` is the downloaded binary, not a
short Git LFS pointer. Its SHA-256 is
`51cfa40de1362404c97e1e6d2166f8b43563fafea07b42e2a0d9e544abedffa1`.
The complete working checkout is approximately 0.8 GB. Full raw trajectories,
server-management tools, credentials, temporary files and historical archives
are not part of this publication package. No SSH or tunnel connection is needed.

## Frozen reproduction inputs

Frozen input MAT files are directly in `output/`:

- `job_inputs.mat`: the authoritative production snapshot used by named-task
  reproduction. It contains the 10,000 frozen parameter rows, occupancy rows,
  corrected scenario mapping and substitution matrices. This file uses Git LFS.
- `frozen_reference_baselines.mat`: exact reference values used for Fig S1.
- `Corrected_Fig5_Run_Inputs.mat`: the accepted corrected-grid parameter mapping
  returned by `prepare_parameters('current_run')`.
- `final_master_inputs.mat` and `corrected_frozen_parameter_samples.mat`:
  unchanged source inputs retained for parameter-preparation provenance. Their
  occupancy-only source mapping predates the severity-grid correction; the
  current-run entry verifies and returns the corrected mapping above.

`functions/parameter_preparation/FC_model_reproducibility.json` consolidates the
scenario registry, original seeds/substream namespace, five-step task settings,
input SHA-256 checksums and maintained-code checksums. These are records for
reproducibility, not server launchers. Reading them never submits a remote job.
The scenario registry preserves the original task IDs and ACS pair IDs.
The approved workbook template is in `functions/figures_and_tables/table_template.xlsx`.
No frozen input is regenerated by plotting or by named-task reproduction.

## Reproduce saved figures and tables

Run from the project root:

```matlab
FC_MODEL_MODE = 'plot';
% Optional: use a NEW folder to protect the publication PNGs.
FC_MODEL_PLOT_DEST = fullfile(pwd,'working','my_figure_replay');
FC_model_main

addpath(fullfile(pwd,'functions','figures_and_tables'));
export_tables(fullfile(pwd,'output','FC_model_final_results.mat'), ...
 fullfile(pwd,'functions','figures_and_tables','table_template.xlsx'), ...
 fullfile(pwd,'working','my_workbook_replay.xlsx'));
```

The export destination must not already exist. Table S5/S6 use saved full-precision
results. The previous accepted Fig3/Fig4 and continuous CI values are unchanged.

## Generate a new complete result dataset

The same main file has two user-facing modes: `plot` and `simulate`.
`plot` reads the supplied results. `simulate` runs the transmission model again
from the immutable frozen parameters and original per-scenario random streams.
It does not use saved outcomes as newly simulated data.

To inspect the complete run plan without starting simulations:

```matlab
FC_MODEL_MODE = 'simulate';
FC_MODEL_SIMULATION_SPEC = struct;  % No full-run confirmation: plan only.
FC_model_main
```

To actually compute a new dataset, choose an independent absolute directory:

```matlab
FC_MODEL_MODE = 'simulate';
FC_MODEL_SIMULATION_SPEC = struct( ...
    'destination','D:/FC_model_independent_run', ...
    'confirm_full_run',true, ...
    'workers',0);  % Serial; set a suitable local worker count if desired.
FC_model_main
```

This is a substantial computation: 14,360,000 new trajectories across the full
figure/table design, including 10,000,000 potential-future-pathogen trajectories.
The five-step analysis is computed first; its matching quarter-day trajectories
supply eight Fig4 scenarios (80,000 trajectories), avoiding duplicate simulation.
Sensitivity reference points reuse Fig4 results. The main step is 1/4 day;
only Fig S5C also uses 1, 1/2, 1/8 and 1/24 day.

The new directory receives its own code/input snapshot, committed result blocks,
SHA-256 records and final `output/FC_model_final_results.mat` and `.xlsx`.
The maintained statistical routines compute Wilson, paired Newcombe and 10,000
percentile-bootstrap intervals from the new outcomes. Run the new directory's
main file in `plot` mode to draw figures from that new dataset.
No SSH connection or original server is required. A positive `workers` count
requires Parallel Computing Toolbox and adequate local resources.
The runner does not resize an existing pool or close a pool it did not create.

For an interrupted run, preserve every block and specify `resume=true` with the
same destination and input/code version. Committed blocks are SHA-256 checked
and skipped. A pending or uncommitted block is preserved and stops the run for
inspection; it is never silently overwritten. Interrupted statistical assembly
may require inspection before restarting that stage. This new full-run entry
has been checked without launching a new production-scale simulation.

## Reproduce a few original model rows

```matlab
addpath(fullfile(pwd,'functions','parameter_preparation'));
addpath(fullfile(pwd,'functions','model_execution'));
spec = struct('task_id','a_0001','parameter_ids',[1;5182;10000]);
replay = run_frozen_task(pwd,spec);
% replay.results contains states, events, capacity checks and metrics.
```

For a five-step validation task use `task_id='FigS5C:9'`, for example.
Its two ACS arms share the same frozen row and process substream. The registry
lists every valid task ID and setting. A default call refuses more than 100 rows.
A full or blockwise production replay requires an explicit
`allow_large_run=true`, a new output destination and independently planned
computing resources. This flag is never enabled by the main script itself.
`retain_trajectories=false` can retain endpoints/IDs while omitting trajectories
in a newly generated replay output. Neither option changes the model transitions.
This documentation does not start any new production work.

The process RNG is Threefry, seed 192, with
`Substream = 51000000000 + pair_id*100000 + Parameter_ID`.
Every row/ACS task creates its own stream. Worker count and evaluation order do
not determine which random stream belongs to a scenario. Original Simulation_IDs
and parameter/stream identifiers are recorded by the reproduction entry.

## Statistics

- Single overload probability: Wilson score CI, no continuity correction.
- Matched overload probability difference: Newcombe paired method 10 with the
  implemented positive-phi correction, based on the paired 2-by-2 joint counts.
- Continuous means and ACS effects: 10,000 percentile Bootstrap replicates;
  intervention columns are resampled jointly by identical row IDs. Relative
  infection reductions are ratios of sample means, not means of individual ratios.
- Outcome-distribution percentiles are not Monte Carlo mean confidence intervals.

`postprocess_results.m` owns result assembly and statistics, not the plotting code.
Its explicit completion action validates accepted compact source exports. If an
intermediate local export has been offloaded, restore it from its archive manifest
before rebuilding that stage; do not silently replace it with historical results.

## Reference points and limitations

FigS5A uses populations 10,000/30,000/100,000/300,000/1,000,000 at a fixed
exposed proportion of 0.02%. FigS5B varies the initial exposed proportion across
0.005%/0.01%/0.02%/0.05%/0.1% in a population of 100,000
(initial exposed counts 5/10/20/50/100).
Their reference points reuse Fig4. FigS5C contains only 1, 1/2, 1/4, 1/8 and
1/24 day; its quarter-day joint counts match the reused Fig4 reference exactly.
This is reuse, not an independent replication or proof of numerical convergence.
The continuous future-pathogen k prior does not preserve exact structural zeros.
Original and rounded SARS-CoV-1 T2 baselines must remain distinguished.

The publication package includes a consolidated checksum record for the maintained
code and frozen inputs, alongside the unchanged final outputs. Historical audits and raw archival/cleanup logs
are retained in the research workspace rather than distributed with the code.
The optional legacy plotting modes and intermediate assembly actions require
historical sources that are not included in this package. Use the saved-result
plotting and named frozen-task examples above for the current release.
No server is contacted by either example. Replaying simulations is separate from
redrawing figures: the plotting action never reruns the model or resamples CIs.
