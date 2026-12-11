# Chapter 4 APIM v2 implementation and acceptance

This reference records the reusable Chapter 4 implementation. It is a
technical skill acceptance record; it does not release dissertation claims or
replace unresolved historical data provenance.

## Reusable workflow

The v2 runner is selected by `schema_version = 2` in `run_apim_workflow()`.
The caller supplies a CSV, a Stata `.dta` file through
[the data adapter](apim-v2-data-adapter.md), or an explicitly hashed archived DAT, row and
cluster identifiers, two ordered member columns, sample filters, complete-case
policy, transformations, equation controls, equality groups, moderator
declarations, probes/contrasts, inference and an isolated output root.

The implementation then performs these stages:

1. **Check and snapshot.** `apim_v2_config.R` validates the complete contract.
   `apim_v2_io.py` rejects overlapping source/run roots, symlinks, junctions and
   hardlinks, then snapshots source bytes and records SHA-256 hashes.
2. **Prepare.** `apim_v2_models.R` reads the snapshot, filters the declared
   sample, converts pair columns in the declared order, writes `data.dat`, and
   saves selected rows, exclusions, variable/product dictionaries, transform
   moments and probe mappings.
3. **Compile.** A six-axis grid is represented by a real MplusAutomation
   `[[init]]` block. `compile_template_bundle.R` uses the installed
   `processInit()`/`createModels()` parser, verifies the complete filename set,
   and preserves complete templates byte-for-byte apart from the relocated
   output directory. Each expanded INP is hash-bound to its preparation.
4. **Estimate.** `mplus_queue.py` and `mplus_queue_worker.R` persist requests in
   SQLite, claim each request with a worker identity, run the explicit Mplus 9
   executable through `MplusAutomation::runModels()`, monitor the owned worker
   and Mplus descendants, and publish one output binding per model. Existing
   completed outputs are imported only when input/output/engine fingerprints
   match; stale or orphan reservations require explicit reconciliation.
5. **Read and map.** `results.R` reads `readModels()` output and RESULTS SAVING
   blocks, maps repeated equality labels to the unique free parameter, and
   maps means/variances and covariance identities by semantic keys. For native
   row BC, requested/completed draws and the printed BC endpoints are retained.
6. **Effects and presentation.** The effect dictionary names direct, indirect,
   total, simple-slope, conditional-a, conditional-indirect, conditional-total and contrast
   expressions. `effects.csv`/RDS is produced before SVG/PNG/PDF conditional
   figures and Word/HTML tables. The display layer never filters effects by
   significance.
7. **Independent checks.** `validate_apim_v2_native.py` recursively expands
   `MODEL CONSTRAINT` expressions and compares them with the saved effects,
   while `validate_benchmark.py` independently reconstructs queue intervals
   and overlap. Both write durable JSON receipts.

## Model and inference scope

The accepted synthetic matrix contains two APIM, two APIMeM, three APIMoM and
three b-path APIMeMoM scenarios for each of two data/member/sample mappings.
The MLR contract is `TYPE = COMPLEX; ESTIMATOR = MLR` with the declared dyad
cluster. The BC contract is `TYPE = GENERAL; ESTIMATOR = ML` with 1,000 native
row bootstrap draws and `CINTERVAL(BCBOOTSTRAP)`. The BC route is a row
bootstrap contract and does not claim cluster-bootstrap inference.

The moderator implementation covers paired continuous W, shared binary W and
shared categorical W with explicit treatment coding and K−1 products. The
native acceptance matrix above covers moderation of the b path in APIMeMoM.

## APIMeMoM moderated paths

An APIMeMoM design may set `moderated_paths` to `"b"` (default), `"a"` or
`"ab"`; any other family that sets the field is rejected at check time.

| Value | Products (equation, path label) | W main effects | Conditional effects |
| --- | --- | --- | --- |
| `b` | m_k × W_h in y_j, `z{j}{k}{h}` | y equations | `simple_slope`; indirect a × b(W) |
| `a` | x_k × W_h in m_v, `u{v}{k}{h}` | m equations | `conditional_a`; indirect a(W) × b |
| `ab` | both sets | y and m equations | both kinds; indirect a(W) × b(W) |

