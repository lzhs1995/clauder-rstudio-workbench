#!/usr/bin/env Rscript
# Synthetic CI Test Suite (10 Scenario Groups) for ch7_cross_survey_guardrails_20261217.R
# Public-safe: 100% synthetic data only, zero empirical estimates, zero local paths.

script_args <- commandArgs(trailingOnly = FALSE)
file_arg <- grep("^--file=", script_args, value = TRUE)
this_dir <- if (length(file_arg) > 0L) dirname(normalizePath(sub("^--file=", "", file_arg[1L]))) else getwd()
source(file.path(dirname(this_dir), "skills", "mplusautomation-guide", "scripts", "ch7_cross_survey_guardrails_20261217.R"))

expect_err <- function(expr, pattern) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) grepl(pattern, conditionMessage(e), fixed = TRUE))
  if (!isTRUE(ok)) stop(sprintf("Expected error matching '%s' did not occur.", pattern))
}

# Group 1 (boundary_case): T=2 K=4 G=2 unconstrained MS-LTA hard block vs standard 2W LTA allow
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = FALSE), "UNDERIDENTIFIED_T2_MSLTA")
stopifnot(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = FALSE)$ok)
stopifnot(ch7_check_mslta_t2_identifiability(3L, 4L, has_G = TRUE)$ok)
stopifnot(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = TRUE)$ok)

# Group 2 (synthetic_perturbation): Profile permutation logit identity & reference-class invariance
L_orig <- matrix(c(
  11.0, -3.5, -4.0, 0.0,
  -2.5, 9.5, -5.0, 0.0,
  -4.2, -3.8, 8.8, 0.0,
  -10.5, -7.2, -9.1, 0.0
), nrow = 4, byrow = TRUE)
L_perm <- ch7_remap_step1_logits_general(L_orig, c(3L, 1L, 4L, 2L))
stopifnot(all(abs(L_perm[, 4]) < 1e-12))
stopifnot(abs(L_perm[1, 1] - (L_orig[3, 3] - L_orig[3, 2])) < 1e-12)
expect_err(ch7_remap_step1_logits_general(L_orig, c(1L, 1L, 2L, 3L)), "valid permutation")

# Group 3 (mismatch_fixture): SAVEDATA >8-char key collision rejection vs non-key positional allow
expect_err(ch7_check_savedata_header_policy(c("ID", "MLCC1", "MLCC1"), key_cols = c("ID", "MLCC1")), "SAVEDATA_KEY_DUPLICATE")
res_nk <- ch7_check_savedata_header_policy(c("CORESD_T", "CORESD_T", "ID", "MLCC1"), key_cols = c("ID", "MLCC1"), allow_nonkey_positional = TRUE)
stopifnot(res_nk$pass, res_nk$requires_positional_map, identical(res_nk$nonkey_duplicates, "CORESD_T"))
expect_err(ch7_check_savedata_header_policy(c("CORESD_T", "CORESD_T", "ID", "MLCC1"), allow_nonkey_positional = FALSE), "SAVEDATA_NONKEY_DUPLICATE")

# Group 4 (schema_validation): Dynamic proxy ID capacity (no fixed 99999 cap) & leading-zero preservation
ids <- c("0010234501", "0010234502", "2099999999")
px <- ch7_check_proxy_id_capacity(ids, max_integer_width = 7L)
stopifnot(px$pass, identical(px$crosswalk$source_id, ids), px$n == 3L)
expect_err(ch7_check_proxy_id_capacity(c("001", "001")), "PROXY_ID_DUPLICATE")
expect_err(ch7_check_proxy_id_capacity(paste0("ID", seq_len(12)), max_integer_width = 1L), "PROXY_ID_OVERFLOW")

# Group 5 (mismatch_fixture): Byte-exact file check catches CRLF vs LF
f1 <- tempfile(); f2 <- tempfile(); f3 <- tempfile()
on.exit(unlink(c(f1, f2, f3)), add = TRUE)
writeBin(charToRaw("TITLE: synth;\nANALYSIS: TYPE=MIXTURE;\n"), f1)
writeBin(charToRaw("TITLE: synth;\nANALYSIS: TYPE=MIXTURE;\n"), f2)
writeBin(charToRaw("TITLE: synth;\r\nANALYSIS: TYPE=MIXTURE;\r\n"), f3)
stopifnot(ch7_verify_byte_exact(f1, f2)$byte_exact)
stopifnot(!ch7_verify_byte_exact(f1, f3)$byte_exact)

