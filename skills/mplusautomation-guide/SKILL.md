---
name: mplusautomation-guide
description: Use when running, reproducing or porting Mplus models from R with MplusAutomation, including APIM, mediation, moderation, conditional mediation, LPA/LCA, LTA and mover-stayer LTA, parallel-process growth models, swapping CFPS/CHARLS or other Stata/CSV sources and variables, [[init]] templates, Mac-to-Windows xdev execution, ClaudeR/RStudio execution, multiple imputation, batch recovery, diagnostics, and manuscript tables.
---

# MplusAutomation Guide

## Workbench 0.7.0 runtime compatibility

This collection contains four skills. Its candidate runtime pair is ClaudeR R
`0.16.6.9001` / bridge `0.16.6.post1`, pinned by the collection's
`runtime-compatibility.json` at ClaudeR commit
`270efe5f600ce2b8366f22dc18a834bb2ab888b7`; complete macOS/Windows qualification
is **PENDING**.
Earlier candidate installation receipts on macOS and Windows verified both launchers and listed 42 MCP tools, including `wake_on_message` and `get_async_result(wait_s=0)`. Those receipts retain their recorded source identities; they do not qualify this merged candidate or prove that existing clients loaded it. Scientific qualification uses the version recorded with each run.

See the [English upgrade guide](../../docs/UPGRADE_0.7.0.md) or
[繁體中文升級指南](../../docs/UPGRADE_0.7.0.zh-TW.md) in the complete source checkout.
If only this skill directory was installed, consult the same guide in its
matching versioned source; do not assume a copied skill includes repository docs.

`paired_release stage` installs an isolated candidate; `verify` probes new
processes; `activate` only selects the pair record. Explicit client configuration
and current native-call verification are separate. Keep the task's existing
RStudio session, job IDs and scientific contract. For nonblocking polling of
this bridge, use `get_async_result` with the original `job_id` and `wait_s=0`.
Runtime upgrades do not rerun or revalidate domain models automatically.


Status: v1-compatible guide with a Chapter 4 APIM v2 route. Windows execution,
recovery, resource admission and manuscript reconciliation remain documented
from the PP-LGCM workflow; the v2 route is independently accepted on native
Windows RStudio/Mplus fixtures.
Project acceptance still requires explicit dispositions for every requested
model family and manuscript cell. A guide release does not establish that all
original hypotheses were tested or that licensed macOS Mplus was validated.

Use MplusAutomation as the R interface and licensed Mplus as the estimation
engine. For a requested ClaudeR workflow, first use the sibling
`clauder-rstudio-workbench` skill to bind RStudio and prove the actual agent
tools. An offline Rscript run does not establish that chain.

Maintain one Windows RStudio scientific workflow with two agent entry points:
an agent running on Windows, or a Mac agent controlling the same Windows
RStudio through `cross-device-remote`. Both use the same R drivers,
MplusAutomation calls, model specifications, budgets and output acceptance.
Put cross-machine transport in `cross-device-remote`, and ClaudeR session and
async behavior in `clauder-rstudio-workbench`; do not duplicate those layers
inside the statistical driver. See [the shared execution contract](references/rstudio-two-entry-workflow.md).

Use [one family queue and bounded observation](references/queue-efficiency.md)
to reuse existing drivers, carry closed costs forward, and keep current
handoffs short. Engineering artifacts and test counts are not research progress.

## Model families and data sources

Start from [the family registry](references/family-registry.md), generated from
`families.json`. It records each family's executable route, code status and
evidence layer separately; a `doc_only` family has guidance but no executable
entry in this skill. To change data sources or variables, follow
[the source and variable swap contract](references/family-source-swap-contract.md):
declare members, waves, member orientation, per-column missing codes, the
standardization sample and the subsetting mechanism explicitly, and commit only
whitelisted real-data receipts. After editing `families.json`, run
`python scripts/family_registry.py check` and then
`python scripts/family_registry.py render`.

For CSV or Stata `.dta` sources, `prepare_mplus_source(spec, output_dir)` in
`scripts/source_spec.R` is the common `source_spec` entry: it writes an ordered
DAT, `NAMES` and `DATA` fragment from explicit column mappings and per-column
missing codes, and records source, code and output hashes. See
[source_spec](references/source-spec.md). It does not read archived DAT or
compile models, and its preparation receipt is not a real-data swap receipt.

