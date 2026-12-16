#!/usr/bin/env Rscript
# Synthetic CI Test Suite (10 Scenario Groups, R2 Hardened against W2 B1-B5/A1-A3 & W5 B1-B6/A2-A3)
# Public-safe: 100% synthetic data only, zero empirical estimates, zero local paths.

script_args <- commandArgs(trailingOnly = FALSE)
file_arg <- grep("^--file=", script_args, value = TRUE)
this_dir <- if (length(file_arg) > 0L) dirname(normalizePath(sub("^--file=", "", file_arg[1L]))) else getwd()
source(file.path(dirname(this_dir), "skills", "mplusautomation-guide", "scripts", "ch7_cross_survey_guardrails_20261217.R"))

expect_err <- function(expr, pattern) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) grepl(pattern, conditionMessage(e), fixed = TRUE))
  if (!isTRUE(ok)) stop(sprintf("Expected error matching '%s' did not occur.", pattern))
}

# Group 1 (W2 B1 + W5 B1): Identifiability guard + same-J two-decomposition counterexample (w=0.25 vs w=0.50)
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = FALSE), "UNDERIDENTIFIED_T2_MSLTA")
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = 1), "INVALID_LOGICAL")
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = NA), "INVALID_LOGICAL")
expect_err(ch7_check_mslta_t2_identifiability(2.5, 4L, has_G = FALSE), "INVALID_POS_INT")
expect_err(ch7_check_mslta_t2_identifiability(2L, NA_integer_, has_G = FALSE), "INVALID_POS_INT")
stopifnot(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = FALSE)$interpretable_g_shares)
pend <- ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = TRUE, identification_reviewed = FALSE)
stopifnot(identical(pend$status, "PENDING_MANUAL_IDENTIFICATION_REVIEW"), !pend$interpretable_g_shares)
rev_ok <- ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = TRUE, identification_reviewed = TRUE)
stopifnot(rev_ok$interpretable_g_shares)

# Construct two distinct T=2, K=4, G=2 decompositions with identical marginal joint table J (w=0.25 vs w=0.50)
J <- matrix(0.025, 4, 4); diag(J) <- 0.175
S <- diag(4)
mk_decomp <- function(w, N = 1000) {
  stay_m <- (w / 4) * S
  move_m <- J - stay_m
  stopifnot(all(move_m > 0))
  g1 <- expand.grid(C1 = 1:4, C2 = 1:4); g1$G <- 1L; g1$count <- as.vector(move_m) * N
  g2 <- expand.grid(C1 = 1:4, C2 = 1:4); g2$G <- 2L; g2$count <- as.vector(stay_m) * N
  rbind(g1, g2)[, c("G", "C1", "C2", "count")]
}
d25 <- mk_decomp(0.25); d50 <- mk_decomp(0.50)
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L), "UNREVIEWED_T2_MSLTA_SUMMARY")
expect_err(ch7_summarize_estimated_patterns(d50, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L), "UNREVIEWED_T2_MSLTA_SUMMARY")
ar25 <- ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, archival_readback_only = TRUE)
ar50 <- ch7_summarize_estimated_patterns(d50, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, archival_readback_only = TRUE)
stopifnot(is.na(ar25$mover_group_share), is.na(ar50$mover_group_share),
          !ar25$g_shares_interpretable, abs(ar25$ever_transition_rate - ar50$ever_transition_rate) < 1e-12)
# Reviewed constrained T=2 K=4 or standard T=2 K=4 without G passes cleanly
ok_t2_lta <- ch7_summarize_estimated_patterns(
  transform(expand.grid(C1 = 1:4, C2 = 1:4), count = as.vector(J) * 1000),
  K = 4L, T_waves = 2L, has_G = FALSE, total_n = 1000L
)
stopifnot(abs(ok_t2_lta$ever_transition_rate - 0.30) < 1e-12)

# Group 2 (W2 A1 + W5 B3): K=5 softmax-equivalence permutation + K x (K-1) shape + MLCC sync + fractional perm rejection
softmax_rows <- function(M) {
  E <- exp(M - apply(M, 1, max))
  E / rowSums(E)
}
L5 <- matrix(c(
  8.0, -2.0, -3.0, -4.0, 0.0,
  -1.5, 7.5, -2.5, -3.5, 0.0,
  -3.0, -2.0, 6.5, -1.0, 0.0,
  -4.0, -3.0, -2.0, 9.0, 0.0,
  -5.0, -4.0, -3.0, -2.0, 0.0
), nrow = 5, byrow = TRUE)
p5 <- c(4L, 2L, 5L, 1L, 3L)
L5_p <- ch7_remap_step1_logits_general(L5, p5, output_shape = "square")
stopifnot(all(abs(L5_p[, 5]) < 1e-12),
          max(abs(softmax_rows(L5_p) - softmax_rows(L5)[p5, p5])) < 1e-12)