# Group 6 (boundary_case): Strict LPA count validation rejects missing/negative/sum mismatch
ok_lpa <- ch7_extract_lpa_min_class_strict(c(120, 280, 100), total_n = 500)
stopifnot(ok_lpa$min_count == 100, abs(ok_lpa$min_prop - 0.2) < 1e-12)
expect_err(ch7_extract_lpa_min_class_strict(c(120, NA, 100), total_n = 500), "LPA_COUNTS_MISSING")
expect_err(ch7_extract_lpa_min_class_strict(c(120, -5, 385), total_n = 500), "LPA_COUNTS_NEGATIVE")
expect_err(ch7_extract_lpa_min_class_strict(c(120, 200, 100), total_n = 500), "LPA_COUNTS_SUM_MISMATCH")

# Group 7 (synthetic_perturbation): Complete joint pattern counts, single-pass conservation, Mover vs Ever-Transition
grid <- expand.grid(G = 1:2, C1 = 1:2, C2 = 1:2, C3 = 1:2)
grid$count <- ifelse(grid$G == 2 & grid$C1 == grid$C2 & grid$C2 == grid$C3, 40.0,
                     ifelse(grid$G == 2, 0.0, ifelse(grid$C1 == grid$C2 & grid$C2 == grid$C3, 30.0, 10.0)))
# Total: G=2 diagonal (2*40=80), G=1 diagonal (2*30=60), G=1 off-diag (6*10=60) => total=200
# Mover share = 120/200 = 0.60, Ever-transition = 60/200 = 0.30 (strictly distinct!)
sm <- ch7_summarize_estimated_patterns(grid, K = 2L, T_waves = 3L, has_G = TRUE, total_n = 200)
stopifnot(abs(sm$mover_group_share - 0.60) < 1e-12)
stopifnot(abs(sm$ever_transition_rate - 0.30) < 1e-12)
stopifnot(abs(sm$stayer_residual_transition_rate - 0.0) < 1e-12)
stopifnot(all(vapply(sm$wave_marginals, function(v) abs(sum(v) - 1.0) < 1e-12, logical(1))))

# Group 8 (mismatch_fixture): Pattern validation catches missing key, duplicate key, negative count, invalid class
expect_err(ch7_summarize_estimated_patterns(grid[-1, ], K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_INCOMPLETE_KEYSET")
expect_err(ch7_summarize_estimated_patterns(rbind(grid, grid[1, ]), K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_DUPLICATE_KEY")
g_neg <- grid; g_neg$count[1] <- -0.1
expect_err(ch7_summarize_estimated_patterns(g_neg, K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_NEGATIVE_OR_NA_COUNT")
g_badc <- grid; g_badc$C2[1] <- 5L
expect_err(ch7_summarize_estimated_patterns(g_badc, K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_INVALID_CLASS_DOMAIN")

# Group 9 (schema_validation): Dual Entropy + Auto-Fixed Parameters + LL Replication diagnostics
synth_out_ok <- c(
  "THE MODEL ESTIMATION TERMINATED NORMALLY",
  "THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED.",
  "C1 ON G;",
  "     Entropy                         0.905",
  "     Entropy                         0.712",
  "THE FOLLOWING PARAMETERS WERE FIXED:",
  "Parameter 19, %G#2% [C2#1]"
)
dg_ok <- ch7_parse_mplus_diagnostics(synth_out_ok)
stopifnot(dg_ok$normal_terminated, dg_ok$ll_replicated,
          abs(dg_ok$overall_entropy - 0.905) < 1e-12,
          abs(dg_ok$g_entropy - 0.712) < 1e-12,
          length(dg_ok$auto_fixed_params) == 1L)
synth_out_local <- c("THE MODEL ESTIMATION TERMINATED NORMALLY", "THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED.")
dg_loc <- ch7_parse_mplus_diagnostics(synth_out_local)
stopifnot(dg_loc$normal_terminated, !dg_loc$ll_replicated)

# Group 10 (boundary_case): MLR scaled chi-square nested prerequisite & invalid cd guard
trd_ok <- ch7_mlr_scaled_chisq(ll0 = -1050.0, ll1 = -1020.0, p0 = 20L, p1 = 30L, c0 = 1.1, c1 = 1.2)
stopifnot(trd_ok$df == 10L, trd_ok$cd > 0, trd_ok$trd > 0, trd_ok$p_value >= 0 && trd_ok$p_value <= 1)
expect_err(ch7_mlr_scaled_chisq(ll0 = -1050.0, ll1 = -1020.0, p0 = 30L, p1 = 30L, c0 = 1.1, c1 = 1.2), "MLR_TRD_NONPOSITIVE_DF")
expect_err(ch7_mlr_scaled_chisq(ll0 = -1050.0, ll1 = -1020.0, p0 = 20L, p1 = 30L, c0 = 2.0, c1 = 1.0), "MLR_TRD_INVALID_CD")

cat("TEST_CH7_CROSS_SURVEY_GUARDRAILS_20261217: ALL 10 SCENARIO GROUPS PASS\n")