<!-- family-registry:start -->
| Family | Code | Synthetic | Native | Real-data swap | Historical | Start here |
|---|---|---|---|---|---|---|
| APIM | configurable | pass | pass* | pass* | pass* | [APIM.md](APIM.md) |
| APIMeM | configurable | pass | pass* | pass* | pass* | [APIM.md](APIM.md) |
| APIMoM | configurable | pass | pass* | pass* | pass* | [APIM.md](APIM.md) |
| APIMeMoM | configurable | pass | pass* | pass* | pass* | [APIM.md](APIM.md) |
| MED | template | pass* | pass* | pass* | readback* | [mediation-moderation-workflow.md](references/mediation-moderation-workflow.md) |
| MOD | configurable | pass* | n/a* | pass* | pass* | [mediation-moderation-workflow.md](references/mediation-moderation-workflow.md) |
| MODMED | template | pass* | pass* | pass* | readback* | [mediation-moderation-workflow.md](references/mediation-moderation-workflow.md) |
| LPA_LCA | configurable | pass* | pass* | pass* | pass* | [lpa-lca-workflow.md](references/lpa-lca-workflow.md) |
| LTA | configurable | pass* | pass* | pass* | pending* | [lta-workflow.md](references/lta-workflow.md) |
| MS_LTA | configurable | pass* | pass* | pass* | pass* | [ms-lta-workflow.md](references/ms-lta-workflow.md) |
| PP_LGCM | template | pass* | pass* | pass* | pending | [pp-lgcm-worked-example.md](references/pp-lgcm-worked-example.md) |
| OTHER_GROWTH | template | pass | pass* | pass* | n/a | [reusable-models.md](references/reusable-models.md) |

`*`: the evidence has a stated limit; see [family-registry.md](references/family-registry.md).
<!-- family-registry:end -->

## APIM, mediation and moderation

For distinguishable-dyad APIM, APIMeM, APIMoM and conditional mediation (b, a or a+b path),
start with [the APIM operating guide](APIM.md). It routes new data through
`workflow.R` and complete existing `[[init]]` templates through the template
preserving compiler. Keep each route's inference and supported-scope contract.

The [native synthetic acceptance](references/synthetic-acceptance.md) covers
18 functional Mplus fits and four scheduling comparisons, with independent
effect, plot-data, Word-table, migration and recovery checks. A missing
historical thesis source does not block these independent skill operations;
manuscript adoption and historical reproduction retain their own requirements.
The [APIM reference map](references/reference-map.md) indexes Chapter 4 lessons.
Use the general workflows below for the other supported model families.

For the reusable Chapter 4 contract, read
[APIM v2 implementation and acceptance](references/apim-v2-implementation-acceptance.md).
Set `schema_version = 2` and use `assets/example_config_v2.R`; changing the
data path, member order, source names, samples, controls, probes or inference
does not require editing the model compiler. The route explicitly covers
APIM, APIMeM, APIMoM and APIMeMoM (`moderated_paths` b by default, or a/ab,
with native synthetic acceptance), true multidimensional
`[[init]]` expansion, equality labels, paired/shared continuous or categorical W,
Mplus-native row BC intervals, staged cache/resume, and R-side effect/table/
figure generation. A complete existing template is passed through the
template-preserving compiler with a declared hash and complete expected-file
set.

For prepared couple-wave CSV or Stata inputs, use the
[APIM v2 data adapter](references/apim-v2-data-adapter.md),
`scripts/apim_v2_data_adapter.R`, and the
[CFPS](assets/cfps_variable_map_v2.csv)/[CHARLS](assets/charls_variable_map_v2.csv)
mapping templates. Declare source names, member order and per-column missing
codes explicitly. The adapter preserves source snapshots and records aggregate
conversion counts; it does not infer spouse links, measurement equivalence,
historical sample identity, or scientific acceptance from successful I/O.
The [CHARLS baseline dyad swap](references/charls-apim-swap-v2.md) (APIM,
APIMeM) and its [moderated extension](references/charls-apim-moderated-swap-v1.md)
(APIMoM, APIMeMoM) are documented source swaps; both stay blocked until spouse
links and missing codes are verified against real documentation. The baseline
swap's official `ID_w1 → ID` crosswalk and whole-pair exclusion
(`pair_eligibility = "exclude_ineligible_pairs"`) apply only when set explicitly
in the contract; the preparation receipt records per-reason exclusion counts.

For Stata raw DTA-to-CSV/DAT chains, read
[Stata raw-chain reproducibility](references/stata-raw-chain-reproducibility.md)
before replaying or diagnosing differences in actor selection, complete-case
membership, or archive values.

The v2 source boundary is strict: original sources remain read-only, every run
uses a disjoint root and byte-hashed snapshot, and aliases/hardlinks are
rejected. `scripts/apim_v2_io.py`, `mplus_queue.py` and
`apim_resource_monitor.py` coordinate measured Windows available RAM, commit,
disk, CPU and owned Mplus descendants. A second slot is enabled only after a
native calibration receipt; high memory percentage alone does not create an
indefinite wait when measured headroom satisfies the contract.