L_red <- matrix(c(4.2, -3.8), nrow = 2, ncol = 1)
L_red_p <- ch7_remap_step1_logits_general(L_red, c(2L, 1L), output_shape = "auto")
stopifnot(identical(dim(L_red_p), c(2L, 1L)), abs(L_red_p[1, 1] - 3.8) < 1e-12, abs(L_red_p[2, 1] - (-4.2)) < 1e-12)
stopifnot(identical(ch7_remap_mlcc_with_perm(c(3L, 1L, 4L, 2L), c(3L, 1L, 4L, 2L)), c(1L, 2L, 3L, 4L)))
expect_err(ch7_remap_step1_logits_general(L5, p5 + 0.1), "INVALID_PERM")
expect_err(ch7_remap_step1_logits_general(matrix(c(Inf, 0, 0, 0), 2, 2), c(1L, 2L)), "NONFINITE_MATRIX")

# Group 3 (W2 B2 + W5 B2): SAVEDATA layout parser + 8-char collision + verified positional map binding
synth_layout_out <- c(
  "SAVEDATA INFORMATION",
  "  Order and format of variables",
  "    CORESD_T       F10.3",
  "    CORESD_T       F10.3",
  "    MLCC1          F10.3",
  "    ROW_ID         I6",
  ""
)
lay <- ch7_parse_savedata_layout(synth_layout_out)
stopifnot(nrow(lay) == 4L, identical(lay$printed_name, c("CORESD_T", "CORESD_T", "MLCC1", "ROW_ID")),
          identical(lay$format[4], "I6"))
expect_err(ch7_check_savedata_header_policy(
  printed_col_names = c("LONGNAME", "LONGNAME", "ID", "MLCC1"),
  key_cols = c("LONGNAME1", "ID", "MLCC1"),
  original_col_names = c("LONGNAME1", "LONGNAME2", "ID", "MLCC1")
), "SAVEDATA_KEY_DUPLICATE")
expect_err(ch7_check_savedata_header_policy(lay$printed_name, key_cols = c("ROW_ID", "MLCC1", "MLCC2")), "SAVEDATA_KEY_MISSING")
expect_err(ch7_check_savedata_header_policy(lay$printed_name, key_cols = c("ROW_ID", "MLCC1"), allow_nonkey_positional = FALSE), "SAVEDATA_NONKEY_DUPLICATE")
pend_pos <- ch7_check_savedata_header_policy(lay$printed_name, key_cols = c("ROW_ID", "MLCC1"), col_formats = lay$format, allow_nonkey_positional = TRUE)
stopifnot(!pend_pos$pass, identical(pend_pos$status, "PENDING_POSITIONAL_MAP_VERIFICATION"))
ok_pos <- ch7_check_savedata_header_policy(
  lay$printed_name, key_cols = c("ROW_ID", "MLCC1"), col_formats = lay$format,
  positional_map = c(MLCC1 = 3L, ROW_ID = 4L), allow_nonkey_positional = TRUE
)
stopifnot(ok_pos$pass, identical(ok_pos$status, "PASS_WITH_VERIFIED_POSITIONAL_MAP"),
          identical(unname(ok_pos$resolved_positions["ROW_ID"]), 4L))
expect_err(ch7_check_savedata_header_policy(
  lay$printed_name, key_cols = c("ROW_ID", "MLCC1"),
  positional_map = c(MLCC1 = 4L, ROW_ID = 3L), allow_nonkey_positional = TRUE
), "SAVEDATA_POSITIONAL_MAP_MISMATCH")

# Group 4 (W2 B2 + W5 A2): Dynamic proxy ID capacity, I<w>/F<w>.<d> overflow, wide >99999 positive case & I/O roundtrip
ids_small <- c("0010234501", "0010234502", "2099999999")
px <- ch7_check_proxy_id_capacity(ids_small, max_integer_width = 7L, savedata_format = "F10.3", verify_roundtrip = TRUE)
stopifnot(px$pass, px$roundtrip_verified, identical(px$crosswalk$source_id, ids_small))
# Wide-column > 99999 positive case with I6 roundtrip and I5 overflow rejection
ids_wide <- sprintf("%010d", seq_len(100005L))
px_wide <- ch7_check_proxy_id_capacity(ids_wide, max_integer_width = 6L, savedata_format = "I6", verify_roundtrip = TRUE)
stopifnot(px_wide$pass, px_wide$roundtrip_verified, px_wide$n == 100005L, px_wide$required_digits == 6L)
expect_err(ch7_check_proxy_id_capacity(ids_wide, max_integer_width = 6L, savedata_format = "I5"), "SAVEDATA_FORMAT_OVERFLOW")
expect_err(ch7_check_proxy_id_capacity(c("001", "   ")), "PROXY_ID_INVALID")
expect_err(ch7_check_proxy_id_capacity(c("001", "001")), "PROXY_ID_DUPLICATE")
expect_err(ch7_check_proxy_id_capacity(ids_small, max_integer_width = 10L), "PROXY_ID_WIDTH_UNSAFE")

