# Cross-Survey LPA / LTA / MS-LTA Guardrails & Diagnostics (2026-12-17)

> **Scope**: Public, survey-agnostic methodological and engineering guardrails distilled from multi-survey panel mixture applications (CFPS, CHARLS, CLASS). All numeric examples below use synthetic fixtures only; zero empirical parameter estimates, subject records, or local absolute paths appear in this document.

## 1. Research Semantics & Variable-Direction Entry Guard
- Before compiling mixture syntax, record explicit study metadata: survey release ID, wave span vs. longitudinal balanced panel span (e.g., excluding a baseline wave lacking a cross-wave tracking ID), unit of analysis (person-wave vs. dyad-wave vs. child-slot-wave), indicator polarity (`higher_is_more` locked from questionnaire anchors—never inferred from sample means), and price/winsorization contract (nominal vs. CPI-adjusted; explicit tail percentiles such as `0.1%/99.9%` vs. `1%/99%`).
- When multi-slot child/parent records are collapsed to one dyad per wave, explicitly document the tie-break order and whether cross-wave partner switching can occur.

## 2. Two-Wave (`T = 2`) Unconstrained `G(2)` MS-LTA Underidentification Guard
- **Specific Structural Scope**: A two-wave (`T = 2`), four-class (`K = 4`) unconstrained two-class Mover-Stayer model (`G(2)`) with fixed classification error logits, free `G`-specific initial class distributions, and fixed stayer transitions has **19 free parameters** against **15 independent cell probabilities** (`4 x 4 - 1`).
- **Hard Guard**: `ch7_check_mslta_t2_identifiability()` refuses Stayer/Mover share interpretation for this underidentified specification. Use a full-rank 15-parameter standard two-wave 3-Step LTA (checking classification-error matrix rank and boundary logits) and report overall off-diagonal transition rates. Other two-wave specifications with explicit identifying constraints or historical replays must be reviewed individually.

## 3. Step-1 -> Step-3 Binding: SAVEDATA Truncation, Dynamic Proxy IDs, and Permutation Identity
- **SAVEDATA `>8`-Character Column Truncation**: Keep strict failure if any **critical column** (`ID`, `MLCC*`, `C*`, or active covariates) collides after Mplus 8-character truncation. Non-critical duplicated columns may only be disambiguated via explicit positional mapping tied to the Mplus-declared column layout.
- **Dynamic Proxy ID Capacity (No Fixed `99999` Cap)**: Determine integer proxy ID width dynamically from the active analytic sample size and Mplus fixed-width `SAVEDATA` format (e.g., large multi-wave panels can exceed 200,000 person-waves). Preserve original string IDs (including leading zeros) in a private 1:1 crosswalk outside public repositories and assert lossless write-and-readback (`max_abs_diff == 0`).
- **Profile-Verified Class Permutation**: Never rely on default total-score sorting across surveys. Confirm class permutation `perm` directly from estimated indicator profiles (2x2 quadrant fingerprinting is valid only when a four-class profile exhibits orthogonal 2x2 separation and must not be generalized blindly to arbitrary `K` or other surveys). When permuting classes, transform wave-specific `MLCC`, both axes of the classification-error logit matrix, and the last reference class via:
  $$\tilde{L}_{k,j} = L_{\pi(k),\pi(j)} - L_{\pi(k),\pi(K)}$$
  Keep raw printed logits and finite-cap truncation as separate, explicitly documented strategies.
- **Byte-Exact Input Reproduction**: Verify regenerated Step-3 `.inp` / `.dat` inputs with `readBin(..., what = "raw")` and SHA256 (catching CRLF/LF and trailing-byte discrepancies missed by `readLines()`).

## 4. Full-Precision Joint Pattern Counts, Dual Entropy, and Boundary Diagnostics
- **Single-Pass Pattern-Count Aggregation**: Compute wave-specific class shares, period-specific off-diagonal transition rates, Mover/Stayer group shares, and model-implied ever-transition rates in a single pass from Mplus `FINAL CLASS COUNTS AND PROPORTIONS FOR THE LATENT CLASSES BASED ON THE ESTIMATED MODEL` (available printed precision), asserting:
  1. Non-negative counts and valid class domains (`1..K`, `G in {1,2}`);
  2. Complete key set (`2 * K^T` for `G(2)` MS-LTA or `K^T` for LTA) with zero duplicate keys;
  3. Exact denominator and marginal conservation prior to final display rounding.
- **Mover Group Share vs. Ever-Transition Rate**: Never equate the Mover latent-group proportion (`P(G = 1)`) with the proportion of respondents who actually change classes at least once, because Movers are permitted to stay on the diagonal across waves.
- **Stayer Finite-Logit Disclosure**: In Mplus Mover-Stayer syntax where `%OVERALL%` fixes non-reference intercepts to `-10` and `%G#2%` fixes diagonal `ON` slopes to `+20` and off-diagonal slopes to `-10`, both components jointly determine conditional logits (`-10 + 20 = +10` on-diagonal, `-10 - 10 = -20` off-diagonal for non-reference classes), leaving a small finite-logit leakage (`< 0.02%`) that should be checked explicitly.
- **Dual Entropy, Auto-Fixed Parameters, and Local Optima**: Always extract and report both `Overall Entropy` and `G Classification Entropy`, parse `THE FOLLOWING PARAMETERS WERE FIXED:` into structured diagnostics, preserve nested-model prerequisites for MLR scaled chi-square difference tests, and run expanded `STARTS` + `OPTSEED` sensitivity checks whenever `THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED`.

## 5. Remote Windows Batch Execution & Publication Figures
- **Resource-Aware Remote Scheduling**: Record exact Mplus, R, and `MplusAutomation` versions, `STARTS`/`OPTSEED`, thread allocation, and job IDs. Use conservative concurrency (`max_parallel <= 2`, `processors <= 4` on 12-core/16-thread hosts, or serial `max_parallel = 1` for heavy models) and `BelowNormal` priority as field reference, adjusting to live host probes. After any transport stall, inspect existing queue/job status and resume collection—never blindly resubmit.
- **Publication Figures & Table/Text Separation**: Generate static figures directly from full-precision model-estimated counts (zero double rounding, single consistent legend, zero engineering labels in titles/subtitles) and pass a structured handoff manifest (source model, denominator, precision, figure order, SHA256) to downstream manuscript/Word formatting tools kept decoupled from `mplusautomation-guide`.