Chapter 5 single-level mediation and moderation (MED, MOD, MODMED) follow the
[mediation and moderation workflow](references/mediation-moderation-workflow.md).
After changing template variables, run `ch5_check_template_lists()` on the
filled template and `ch5_check_inp_columns()` on each generated `.inp` (see
mediation-moderation-workflow.md §3). For the R static moderation route (`MOD`,
`scripts/ch5_moderation_route.R`): `focal` accepts one or more unique column
names and builds the full `focal × moderator` cross in the formula without
pre-multiplied `px.*` columns; `ch5_simple_slopes(m, level, covariance = ...)`
computes per-focal simple slopes with `"cluster_HC0"` by default, `"model"` for
the full ordinary covariance matrix, and `"historical_ch5"` strictly for
historical Chapter 5 reproduction (ordinary full covariance for categorical
moderators, clustered diagonal paired with ordinary cross terms for continuous
moderators — never use for new robust inference, never alter defaults or normal
quantiles, and never fall back silently); `moderator_labels` requires a complete
explicit caller mapping (`moderator_level` is omitted when unset), categorical
`moderator_code` stores the full vector in effect-coding column order (keep
display labels separate from mathematical coding), and extended non-ASCII PDF
plots use Cairo.

## LPA/LCA, LTA and MS-LTA

跨调查复现时，先按[换源契约](references/family-source-swap-contract.md)声明数据和模型设定，再读[跨调查诊断指南](references/cross-survey-mslta-guardrails-20261217.md)。从技能根目录运行 `source("scripts/ch7_cross_survey_guardrails_20261217.R")`，按需核对两波模型识别、类别置换、SAVEDATA 列绑定和分波边际。这些函数需显式调用，合成测试通过不能代替受控估计与原生换源回执。

第七章 LPA/LTA/MS-LTA 复现先读 [chapter7-replay-map.md](references/chapter7-replay-map.md)，按实际 INP 审计混合指标、生成入口、波次数和 Step-3 血缘。换数据源或变量时依照 [chapter7-source-variable-contract-20261104.md](references/chapter7-source-variable-contract-20261104.md)，再用 [统一配置入口](references/chapter7-source-entry-20261111.md) 显式编译 CSV/DTA 新源、变量映射、波次、K 和组合，或保持式回放归档输入。当前新源支持连续量与0/1二分类、各波同K；不自动选择类别、不推断标准化或阈值。归档重绘、新鲜估计、完整生产链和论文采纳分别标状态。
`scripts/test_ch7_mixture_family_20261105.R` 用合成数据生成并核验 LPA/LCA、四波 LTA、MS-LTA 与 Step-3 的输入，只调用 `mplusObject()`/`mplusModeler(run=0)`，不启动 Mplus；它不说明引擎接受语法或模型收敛。

For existing transition estimates, use the [explicit transition-flow contract](references/chapter7-transition-flow.md) and `scripts/ch7_transition_flow.R` to prepare nodes/links and a Sankey widget. Overall posterior-weighted flows and scaled mover-conditional flows are separate modes. This synthetic-tested interface does not close historical F30/F31 or real-data source swaps.

For quadratic covariate contrasts, use the [explicit log-scale curve contract](references/chapter7-quadratic-curves.md) and `scripts/ch7_quadratic_curves.R`. The interface retains named coefficients, full cross covariance, the outcome/reference contrast and the declared interval rule; it does not reinterpret a log-ratio derivative as a probability effect or certify a source/model from numeric inputs.

Use the [automatic Step-1→Step-3 chain](references/chapter7-step-chain-20261111.md)
to extract printed classification logits and bind savedata by ID. The
[model-object figure adapters](references/chapter7-model-figures-20261111.md)
cover profiles, proportions, conditional matrices and LL/BIC enumeration while
delegating flows and curves to the existing functions above. These offline
contracts and [native acceptance](references/chapter7-native-acceptance-20261111.md)
have separate states; a compiled input is not a successful Mplus estimate.

## Parallel-process growth (PP-LGCM)

For a two-process covariance LGCM with fixed time scores, use
`parallel_growth_model_syntax()` in `scripts/growth_time_basis.R`, then pass its
`variables` and `model` to `mplus_from_mapping()`. See
[PP-LGCM source and variable mapping](references/pp-lgcm-source-variable-mapping.md)
for process roles, time coding and covariate subsets. The synthetic fixture
proves column rename/reorder compilation only. Native execution is recorded
separately: the `pp_lgcm` suite in `assets/native_acceptance_20261115.json` and
the real-data receipt listed in the PP_LGCM section of
[family-registry.md](references/family-registry.md). That native suite covers
fixed-time parallel covariance growth via `parallel_growth_model_syntax()`, not
full MI latent-product dissertation models; advanced production PP-LGCM
specifications still require separate evidence.

## Mac 控制 Windows

当 Mplus 仅安装在 Windows 时，Mac 负责代码、审阅与结果核验，通过
`cross-device-remote` 的唯一入口 `xdev` 在 Windows 运行引擎。
先读 [跨机接续与实测效率](references/mac-windows-remote.md)：它说明单次提交、
原任务恢复、两端耗时、技能版本合并和 PP-LGCM 的当前科学边界。
显式设置 `MPLUS_COMMAND`；`run_mplus_model()` 默认读取该值，显式 `command=` 优先。
批处理通过不代表 RStudio/ClaudeR 界面链通过，也不自动恢复已延期的研究家族。
需要在 Mac 退出后接续批次时，用 [可接续客户端](references/durable-remote-client.md)
的 submit / reconcile / wait / collect 入口；同一状态目录只提交一次，并保留实际分阶段计时。
已有基准输出的复现批次可用 [Windows 批次执行器](references/durable-windows-worker.md)：
独立监督进程延续原 cap，永久调用记录防止重复启动；中断后先核原进程、输出与累计预算。
取回前在 Windows 用该执行器的 `export` 生成仅含声明输出与日志的新目录，外层
`return_dir` 指向此目录，个体输入副本留在 Windows；`collect` 本身不会过滤数据。