Here a(W) = a{v}{k} + Σh u{v}{k}h·W_h is defined once per X member, M member
and probe (kind `conditional_a`, no Y target), and b(W) = b{j}{v} + Σh
z{j}{v}h·W_h. The conditional indirect effect expands their product, so under
`ab` it is not a single index of moderated mediation. The direct effect c is not
moderated, and the conditional total effect is c plus the conditional indirect
effects. Without b-path products no `simple_slope` is listed. Contrasts are
differences between probe-specific conditional indirect effects. The a-path
products are recorded in `product_dictionary_a.csv`; the default `b` output
files are unchanged.

Acceptance status: the compile-level contract tests pass. With the default `b`,
the INP, `data.dat`, path, product and effect dictionaries of the example
configuration are byte-identical to main 33ab350 (10 models, 46 files, 0
differences).
The `a`/`ab` tests check product placement, W main effects, effect kinds and
the MODEL CONSTRAINT formula identity under assigned path values, and a mutated
formula is caught. Native Windows Mplus synthetic acceptance of `a` and `ab`
(MLR and row BC, n = 400, one model per root, serial) passes; see the native
acceptance record below. The synthetic data place a true 0.25 x-by-W product in
each mediator equation; the `a` MLR fit recovers both product coefficients
within three standard errors.

## Native acceptance record

The isolated acceptance roots contain the full artifacts and hashes:

| Route | Models/calls | Result |
| --- | ---: | --- |
| A mapping, MLR | 10 | native fit, parse/effects/render PASS |
| A mapping, row BC | 10 | native fit, 1,000/1,000 draws, parse/effects/render PASS |
| B renamed/reordered mapping, MLR | 10 | native fit, parse/effects/render PASS |
| B renamed/reordered mapping, row BC | 10 | native fit, 1,000/1,000 draws, parse/effects/render PASS |
| complete supplied `[[init]]` template | 2 | native fit and independent validation PASS |
| one-slot benchmark | 4 | 4/4 native fits; no overlap |
| two-slot benchmark | 4 | 4/4 native fits; two measured overlap pairs |
| APIMeMoM `moderated_paths = "a"`, MLR / row BC | 1 + 1 | native fit (BC 1,000/1,000 draws), parse/effects/independent validation PASS, 72 effects each |
| APIMeMoM `moderated_paths = "ab"`, MLR / row BC | 1 + 1 | native fit (BC 1,000/1,000 draws), parse/effects/independent validation PASS, 84 effects each |

The four 10-model roots each pass independent formula/output-binding validation
for 296 effects. The complete-template root passes 8 effects. The benchmark
roots each pass 16 effects. The two-slot benchmark is an observed local result,
not a general speed guarantee; the queue retains one slot as the default unless
the calibration and current headroom admit two.

The native RStudio jobs used for the final complete-template and benchmark
routes were `0d611db1`, `b99393ee` and `0b22276f`; the A/B MLR and BC matrix
receipts are retained in the local acceptance roots and their guarded evidence
records. Package/runtime versions, engine hash, resource measurements, queue
events and session information are stored beside each root.

### 2026-12-10 rerun on current code

`assets/native_acceptance_20261210.json` records a rerun of
`scripts/accept_apim_v2.R` with the code of main `f166eacc` on Windows (R 4.5.2
through `Rscript`, MplusAutomation 1.2, Mplus 9). The receipt lists the hashes of
all 18 skill files the run used.

| Route | Models | Result |
| --- | ---: | --- |
| A mapping, MLR | 10 | native fit; independent validation PASS, 296 effects |
| A mapping, row BC | 10 | native fit; independent validation PASS, 296 effects |
| B renamed/reordered mapping, MLR | 10 | native fit; independent validation PASS, 296 effects |
| B renamed/reordered mapping, row BC | 10 | native fit; independent validation PASS, 296 effects |
| complete supplied `[[init]]` template | 2 | native fit; independent validation PASS, 8 effects |
| one-slot and two-slot benchmark | 0 | not run |