# Group 5 (mismatch_fixture): Byte-exact file check catches CRLF vs LF
f1 <- tempfile(); f2 <- tempfile(); f3 <- tempfile()
on.exit(unlink(c(f1, f2, f3)), add = TRUE)
writeBin(charToRaw("TITLE: synth;\nANALYSIS: TYPE=MIXTURE;\n"), f1)
writeBin(charToRaw("TITLE: synth;\nANALYSIS: TYPE=MIXTURE;\n"), f2)
writeBin(charToRaw("TITLE: synth;\r\nANALYSIS: TYPE=MIXTURE;\r\n"), f3)
stopifnot(ch7_verify_byte_exact(f1, f2)$byte_exact, !ch7_verify_byte_exact(f1, f3)$byte_exact)

# Group 6 (W2 B4 + W5 B5): Precision-scaled LPA conservation bound rejects (5, 5.49) vs N=10 & N=0
ok_lpa <- ch7_extract_lpa_min_class_strict(c(120.000, 280.000, 100.000), total_n = 500L, printed_decimals = 3L)
stopifnot(ok_lpa$min_count == 100, abs(ok_lpa$min_prop - 0.2) < 1e-12)
expect_err(ch7_extract_lpa_min_class_strict(c(5.00, 5.49), total_n = 10L, printed_decimals = 2L), "LPA_COUNTS_SUM_MISMATCH")
expect_err(ch7_extract_lpa_min_class_strict(c(0, 0), total_n = 0L), "INVALID_POS_INT")
expect_err(ch7_extract_lpa_min_class_strict(c(120, NA, 100), total_n = 500L), "LPA_COUNTS_MISSING")

# Group 7 (W2 B1+B4 + W5 B1+B5): Joint patterns (T=3) distinguish Mover vs Ever-Transition, check marginals & flow conservation
grid <- expand.grid(G = 1:2, C1 = 1:2, C2 = 1:2, C3 = 1:2)
grid$count <- ifelse(grid$G == 2 & grid$C1 == grid$C2 & grid$C2 == grid$C3, 40.0,
                     ifelse(grid$G == 2, 0.0, ifelse(grid$C1 == grid$C2 & grid$C2 == grid$C3, 30.0, 10.0)))
sm <- ch7_summarize_estimated_patterns(
  grid, K = 2L, T_waves = 3L, has_G = TRUE, total_n = 200L,
  expected_marginals = list(c(0.5, 0.5), c(0.5, 0.5), c(0.5, 0.5))
)
stopifnot(abs(sm$mover_group_share - 0.60) < 1e-12, abs(sm$ever_transition_rate - 0.30) < 1e-12,
          sm$n_verified_against_total_n, identical(sm$marginal_check_status, "VERIFIED"),
          sm$flow_conservation_max_abs_err < 1e-12)
sm_no_n <- ch7_summarize_estimated_patterns(grid, K = 2L, T_waves = 3L, has_G = TRUE, total_n = NULL)
stopifnot(identical(sm_no_n$n_check_status, "UNCHECKED_NO_INDEPENDENT_N"))