## Windows Mplus优先资源执行

启动模型或处理内存/速度问题时，先读 [Mplus优先资源流程](references/mplus-priority-resource-workflow.md)。使用轻量监控、已授权回收、按进程限制诊断BLAS线程和证据约束的并发调度；区分启动阻塞、CPU瓶颈与换页，保留模型规格和原有准入合同。Windows paging 计数只作诊断，不能用单项计数新增任意硬门槛；用实测增量、commit 和 Windows 可用内存决定并发。

## Workflow

When the author has chosen to stop estimation and narrow the manuscript, use
[scoped-manuscript-closeout.md](references/scoped-manuscript-closeout.md).
Resume existing candidate artifacts at the first missing acceptance gate;
do not execute the estimation steps below merely to close an editorial issue.

1. Inventory scripts, data, generated inputs, output readers and manuscript
   tables. Hash the originals. Distinguish current R specifications from
   historical `.inp` specifications before calling either a replication.
2. Keep one stable family root outside cloud synchronization, with distinct
   model/attempt state inside it and code versioned in one repository. Do not
   copy all scripts into a new directory for every continuation. Repoint copies of
   hard-coded paths and `here()` roots explicitly; changing `getwd()` alone
   does not isolate an old analysis script.
3. In the target R session, record `R.home()`, `.libPaths()`, package versions,
   the resolved Mplus executable and the actual output version. Consult
   [platforms.md](references/platforms.md) for Windows, macOS and WSL details.
4. Run a synthetic model through the requested execution chain. Submit the
   reviewed worker once and poll its original job ID. When sourcing inside
   ClaudeR's async environment, use `local=TRUE` to retain its progress function.
5. Plan the model graph before executing a long script. Treat table rows,
   measurement scales and trajectory shapes as separate estimates when their
   actual inputs are independent. Use [parallel-models.md](references/parallel-models.md)
   for durable queue workers, resource admission, and manuscript merge gates.
   Queue expansion uses `resource_policy.autoscale_mode`, which defaults to
   `candidate_measured`. `legacy_compatible` applies only when configured
   explicitly; its memory-percentage shortcut does not satisfy the measured
   byte-headroom expansion contract. The mode selects an expansion rule only:
   ordinary `Queue.claim` still applies its byte-budget checks and, with a
   shared `host_reservation_path`, calls the legacy `HostReservations.acquire()`,
   not `acquire_measured()`. The measured API is not connected to the
   PowerShell worker pools. Installing updated files does not change a running
   queue's configuration or reload code its owner has already loaded. None of
   this enables strict host admission or establishes native Windows acceptance;
   see "Explicit autoscale modes" and "Separate measured host API" in
   [parallel-models.md](references/parallel-models.md).
   When a run takes unexpectedly long, use
   [performance-diagnosis.md](references/performance-diagnosis.md) and the
   read-only [queue_diagnostics.py](scripts/queue_diagnostics.py) before raising
   concurrency or restarting estimates.
   When resource pressure holds work, follow
   [resource-reclamation.md](references/resource-reclamation.md) to reclaim
   authorized idle infrastructure, measure the effect, and resume ready models
   while continuing lightweight work. A resource check is not a stopping point.
   For historical reconstruction, before admitting an expensive branch, match its input fingerprint against
   the historical `.out` inventory. Reuse or import successful estimates first;
   place no-history Bayes/LMS or overlong attempts in the explicit deferred
   lane after archiving and identity-verified stopping when that matches the
   agreed replication scope. Authorized new-study models are not deferred merely
   because they have no historical output.
6. Execute dependencies before consumers. Keep `.out` with the exact saved
   imputations and factor scores it describes. Resolve readers to that model
   directory; a shared basename is not a sufficient identity.
7. Validate each requested model and imputation. Record estimation errors,
   failed dependencies and exclusions separately. A completed attempt and a
   valid estimate are different states.
8. Reconcile raw estimates, standard errors, sample scopes and fit statistics
   before reviewing rounding or Word formatting. Trace displayed path labels
   to actual `ON`, `WITH` or `XWITH` syntax. When a historical table differs,
   use [data-and-table-reconciliation.md](references/data-and-table-reconciliation.md)
   to separate changed source data from estimation and presentation differences.
   After a reboot, disk-full event or stale worker registration, follow
   [recovery-runbook.md](references/recovery-runbook.md) before restarting any
   coordinator or estimator.
9. Route adjacent work through the appropriate verified skill and retain its
   evidence in the same run manifest. Use [cross-tool-handoff.md](references/cross-tool-handoff.md)
   for compareGroups, Stata, Word, Zotero, PDF and NLM boundaries; do not
   replace a model or table audit with a generic document review.