The benchmark stage stopped before any model was estimated. The calibration
guard in `scripts/apim_v2_runtime.R` requires the calibration peak times 1.25 to
be no larger than `resource.incremental_peak_gib`. The example declares 0.55 GiB.
The largest worker-plus-engine private peak among the 42 models was 0.464 GiB
(times 1.25 is about 0.58). The calibration model (`apim_sample1_x1_y1_m1_w1_step1`
in the A row BC root) was not collected on its own; the refusal only shows that
its peak exceeded 0.44 GiB. The cause of the higher peak was not isolated. The
one-slot benchmark was refused first, so the two-slot benchmark never started.
The one-slot and two-slot results above therefore still come from the earlier
record. PR #133 then derived the benchmark reservation from the calibration
receipt, with the configured value as a floor; the rerun below used that rule.

### 2026-12-11 rerun on main `2d3e1ffd`

`assets/native_acceptance_20261211.json` records a full rerun of
`scripts/accept_apim_v2.R` with the code of main `2d3e1ffd` (after PR #133) on
Windows (R 4.5.2 through `Rscript`, MplusAutomation 1.2, Mplus 9). The receipt lists the hashes of all 18 skill
files the run used.

| Route | Models | Result |
| --- | ---: | --- |
| A mapping, MLR | 10 | native fit; independent validation PASS, 296 effects |
| A mapping, row BC | 10 | native fit; independent validation PASS, 296 effects |
| B renamed/reordered mapping, MLR | 10 | native fit; independent validation PASS, 296 effects |
| B renamed/reordered mapping, row BC | 10 | native fit; independent validation PASS, 296 effects |
| complete supplied `[[init]]` template | 2 | native fit; independent validation PASS, 8 effects |
| one-slot benchmark | 4 | 4/4 calls; benchmark validation PASS; overlap pairs 0; 55 s |
| two-slot benchmark | 4 | 4/4 calls; benchmark validation PASS; overlap pairs 2 (longest 10 s); 59 s |

Both benchmark roots used a reservation of 0.57 GiB per slot: the example
declares 0.55 GiB and the calibration model (`apim_sample1_x1_y1_m1_w1_step1`
in the A row BC root) peaked at about 0.45 GiB private and 0.17 GiB resident,
so the derived value was 0.57 GiB. The largest per-model private peak in the
run, about 0.46 GiB in the two-slot root, stayed below that reservation.
The two-slot run was not faster than the one-slot run here (59 s against
55 s; the two overlap pairs lasted about 4 s and 10 s). Benchmark validation
checks the queue intervals and results, not speed, and the elapsed times are
observed local results, not a speed guarantee. Resource peaks are per model
(worker R plus its Mplus child); in 3 of the 50 measurements the monitor did
not capture the Mplus child, so those values cover the worker only. The
whole-host peak while two slots overlapped was not measured.
R printed a warning summary at the end of the run log; the warnings were not
reviewed one by one.

## Migration and historical boundary

Changing data paths, variable names, member order, sample selection or probes is
supported through the configuration and migration fixture. The original thesis
files and historical 612-model replay remain read-only and are not silently
replaced by synthetic acceptance. A historical DAT is admitted only after its
bytes, declared columns and no-transformation contract are verified; scientific
adoption still requires the separate provenance and manuscript gates.

## Reproduce the acceptance shape

Use the fixture with a new output root and an explicit Mplus executable:

```r
source(file.path(skill, "scripts", "workflow.R"), local = TRUE)
source(file.path(skill, "assets", "example_config_v2.R"), local = TRUE)
cfg <- example_apim_config_v2(data_csv, run_root, mplus9, windows_python,
                              renamed = FALSE,
                              inference = "spouse_cluster_MLR_delta")
run_apim_workflow(cfg)
```

For a complete existing template, add a named `template_bundles` entry with
the source SHA-256 and the full expected filename set. Do not point a template
or source inside its output root. For a changed specification, use a fresh root
instead of mutating a completed one.