# Group 8 (W2 B4 + W5 B5): 16-cell 2-decimal N=10 +0.49 drift rejected; missing/duplicate/Inf/marginal mismatch rejected
grid_16 <- expand.grid(C1 = 1:4, C2 = 1:4); grid_16$count <- 10.0 / 16.0
grid_16_bad <- grid_16; grid_16_bad$count[1] <- grid_16_bad$count[1] + 0.49
expect_err(ch7_summarize_estimated_patterns(grid_16_bad, K = 4L, T_waves = 2L, has_G = FALSE, total_n = 10L, printed_decimals = 2L), "PATTERN_SUM_MISMATCH")
expect_err(ch7_summarize_estimated_patterns(grid[-1, ], K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_INCOMPLETE_KEYSET")
expect_err(ch7_summarize_estimated_patterns(rbind(grid, grid[1, ]), K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_DUPLICATE_KEY")
g_inf <- grid; g_inf$count[1] <- Inf
expect_err(ch7_summarize_estimated_patterns(g_inf, K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_INVALID_COUNT")
expect_err(ch7_summarize_estimated_patterns(grid, K = 2L, T_waves = 3L, has_G = TRUE, total_n = 200L,
                                            expected_marginals = list(c(0.8, 0.2), c(0.5, 0.5), c(0.5, 0.5))), "PATTERN_MARGINAL_MISMATCH")

# Group 9 (W2 B3 + W5 B4): Original order, swapped order, missing G, duplicate G, blank-line fixed params, TITLE spoofing
synth_out <- c(
  "TITLE: THE MODEL ESTIMATION TERMINATED NORMALLY;",
  "INPUT READING TERMINATED NORMALLY",
  "THE MODEL ESTIMATION TERMINATED NORMALLY",
  "THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED.",
  "THE FOLLOWING PARAMETERS WERE FIXED:",
  "",
  "Parameter 19, %G#2% [C2#1]",
  "CLASSIFICATION QUALITY",
  "     Entropy                         0.905",
  "Classification Quality for G",
  "     Entropy                         0.712",
  "Classification Quality for C1",
  "     Entropy                         0.980"
)
dg <- ch7_parse_mplus_diagnostics(synth_out)
stopifnot(dg$normal_terminated, identical(dg$ll_replication_status, "REPLICATED"),
          abs(dg$overall_entropy - 0.905) < 1e-12, identical(dg$overall_entropy_status, "OK"),
          abs(dg$g_entropy - 0.712) < 1e-12, identical(dg$g_entropy_status, "OK"),
          identical(dg$auto_fixed_parse_status, "PARSED"),
          nrow(dg$auto_fixed_params_df) == 1L, dg$auto_fixed_params_df$param_no[1] == 19L,
          identical(dg$auto_fixed_params_df$model_block[1], "%G#2%"))
# Swapped order (C1 before G) still gets G=0.712
synth_swapped <- c(synth_out[1:9], synth_out[12:13], synth_out[10:11])
dg_sw <- ch7_parse_mplus_diagnostics(synth_swapped)
stopifnot(abs(dg_sw$g_entropy - 0.712) < 1e-12, identical(dg_sw$g_entropy_status, "OK"))
# Missing G section returns NA + MISSING_SECTION (never steals C1's 0.980!)
dg_nog <- ch7_parse_mplus_diagnostics(synth_out[-c(10, 11)])
stopifnot(is.na(dg_nog$g_entropy), identical(dg_nog$g_entropy_status, "MISSING_SECTION"),
          abs(dg_nog$overall_entropy - 0.905) < 1e-12)
# Duplicate G section returns NA + AMBIGUOUS_DUPLICATE_SECTION
dg_dupg <- ch7_parse_mplus_diagnostics(c(synth_out, "Classification Quality for G", "     Entropy                         0.650"))
stopifnot(is.na(dg_dupg$g_entropy), identical(dg_dupg$g_entropy_status, "AMBIGUOUS_DUPLICATE_SECTION"))
# TITLE-only spoofing + zero fixed params distinction
dg_spoof <- ch7_parse_mplus_diagnostics(c("TITLE: THE MODEL ESTIMATION TERMINATED NORMALLY;", "INPUT READING TERMINATED NORMALLY"))
stopifnot(!dg_spoof$normal_terminated, identical(dg_spoof$ll_replication_status, "NOT_REPORTED"),
          identical(dg_spoof$auto_fixed_parse_status, "NONE_REPORTED"))

# Group 10 (W2 A2 + W5 B6): MLR scaled chi-square rejects reversed LL, fractional p1, negative c0, NA
trd_ok <- ch7_mlr_scaled_chisq(ll0 = -1050.0, ll1 = -1020.0, p0 = 20L, p1 = 30L, c0 = 1.1, c1 = 1.2)
stopifnot(trd_ok$df == 10L, trd_ok$cd > 0, trd_ok$trd > 0, !trd_ok$nesting_and_sample_verified_by_caller)
expect_err(ch7_mlr_scaled_chisq(ll0 = -100, ll1 = -110, p0 = 2L, p1 = 4L, c0 = 1, c1 = 1), "MLR_TRD_REVERSED_LL")
expect_err(ch7_mlr_scaled_chisq(ll0 = -1050, ll1 = -1020, p0 = 2L, p1 = 4.9, c0 = 1, c1 = 1), "INVALID_NONNEG_INT")
expect_err(ch7_mlr_scaled_chisq(ll0 = -1050, ll1 = -1020, p0 = 2L, p1 = 4L, c0 = -1, c1 = 1), "MLR_TRD_NONPOSITIVE_SCALING")
expect_err(ch7_mlr_scaled_chisq(ll0 = NA_real_, ll1 = -1020, p0 = 2L, p1 = 4L, c0 = 1, c1 = 1), "INVALID_NUMERIC")

cat("TEST_CH7_CROSS_SURVEY_GUARDRAILS_20261217: ALL 10 HARDENED SCENARIO GROUPS PASS\n")