10. Before a manuscript deliverable is released, apply the three-pass NLM
    gate in [nlm-three-pass.md](references/nlm-three-pass.md). NLM feedback is
    advisory until every claim is linked to a source result or a documented
    editorial decision.

## Resources

- [windows-progress-json-recovery.md](references/windows-progress-json-recovery.md):
  Windows sharing-conflict retries, verified MI prefix reuse with original R
  producers, retained budgets/deadlines, and compact PowerShell status replies.

- [engine-cost-accounting.md](references/engine-cost-accounting.md): count
  starts without exports, keep unknown exit costs open, reserve both GH stages,
  and retain runtime gates under optimized Python in either agent entry point.

- [latent-product-full-mi.md](references/latent-product-full-mi.md): correlated
  latent-product propagation, semantic full-covariance calibration, complete-MI
  Rubin/D1 inference, verified full-MI M1/M2 results and the unfinished-family boundary.

- [durable-windows-worker.md](references/durable-windows-worker.md)：
  Windows 原目录恢复、独立引擎监督、永久预算和实际进程退出判断；
  与 Mac 客户端分工，原始保存输出复现与新增科研模型保持各自范围。
- [remote-longtask-evidence.md](references/remote-longtask-evidence.md):
  a verified 20-member remote batch, actual interruption costs, the extra orphan
  rerun, PowerShell wrapper encoding, and limits of long-task reliability claims.
- [remote-output-acceptance.md](references/remote-output-acceptance.md):
  independent saved-batch verification after remote execution, negative controls
  for stale or non-normal output, and recovery of engines whose controller exited.
  The independent `orphan_output_guard.py` records qualified adoptions separately;
  it never reruns a member or invents an unknown engine exit code.

- [charls-son-urban-full-mi-20261023.md](references/charls-son-urban-full-mi-20261023.md):
  the original Windows 20-MI provenance repair and complete independent readback,
  restored from its unmerged historical guide branch. Keep C3/C4 semantics,
  predictor-matrix checks, GH07-to-GH15 start identity and the inference boundary.

- [apim-v2-implementation-acceptance.md](references/apim-v2-implementation-acceptance.md): Chapter 4 schema-2 workflow, model/effect mapping, isolated template route, native acceptance matrix and migration boundary.
- [example_config_v2.R](assets/example_config_v2.R), `scripts/apim_v2_config.R`, `scripts/apim_v2_models.R` and `scripts/apim_v2_runtime.R`: configurable APIM/APIMeM/APIMoM/APIMeMoM (b, a or a+b moderated paths) pipeline with genuine multidimensional `[[init]]` expansion.
- `scripts/validate_apim_v2_native.py` and `scripts/validate_benchmark.py`: independent source-artifact formula/output-binding and queue-overlap validation.

- [native-worker-and-quadrature-recovery.md](references/native-worker-and-quadrature-recovery.md): bind native Rterm/Rscript jobs by identity, separate startup and estimation failures, preserve free-format outputs, and calibrate quadrature before complete-MI inference.


- [binary-observed-interaction-computation.md](references/binary-observed-interaction-computation.md):
  avoid unnecessary integration for an observed binary moderator when the
  conditional Gaussian model has an equivalent known-class representation;
  calibrate all parameters and robust covariance before using it, and keep
  faster computation separate from admissibility and complete MI inference.
- [interaction-template-semantic-audit.md](references/interaction-template-semantic-audit.md):
  actual-input semantic checks after group/control migration, zero mixed-cluster
  diagnostics, duplicate-submission recovery, bounded calibration, and corrected delivery.

- [artifact_manifest.py](scripts/artifact_manifest.py): build and verify complete
  result-package hashes without self-reference. Pin the manifest hash outside
  the package; byte integrity is separate from numerical validation.

- [charls-roster-missingness.md](references/charls-roster-missingness.md):
  verify child/household crosswalks before within-family contrasts, distinguish
  structural absence from missing responses, and prepare scoped moderation inputs
  without treating additive MI or a complete-case pilot as full inference.

- [charls-factor-score-pilot.md](references/charls-factor-score-pilot.md):
  use a bounded, explicitly approximate FSCORES route only after latent-income
  timeout, with correct SAVEDATA syntax, resource gating, and RStudio recovery
  evidence. Historical income wording is clarified by the current estimand
  boundary in the cross-machine reference.

- [charls-gender-edu-full-mi.md](references/charls-gender-edu-full-mi.md):
  native RStudio recovery, WSL/Windows path boundaries, readback-only repair, and a full 20-member latent working-MI family.
- [charls-oldest-edu-full-mi.md](references/charls-oldest-edu-full-mi.md):
  a second full CHARLS H4.2 family showing the native `C:/` contract repair,
  durable progress versus stale MCP status, serialized Mplus admission, and
  public readback boundaries.
