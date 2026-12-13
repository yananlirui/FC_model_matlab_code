# FC_model

Public release prepared on 14 December 2026 from the accepted 12 December results. Main analyses use a 1/4-day time step,
a 100-day observation period and the frozen empirical-Beta bed-occupancy inputs.
Four historical reference pathogens inform parameter construction and model validation;
they are not additional strata of the potential-future-pathogen Fig5 design.

## Directory layout

- `FC_model_main.m`: the sole main entry, with explicit actions and no default run.
- `functions/parameter_preparation/`: frozen inputs and parameter definitions.
- `functions/model_execution/`: current model, checks, reproduction and statistics.
- `functions/figures_and_tables/`: eight figure entries, table export and support.
- `output/`: eight current PNGs and the final MAT/Excel pair, without subfolders.
- `working/`: required frozen inputs, reproducibility evidence and historical archive.

The three function directories are flat. Historical execution/sampling helpers
and the old long main script are preserved under
`working/archive/retired_legacy_execution_20261212/`; they are not part of the
active current-release path. No `genpath` over the archive is needed or supported.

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
normal path (for example, `setenv('FC_MODEL_PYTHON','C:\\Python312\\python.exe')`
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

`working/reproducibility_release_20261212/` contains:

- `job_inputs.mat`: the byte-identical actual production input snapshot, including
  all 10,000 frozen parameter rows, occupancy rows and substitution matrices.
- `all_tasks.json`: the production scenario registry; server routing is provenance,
  not a scientific scenario dimension.
- `run_config.json`: the original seed and substream namespace.
- `FigS5C_tasks.json` and `FigS5C_config.json`: the 20 two-arm time-step tasks.
- `frozen_reference_baselines.mat`: exact historical reference values used by FigS1,
  extracted without new sampling. It replaces a dependency on a large history MAT.
- `input_manifest.json` and `current_core_manifest.json`: source paths and SHA-256.
- `table_template.xlsx`: the approved presentation template, not new scientific data.

Required parameter preparation files under `working/data/reproducibility/parameters/` and
the approved corrected-grid mapping under `working/data/rerun_quarter_day_20261210/`
remain preserved. Never redraw parameters to reproduce the current release.

## Reproduce saved figures and tables

Run from the project root:

```matlab
FC_MODEL_ACTION = 'plot_completed_results';
% Optional: use a NEW folder to protect the publication PNGs.
FC_MODEL_PLOT_DEST = fullfile(pwd,'working','my_figure_replay');
FC_model_main

addpath(fullfile(pwd,'functions','figures_and_tables'));
export_tables(fullfile(pwd,'output','FC_model_final_results.mat'), ...
 fullfile(pwd,'working','reproducibility_release_20261212','table_template.xlsx'), ...
 fullfile(pwd,'working','my_workbook_replay.xlsx'));
```

The export destination must not already exist. Table S5/S6 use saved full-precision
results. The previous accepted Fig3/Fig4 and continuous CI values are unchanged.

## Reproduce a few original model rows

```matlab
FC_MODEL_ACTION = 'reproduce_frozen_task';
FC_MODEL_REPRODUCE_SPEC = struct('task_id','a_0001', ...
 'parameter_ids',[1;5182;10000], ...
 'output_file',fullfile(pwd,'working','my_task_replay.mat'));
FC_model_main
% FC_MODEL_REPRODUCED.results contains states, events, capacity checks and metrics.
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

The publication package includes checksum manifests for the maintained code,
frozen inputs and final outputs. Historical audits and raw archival/cleanup logs
are retained in the research workspace rather than distributed with the code.
The optional legacy plotting modes and intermediate assembly actions require
historical sources that are not included in this package. Use the saved-result
plotting and named frozen-task examples above for the current release.
No server is contacted by either example. Replaying simulations is separate from
redrawing figures: the plotting action never reruns the model or resamples CIs.