- [charls-son-edu-full-mi.md](references/charls-son-edu-full-mi.md):
  a third full CHARLS H4.2 family documenting the precompiled-directory
  `FileExistsError`, clean retry admission, stale async progress, the MI
  auxiliary export gate, and independent Rubin verification.
- [charls-two-stage-income-sensitivity.md](references/charls-two-stage-income-sensitivity.md):
  avoid duplicate first-stage MI fits, reject stale-input output reuse, and
  distinguish score-regression arithmetic from complete latent inference.

- [charls-baseline-control-contract.md](references/charls-baseline-control-contract.md):
  freeze CHARLS baseline control identities, household roster missingness, and MI
  admission gates before submitting a migrated model.

- [rstudio-foreground-diagnostic-recovery.md](references/rstudio-foreground-diagnostic-recovery.md):
  recover bounded native RStudio/ClaudeR calls after foreground diagnostic
  stalls without restarting workers or duplicating Mplus submissions; preserve
  the distinction between observed timing and an established cause.

- [bounded-research-reopening.md](references/bounded-research-reopening.md):
  resume author-approved mechanism research after scoped closeout, reuse prior
  failed attempts, bound pilot cost, distinguish H4 feasibility from complete MI,
  and rebuild adjacent-construct external-study inputs before fitting.

- [cfps-review-scale-and-sensitivity.md](references/cfps-review-scale-and-sensitivity.md):
  follow-up manuscript review after completed reproduction, actual CESD scale
  identity, common-sample sensitivity, Mplus line/label repairs, wrapped
  diagnostics and the boundary before adding more interactions.

- [figure-and-lrt-scientific-audit.md](references/figure-and-lrt-scientific-audit.md):
  SVG rendering limits, conditional curve equations, syntax-based axes,
  imputation permutations and comparable-likelihood repairs.

- [pp-lgcm-document-reconciliation.md](references/pp-lgcm-document-reconciliation.md):
  output-specific producer binding, historical-sidecar limits, Word simple fields,
  stacked-imputation descriptions and truncated NLM response handling.
- [cross-dataset-migration.md](references/cross-dataset-migration.md): move a
  research framework between panel studies, audit measurement and historical
  provenance, and validate each model family. Includes irregular-time loadings.
- [reusable-models.md](references/reusable-models.md): substitute data and source
  column names through `model_mapping.R`, preserving explicit growth-model
  syntax; validate renamed-column reuse before applying it to a new study.
- [mplus_workflow.R](scripts/mplus_workflow.R): exclusive-directory runner for
  a self-contained `mplusObject`, output diagnostics and hash manifests.
- [synthetic-smoke.R](assets/synthetic-smoke.R): licensed integration template.
- [replication.md](references/replication.md): old scripts, imputations and
  exploratory branches.
- [validation.md](references/validation.md): acceptance and evidence boundaries.
- [windows-result-export.md](references/windows-result-export.md): recover
  long-path table/plot export failures from saved objects, verify artifact
  hashes, and release only owned idle headless browsers.
- [compare_numeric_data.py](scripts/compare_numeric_data.py): streaming, keyed
  comparison of numeric CSV/free-format data with explicit schema, missing
  values and tolerance; aggregate differences only, without row identifiers.
- [power-loss-recovery.md](references/power-loss-recovery.md): recover local
  queues after power loss or reboot while preserving completed estimates.
- [pp-lgcm-worked-example.md](references/pp-lgcm-worked-example.md): project
  worked example mapping Tables 4.2.1, 4.3.1 and 4.4.2.1 to independent
  model families, success-first scheduling and manuscript acceptance gates.
- [cfps-acceptance.md](references/cfps-acceptance.md): completed-producer
  boundary, canonical render artifacts, semantic table binding and explicit
  manuscript acceptance states; incremental input audits, overwritten historical
  sidecars, derived interaction labels and LRT evidence checks.
- [cfps-residual-register.md](references/cfps-residual-register.md): PP-LGCM
  residual-register workflow, MI data-readback versus scientific acceptance,
  income-derivation diagnostics, and resource-gated submission boundaries.
- [cfps-historical-reproduction-candidate.md](references/cfps-historical-reproduction-candidate.md):
  turn the full audited cell ledger into an isolated historical-reproduction
  candidate packet before deciding whether any new estimation is justified.
- [cfps-historical-release-ledger.md](references/cfps-historical-release-ledger.md):
  combine the closed historical version, rounding and review contracts while
  keeping 669 limitation/deferred cells and scientific release gates explicit.
- [cfps-deferred-recovery-queue.md](references/cfps-deferred-recovery-queue.md):
  classify the 669 deferred cells into dependency-blocked, failed, unprepared
  and historical-sidecar limits; reopen them only with a new evidence contract.
- [cfps-deferred-output-audit.md](references/cfps-deferred-output-audit.md):
  read existing `.out` files without rerunning Mplus, separate ordinary
  warnings and ignored auxiliary exports from incomplete MI replications, and
  preserve the moderation/VCOV inference boundary.
- [cfps-scientific-boundary-audit.md](references/cfps-scientific-boundary-audit.md):
  keep version choice, LRT evidence, MI acceptance, and derived-score source
  rules separate while reusing historical outputs.
- [cfps-lrt-disposition.md](references/cfps-lrt-disposition.md):
  preserve historical LRT displays while withholding formal p-value release
  until exact pair, nesting and pooling contracts are complete.
- [cfps-lrt-data-identity.md](references/cfps-lrt-data-identity.md):
  verify real `.dat` hashes and the second-layer primary-MI crosswalk before
  releasing D2 or pooled LRT results.
- [cfps-mi-v3-hold.md](references/cfps-mi-v3-hold.md):
  separate successful MI data readback from income-definition and convergence
  acceptance before submitting downstream consumers.
- [cfps-mi-v3-preflight.md](references/cfps-mi-v3-preflight.md):
  isolated Windows repair admission, bounded income support, final MI diagnostics,
  and downstream producer/consumer release gates.
- [cfps-rank-source-disposition.md](references/cfps-rank-source-disposition.md):
  bind score sources before consumers and keep four rebuild-required sources
  outside the estimation queue.
- [charls-scientific-gate.md](references/charls-scientific-gate.md):
  reuse existing CHARLS artifacts while keeping timeout, boundary and formal
  adoption states separate.
- [charls-boundary-readback.md](references/charls-boundary-readback.md):
  independently read existing CHARLS registries and distinguish summary rows,
  process closures, timeout cases and method-review rows.
- [windows-skill-compatibility.md](references/windows-skill-compatibility.md):
  Windows-specific atomic-write and symlink-capability lessons from the full
  repository test run.
- [cfps-rounding-contract.md](references/cfps-rounding-contract.md):
  reproduce the historical AIC/BIC display precision from existing outputs and
  the observed R rounding behavior without rerunning models.
- [windows_host_profile.py](scripts/windows_host_profile.py): lightweight Windows-native
  admission profile with physical/commit/disk headroom, native CPU samples and
  paging telemetry; the full process census is optional.
- [windows-performance-admission.md](references/windows-performance-admission.md):
  measured Windows resource admission, parent-chain ownership, MplusAutomation
  run contract, and the rule that paging counters require joint interpretation.
- [type1-tech3-calibration.md](references/type1-tech3-calibration.md):
  measured single-slot TECH3 calibration, parameter-identity checks, and stale
  ClaudeR async-record recovery after durable completion.
- [windows-memory-census.md](references/windows-memory-census.md):
  RSS/private-byte interpretation, MCP/RStudio process attribution, and safe
  reclamation boundaries on a 16 GiB Windows host.
- [external-mplus-classification.md](references/external-mplus-classification.md):
  classify Windows Mplus processes by parent chain and working directory so
  external chapter audits do not get counted as CFPS/CHARLS estimates.
- [cfps-review-331-technical-triage.md](references/cfps-review-331-technical-triage.md):
  distinguish a scientific review queue from missing Mplus producers and route
  the formerly diagnostic fit groups and the twelve technically reconciled derived
  alias groups.
- [charls-reuse-first-boundary.md](references/charls-reuse-first-boundary.md): Windows
  CHARLS registry/artifact reuse-first inventory, FCS/MI/boundary checks, and the separation
  between engine success and scientific adoption.
- [type1-joint-structure-calibration.md](references/type1-joint-structure-calibration.md):
  modeled indicators that also act as predictors, historical `SAVEDATA` errors,
  and the boundary between a restricted Gaussian check and exact `TYPE=RANDOM`
  plus `XWITH` likelihood calibration.
- [cfps-derived-word-label-audit.md](references/cfps-derived-word-label-audit.md):
  Windows read-only verification of DOCX X/W/Z/Y labels against exact R
  `XWITH` blocks and historical Mplus parameters; prevents numeric reverse-
  basename matching from silently selecting the wrong producer. It also records
  the R `readModels`/`rename`/`tab_spanner` assembly layer, where aliases can
  reverse the displayed table labels.
- [cfps-figure-provenance.md](references/cfps-figure-provenance.md):
  target-aware DOCX media pairing, SVG label matching, dynamic `SimpleSlope_`,
  `TwoWay_`, and `ThreeWay_Facet_` producer binding, and explicit boundaries for
  figures whose historical generator is outside the six PP-LGCM scripts.
- [cfps-rank-source-readback.md](references/cfps-rank-source-readback.md):
  read back all 16 rank/score sources and 384 consumer bindings from existing
  evidence, preserve four isolated corrected-score candidates, and keep MI-gated
  consumer submission closed until scientific acceptance.
- [cfps-moderation-readback.md](references/cfps-moderation-readback.md):
  read-only inventory of existing moderation `.out` files, interpretation
  boundaries, and pre-specified paths for future checks.
- [cfps-moderation-optimization.md](references/cfps-moderation-optimization.md):
  theory-led ways to improve information and power while prohibiting
  post-hoc significance selection, including the dual within-output/global
  multiplicity readback and NLM review boundary.
- [cfps-b1-b2-boundary.md](references/cfps-b1-b2-boundary.md):
  evidence limits for MI D2/LRT release and conditional-slope Wald testing.
- [cfps-moderation-conclusion.md](references/cfps-moderation-conclusion.md):
  evidence-constrained reporting language for moderation results.
- [cfps-moderation-evidence-v2.md](references/cfps-moderation-evidence-v2.md):
  ClaudeR/RStudio read-only audit of 56 historical moderation outputs, audit-only
  multiplicity columns, covariance availability, and safe interpretation bounds.
- [cfps-manuscript-provenance.md](references/cfps-manuscript-provenance.md):
  combined table/figure/source/runtime checkpoint that keeps historical draft
  reproduction separate from scientific release and downstream CHARLS/NLM gates.
- [cfps-six-script-lineage.md](references/cfps-six-script-lineage.md):
  six-script role map, exact line/hash audit, MI support-range boundary, and
  source-to-table/figure gating rules for the PP-LGCM draft.
- [acceptance_contracts.py](scripts/acceptance_contracts.py): portable comparison
  counting, printed-number rounding boundaries and minimum LRT evidence gates.
- [cross-tool-handoff.md](references/cross-tool-handoff.md): Windows routing
  and evidence contracts for RStudio, Stata, compareGroups, Word, Zotero, PDF
  and NLM workflows.
- [nlm-three-pass.md](references/nlm-three-pass.md): the required three-pass
  NLM review before a final manuscript or appendix is released.
- [nlm-network.md](references/nlm-network.md): the Windows/MacBook Clash Verge
  egress gate for `notebooklm.google.com`.
- [nlm-cli-auth.md](references/nlm-cli-auth.md): version-aware `nlm 0.13+`
  capability and authentication checks. `nlm notebook list --json` is the
  authoritative auth proof, and the Clash rule is host-local.
- [thesis-refiner-nlm-contract.md](references/thesis-refiner-nlm-contract.md):
  the handoff contract consumed by the canonical `论文精炼助手` skill.
- [lpa-lca-workflow.md](references/lpa-lca-workflow.md): LCA/LPA class enumeration,
  semantic class naming, posterior classification and category-probability plots.
- [lta-workflow.md](references/lta-workflow.md): LTA measurement invariance,
  transition probabilities, Step-3 boundaries and the Chapter 7 decision to
  separate descriptive Mplus models from R-side logistic regression.
- [ms-lta-workflow.md](references/ms-lta-workflow.md): syntax-first Mover–Stayer
  classification, sparse mover diagnostics, automatic repairs and alluvial
  reporting.
- [chapter7-replay-map.md](references/chapter7-replay-map.md): model-family to
  script/output/manuscript evidence map for the Chapter 7 replay.
- [chapter7-method-source-audit-20261001.json](references/chapter7-method-source-audit-20261001.json):
  citation-key, DOI/URI and attachment-verification boundaries.
- [zotero-windows.md](references/zotero-windows.md): Windows local API,
  reversible stale-lock recovery and attachment/full-text evidence contract.

## Operational Rules

- Resolve and pass `Mplus_command` explicitly. Use native Windows R and Mplus
  when the statistical runtime is on Windows, including WSL-controlled tasks.
- Set `killOnFail=FALSE` in shared environments. Recovery must not terminate
  unrelated Mplus jobs; supervise only processes owned by this run.
- Pre-provision packages in an isolated library. Do not run old scripts'
  installation, clearing or deletion commands in the user's foreground session.
- Keep estimator, seeds, starts, integration, constraints and missing-data
  rules intact. Infrastructure repairs and statistical changes need separate
  records and result namespaces.
- Budget R workers multiplied by Mplus processors, plus memory and disk. The
  number of source scripts is not a sufficient concurrency recommendation.
- Keep a headless local monitor as the durable evidence collector. The executor
  owns long-running polling; the supervisor samples only at startup, terminal
  transitions and resource/heartbeat alerts. If the monitor dies, verify disk
  headroom and restart exactly one collector before considering coordinator
  recovery. Do not treat a visible panel or stale `PROGRESS.md` as model proof.
- Resume only after validating input/specification hashes and prior outputs.
  File existence alone cannot establish a successful prior run.
- Treat queue `deferred` as an intentional, evidenced exclusion from the
  completed-estimate set. It blocks consumers and must remain visible in the
  final manuscript audit; do not silently convert it to success or failure.
- Share synthetic examples and anonymized lessons, not private participant
  data, personal paths or Mplus licenses.

## Windows NLM reliability

Use `scripts/nlm_reliability.py` and `references/windows-nlm-reliability.md` for
Windows UTF-8 query capture, bounded retry classification, source validation
and the `WINDOWS_NLM_E2E_PASS` release marker. `READY_FOR_NLM` from a notebook
list is not equivalent to a successful source query. The Chapter 7 acceptance
receipt is `final_delivery_20260930/nlm_final_manifest_20261001.json`; retain
the two independent A5 result files and exclude empty-source responses.

升级或评估新版Mplus前，读取[版本兼容性与性能验证](references/mplus-version-compatibility.md)。
