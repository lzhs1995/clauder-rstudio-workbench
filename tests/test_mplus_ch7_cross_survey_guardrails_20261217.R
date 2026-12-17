#!/usr/bin/env Rscript
# Synthetic CI Test Suite (10 Scenario Groups, R3 Hardened against R2-B1..R2-B4 & R2-A1)
# Public-safe: 100% synthetic data only, zero empirical estimates, zero local paths.

script_args <- commandArgs(trailingOnly = FALSE)
file_arg <- grep("^--file=", script_args, value = TRUE)
this_dir <- if (length(file_arg) > 0L) dirname(normalizePath(sub("^--file=", "", file_arg[1L]))) else getwd()
source(file.path(dirname(this_dir), "skills", "mplusautomation-guide", "scripts", "ch7_cross_survey_guardrails_20261217.R"))

expect_err <- function(expr, pattern) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) grepl(pattern, conditionMessage(e), fixed = TRUE))
  if (!isTRUE(ok)) stop(sprintf("Expected error matching '%s' did not occur.", pattern))
}

# Group 1 (R2-B2): Identifiability guard, same-J two-decomposition counterexample, cross-model credential refusal, archival precedence
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = FALSE), "UNDERIDENTIFIED_T2_MSLTA")
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = 1), "INVALID_LOGICAL")
expect_err(ch7_check_mslta_t2_identifiability(2L, 4L, has_G = NA), "INVALID_LOGICAL")
expect_err(ch7_check_mslta_t2_identifiability(2.5, 4L, has_G = FALSE), "INVALID_POS_INT")
expect_err(ch7_check_mslta_t2_identifiability(2L, NA_integer_, has_G = FALSE), "INVALID_POS_INT")
no_g_chk <- ch7_check_mslta_t2_identifiability(2L, 4L, has_G = FALSE)
stopifnot(identical(no_g_chk$status, "STANDARD_NO_G"), is.na(no_g_chk$interpretable_g_shares))
# T=2 K=3 with G=2 without reviewed constraints MUST be PENDING (not interpretable!)
k3_pend <- ch7_check_mslta_t2_identifiability(2L, 3L, has_G = TRUE, extra_constraints = FALSE)
stopifnot(identical(k3_pend$status, "PENDING_MANUAL_IDENTIFICATION_REVIEW"), !k3_pend$interpretable_g_shares)
pend <- ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = TRUE, identification_reviewed = FALSE)
stopifnot(identical(pend$status, "PENDING_MANUAL_IDENTIFICATION_REVIEW"), !pend$interpretable_g_shares)
rev_ok <- ch7_check_mslta_t2_identifiability(2L, 4L, has_G = TRUE, extra_constraints = TRUE, identification_reviewed = TRUE)
stopifnot(isTRUE(rev_ok$interpretable_g_shares), identical(rev_ok$status, "REVIEWED_CONSTRAINED_T2_G"))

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
# Cross-model / incomplete / pending / ok=FALSE credential borrowing ALL rejected:
bad_ok <- rev_ok; bad_ok$ok <- FALSE
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = bad_ok), "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY")
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = no_g_chk), "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY")
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = ch7_check_mslta_t2_identifiability(3L, 4L, TRUE)), "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY")
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = ch7_check_mslta_t2_identifiability(2L, 3L, TRUE, TRUE, TRUE)), "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY")
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = list(interpretable_g_shares = TRUE)), "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY")
expect_err(ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = pend), "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY")
# Archival readback ALWAYS masks G shares even when structure_check = rev_ok
ar25 <- ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = rev_ok, archival_readback_only = TRUE)
ar50 <- ch7_summarize_estimated_patterns(d50, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, archival_readback_only = TRUE)
stopifnot(is.na(ar25$mover_group_share), is.na(ar50$mover_group_share),
          !ar25$g_shares_interpretable, abs(ar25$ever_transition_rate - ar50$ever_transition_rate) < 1e-12)
# Reviewed matching T=2 K=4 check or standard no-G LTA passes
ok_rev <- ch7_summarize_estimated_patterns(d25, K = 4L, T_waves = 2L, has_G = TRUE, total_n = 1000L, structure_check = rev_ok)
stopifnot(isTRUE(ok_rev$g_shares_interpretable), abs(ok_rev$stayer_group_share - 0.25) < 1e-12)
ok_t2_lta <- ch7_summarize_estimated_patterns(
  transform(expand.grid(C1 = 1:4, C2 = 1:4), count = as.vector(J) * 1000),
  K = 4L, T_waves = 2L, has_G = FALSE, total_n = 1000L, structure_check = no_g_chk
)
stopifnot(abs(ok_t2_lta$ever_transition_rate - 0.30) < 1e-12)

# Group 2: K=5 softmax-equivalence permutation + K x (K-1) shape + MLCC sync + fractional perm rejection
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

# Group 3 (R2-B3): SAVEDATA layout parser refuses E12.4/I0/F3.5; full-name check rejects LONGNAME1 vs LONGNAME2, key collision, & non-key swaps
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
stopifnot(nrow(lay) == 4L, identical(lay$format[4], "I6"))
# R3-B1: Valid variable names starting with TECH/PLOT (TECHIDX, PLOTGRP) must NOT truncate subsequent columns!
lay_tp <- ch7_parse_savedata_layout(c(
  "  Order and format of variables",
  "    X1             F10.3",
  "    TECHIDX        F10.3",
  "    PLOTGRP        F10.3",
  "    MLCC1          F10.3",
  "    ROW_ID         I6",
  ""
))
stopifnot(nrow(lay_tp) == 5L, identical(lay_tp$printed_name[c(2, 3, 5)], c("TECHIDX", "PLOTGRP", "ROW_ID")))
# Unsupported format AFTER TECHIDX must still be caught!
expect_err(ch7_parse_savedata_layout(c(
  "  Order and format of variables",
  "    TECHIDX        F10.3",
  "    X2             E12.4",
  "    ROW_ID         I6"
)), "SAVEDATA_UNSUPPORTED_FORMAT")
# Conflicting explicit long name in positional_map when original_col_names is omitted MUST be rejected!
expect_err(ch7_check_savedata_header_policy(
  printed_col_names = c("LONGNAME", "ID", "MLCC1"),
  key_cols = c("LONGNAME1", "ID", "MLCC1"),
  positional_map = c(LONGNAME2 = 1L, ID = 2L, MLCC1 = 3L)
), "SAVEDATA_POSITIONAL_MAP_NAME_CONFLICT")
# Unsupported Fortran format E12.4 MUST fail (never truncate half the table!)
expect_err(ch7_parse_savedata_layout(c(
  "  Order and format of variables",
  "    X1             F10.3",
  "    X2             E12.4",
  "    MLCC1          F10.3",
  "    MLCC1          F10.3"
)), "SAVEDATA_UNSUPPORTED_FORMAT")
expect_err(ch7_parse_savedata_layout(c("  Order and format of variables", "    ID I0")), "SAVEDATA_INVALID_FORMAT")
expect_err(ch7_parse_savedata_layout(c("  Order and format of variables", "    X1 F3.5")), "SAVEDATA_INVALID_FORMAT")
# Original name mismatch LONGNAME1 vs LONGNAME2 rejected!
expect_err(ch7_check_savedata_header_policy(
  printed_col_names = c("LONGNAME", "ID", "MLCC1"),
  key_cols = c("LONGNAME1", "ID", "MLCC1"),
  original_col_names = c("LONGNAME2", "ID", "MLCC1")
), "SAVEDATA_KEY_ORIG_MISSING")
# Two distinct key_cols collapsing to same 8-char prefix rejected!
expect_err(ch7_check_savedata_header_policy(
  printed_col_names = c("COVARIAT", "ID", "MLCC1"),
  key_cols = c("COVARIAT_A", "COVARIAT_B", "ID", "MLCC1")
), "SAVEDATA_KEY_DUPLICATE")
# Swapped non-key originals caught when original_col_names supplied!
expect_err(ch7_check_savedata_header_policy(
  lay$printed_name, key_cols = c("ROW_ID", "MLCC1"),
  original_col_names = c("CORESD_T1", "CORESD_T2", "MLCC1", "ROW_ID"),
  col_formats = lay$format,
  positional_map = c(CORESD_T2 = 1L, CORESD_T1 = 2L, MLCC1 = 3L, ROW_ID = 4L),
  allow_nonkey_positional = TRUE
), "SAVEDATA_POSITIONAL_MAP_ORIG_MISMATCH")
# Missing col_formats under allow_nonkey_positional rejected; full valid map passes!
expect_err(ch7_check_savedata_header_policy(
  lay$printed_name, key_cols = c("ROW_ID", "MLCC1"), allow_nonkey_positional = TRUE
), "SAVEDATA_FORMATS_REQUIRED")
ok_full <- ch7_check_savedata_header_policy(
  lay$printed_name, key_cols = c("ROW_ID", "MLCC1"),
  original_col_names = c("CORESD_T1", "CORESD_T2", "MLCC1", "ROW_ID"),
  col_formats = lay$format,
  positional_map = c(CORESD_T1 = 1L, CORESD_T2 = 2L, MLCC1 = 3L, ROW_ID = 4L),
  allow_nonkey_positional = TRUE
)
stopifnot(ok_full$pass, ok_full$nonkey_disambiguated, identical(ok_full$status, "PASS_FULL_LAYOUT_DISAMBIGUATED"))
ok_keys_only <- ch7_check_savedata_header_policy(
  lay$printed_name, key_cols = c("ROW_ID", "MLCC1"), col_formats = lay$format,
  positional_map = c(MLCC1 = 3L, ROW_ID = 4L), allow_nonkey_positional = TRUE
)
stopifnot(ok_keys_only$pass, !ok_keys_only$nonkey_disambiguated,
          identical(ok_keys_only$status, "PASS_KEYS_POSITIONALLY_BOUND_NONKEY_UNRESOLVED"))

# Group 4: Dynamic proxy ID capacity, I<w>/F<w>.<d> overflow, wide >99999 positive case & I/O roundtrip
ids_small <- c("0010234501", "0010234502", "2099999999")
px <- ch7_check_proxy_id_capacity(ids_small, max_integer_width = 7L, savedata_format = "F10.3", verify_roundtrip = TRUE)
stopifnot(px$pass, px$roundtrip_verified, identical(px$crosswalk$source_id, ids_small))
ids_wide <- sprintf("%010d", seq_len(100005L))
px_wide <- ch7_check_proxy_id_capacity(ids_wide, max_integer_width = 6L, savedata_format = "I6", verify_roundtrip = TRUE)
stopifnot(px_wide$pass, px_wide$roundtrip_verified, px_wide$n == 100005L, px_wide$required_digits == 6L)
expect_err(ch7_check_proxy_id_capacity(ids_wide, max_integer_width = 6L, savedata_format = "I5"), "SAVEDATA_FORMAT_OVERFLOW")
expect_err(ch7_check_proxy_id_capacity(c("001", "   ")), "PROXY_ID_INVALID")
expect_err(ch7_check_proxy_id_capacity(c("001", "001")), "PROXY_ID_DUPLICATE")
expect_err(ch7_check_proxy_id_capacity(ids_small, max_integer_width = 10L), "PROXY_ID_WIDTH_UNSAFE")

# Group 5: Byte-exact file check catches CRLF vs LF
f1 <- tempfile(); f2 <- tempfile(); f3 <- tempfile()
on.exit(unlink(c(f1, f2, f3)), add = TRUE)
writeBin(charToRaw("TITLE: synth;\nANALYSIS: TYPE=MIXTURE;\n"), f1)
writeBin(charToRaw("TITLE: synth;\nANALYSIS: TYPE=MIXTURE;\n"), f2)
writeBin(charToRaw("TITLE: synth;\r\nANALYSIS: TYPE=MIXTURE;\r\n"), f3)
stopifnot(ch7_verify_byte_exact(f1, f2)$byte_exact, !ch7_verify_byte_exact(f1, f3)$byte_exact)

# Group 6: Precision-scaled LPA conservation bound rejects (5, 5.49) vs N=10 & N=0
ok_lpa <- ch7_extract_lpa_min_class_strict(c(120.000, 280.000, 100.000), total_n = 500L, printed_decimals = 3L)
stopifnot(ok_lpa$min_count == 100, abs(ok_lpa$min_prop - 0.2) < 1e-12)
expect_err(ch7_extract_lpa_min_class_strict(c(5.00, 5.49), total_n = 10L, printed_decimals = 2L), "LPA_COUNTS_SUM_MISMATCH")
expect_err(ch7_extract_lpa_min_class_strict(c(0, 0), total_n = 0L), "INVALID_POS_INT")
expect_err(ch7_extract_lpa_min_class_strict(c(120, NA, 100), total_n = 500L), "LPA_COUNTS_MISSING")

# Group 7 (R2-B4): Joint patterns (T=3), exact & 5-decimal printed marginals, full inflow/outflow conservation
grid <- expand.grid(G = 1:2, C1 = 1:2, C2 = 1:2, C3 = 1:2)
grid$count <- ifelse(grid$G == 2 & grid$C1 == grid$C2 & grid$C2 == grid$C3, 40.0,
                     ifelse(grid$G == 2, 0.0, ifelse(grid$C1 == grid$C2 & grid$C2 == grid$C3, 30.0, 10.0)))
sm <- ch7_summarize_estimated_patterns(
  grid, K = 2L, T_waves = 3L, has_G = TRUE, total_n = 200L,
  expected_marginals = list(c(0.5, 0.5), c(0.5, 0.5), c(0.5, 0.5))
)
stopifnot(abs(sm$mover_group_share - 0.60) < 1e-12, abs(sm$ever_transition_rate - 0.30) < 1e-12,
          sm$n_verified_against_total_n, identical(sm$marginal_check_status, "VERIFIED_EXACT"),
          sm$flow_conservation_max_abs_err < 1e-12)
# 5-decimal printed external marginals accepted cleanly when expected_marginal_decimals = 5L
grid_3 <- expand.grid(C1 = 1:3, C2 = 1:3); grid_3$count <- c(100, 10, 10, 10, 100, 10, 10, 10, 40)
p_t1 <- round(c(120, 120, 60) / 300, 5); p_t2 <- round(c(120, 120, 60) / 300, 5)
# Slightly perturb by 3e-6 (within 5-decimal half-ulp 5e-6)
sm_5d <- ch7_summarize_estimated_patterns(
  grid_3, K = 3L, T_waves = 2L, has_G = FALSE, total_n = 300L,
  expected_marginals = list(c(0.400003, 0.399997, 0.200000), p_t2), expected_marginal_decimals = 5L
)
stopifnot(identical(sm_5d$marginal_check_status, "VERIFIED_PRINTED_5DEC"))

# Group 8 (R2-B4): Rejects 1+1e-10 class code, duplicate 'count' column, out-of-range marginals (1.001/-0.001), & +0.49 drift
g_eps <- grid; g_eps$C1[1] <- 1 + 1e-10
expect_err(ch7_summarize_estimated_patterns(g_eps, K = 2L, T_waves = 3L, has_G = TRUE, total_n = 200L), "PATTERN_INVALID_CLASS_DOMAIN")
g_dupcol <- grid; g_dupcol[[ncol(g_dupcol) + 1L]] <- 999; names(g_dupcol)[ncol(g_dupcol)] <- "count"
expect_err(ch7_summarize_estimated_patterns(g_dupcol, K = 2L, T_waves = 3L, has_G = TRUE, total_n = 200L), "PATTERN_DUPLICATE_COLNAMES")
expect_err(ch7_summarize_estimated_patterns(
  transform(expand.grid(C1 = 1:2, C2 = 1:2), count = c(100, 0, 0, 0)),
  K = 2L, T_waves = 2L, has_G = FALSE, total_n = 100L,
  expected_marginals = list(c(1.0009, -0.0009), c(1.0, 0.0)), expected_marginal_decimals = 3L
), "PATTERN_MARGINALS_OUT_OF_RANGE")
grid_16 <- expand.grid(C1 = 1:4, C2 = 1:4); grid_16$count <- 10.0 / 16.0
grid_16_bad <- grid_16; grid_16_bad$count[1] <- grid_16_bad$count[1] + 0.49
expect_err(ch7_summarize_estimated_patterns(grid_16_bad, K = 4L, T_waves = 2L, has_G = FALSE, total_n = 10L, printed_decimals = 2L), "PATTERN_SUM_MISMATCH")
expect_err(ch7_summarize_estimated_patterns(grid[-1, ], K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_INCOMPLETE_KEYSET")
expect_err(ch7_summarize_estimated_patterns(rbind(grid, grid[1, ]), K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_DUPLICATE_KEY")
g_inf <- grid; g_inf$count[1] <- Inf
expect_err(ch7_summarize_estimated_patterns(g_inf, K = 2L, T_waves = 3L, has_G = TRUE), "PATTERN_INVALID_COUNT")

# Group 9 (R2-B1): Native Mplus prefixes ('VARIABLES.  THE FOLLOWING...', 'WARNING:  THE BEST...'), LL conflict, malformed/out-of-range Entropy
synth_native <- c(
  "TITLE: THE MODEL ESTIMATION TERMINATED NORMALLY;",
  "INPUT READING TERMINATED NORMALLY",
  "THE MODEL ESTIMATION TERMINATED NORMALLY",
  "WARNING:  THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED.  THE",
  "     SOLUTION MAY NOT BE TRUSTWORTHY DUE TO LOCAL MAXIMA.",
  "     TO AVOID SINGULARITY OF THE INFORMATION MATRIX, THE FOLLOWING",
  "     VARIABLES.  THE FOLLOWING PARAMETERS WERE FIXED:",
  "",
  "     Parameter 34, %G#1% C4#1 ON C3#2",
  "CLASSIFICATION QUALITY",
  "     Entropy                         0.905",
  "Classification Quality for C1",
  "     Entropy                         0.980",
  "Classification Quality for G",
  "     Entropy                         0.712"
)
dg <- ch7_parse_mplus_diagnostics(synth_native)
stopifnot(dg$normal_terminated,
          identical(dg$ll_replication_status, "NOT_REPLICATED"), !dg$ll_replicated,
          abs(dg$overall_entropy - 0.905) < 1e-12, identical(dg$overall_entropy_status, "OK"),
          abs(dg$g_entropy - 0.712) < 1e-12, identical(dg$g_entropy_status, "OK"),
          identical(dg$auto_fixed_parse_status, "PARSED"),
          nrow(dg$auto_fixed_params_df) == 1L, dg$auto_fixed_params_df$param_no[1] == 34L,
          identical(dg$auto_fixed_params_df$model_block[1], "%G#1%"))
# Conflicting positive + negative LL messages MUST return CONFLICTING & ll_replicated=FALSE
dg_conf <- ch7_parse_mplus_diagnostics(c(synth_native, "THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED."))
stopifnot(identical(dg_conf$ll_replication_status, "CONFLICTING"), !dg_conf$ll_replicated)
# Out-of-range (1.5, 9.9) and malformed ('0.84oops') Entropy MUST NOT be marked OK!
dg_bad_e1 <- ch7_parse_mplus_diagnostics(c("INPUT READING TERMINATED NORMALLY", "CLASSIFICATION QUALITY", "     Entropy  1.5", "Classification Quality for G", "     Entropy  0.84oops"))
stopifnot(is.na(dg_bad_e1$overall_entropy), identical(dg_bad_e1$overall_entropy_status, "OUT_OF_RANGE"),
          is.na(dg_bad_e1$g_entropy), identical(dg_bad_e1$g_entropy_status, "UNPARSEABLE_VALUE"))
# Missing G section & duplicate G section
dg_nog <- ch7_parse_mplus_diagnostics(synth_native[-c(14, 15)])
stopifnot(is.na(dg_nog$g_entropy), identical(dg_nog$g_entropy_status, "MISSING_SECTION"))
dg_dupg <- ch7_parse_mplus_diagnostics(c(synth_native, "Classification Quality for G", "     Entropy                         0.650"))
stopifnot(is.na(dg_dupg$g_entropy), identical(dg_dupg$g_entropy_status, "AMBIGUOUS_DUPLICATE_SECTION"))
# R3-B2: INPUT INSTRUCTIONS without INPUT READING TERMINATED NORMALLY:
# (a) When SUMMARY OF ANALYSIS IS present (46/57 real Mplus files), delimit cleanly after SUMMARY OF ANALYSIS and ignore TITLE echo!
dg_sum <- ch7_parse_mplus_diagnostics(c(
  "INPUT INSTRUCTIONS",
  "  TITLE:",
  "    THE MODEL ESTIMATION TERMINATED NORMALLY",
  "    THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED.",
  "    CLASSIFICATION QUALITY",
  "    Entropy 0.999",
  "SUMMARY OF ANALYSIS",
  "THE MODEL ESTIMATION TERMINATED NORMALLY",
  "WARNING:  THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED.",
  "CLASSIFICATION QUALITY",
  "     Entropy                         0.880"
))
stopifnot(dg_sum$body_located, identical(dg_sum$body_parse_mode, "DELIMITED_AFTER_INPUT_ECHO"),
          dg_sum$normal_terminated, identical(dg_sum$ll_replication_status, "NOT_REPLICATED"),
          abs(dg_sum$overall_entropy - 0.880) < 1e-12, identical(dg_sum$overall_entropy_status, "OK"))
# (b) When BOTH INPUT READING TERMINATED NORMALLY and SUMMARY OF ANALYSIS are absent after INPUT INSTRUCTIONS -> UNLOCATED_BODY!
dg_unloc <- ch7_parse_mplus_diagnostics(c(
  "INPUT INSTRUCTIONS",
  "  TITLE:",
  "    THE MODEL ESTIMATION TERMINATED NORMALLY",
  "    THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED."
))
stopifnot(!dg_unloc$body_located, identical(dg_unloc$body_parse_mode, "UNLOCATED_INPUT_ECHO_ONLY"),
          !dg_unloc$normal_terminated, identical(dg_unloc$ll_replication_status, "UNLOCATED_BODY"))
# TITLE-only spoofing
dg_spoof <- ch7_parse_mplus_diagnostics(c("TITLE: THE MODEL ESTIMATION TERMINATED NORMALLY;", "INPUT READING TERMINATED NORMALLY"))
stopifnot(!dg_spoof$normal_terminated, identical(dg_spoof$ll_replication_status, "NOT_REPORTED"),
          identical(dg_spoof$auto_fixed_parse_status, "NONE_REPORTED"))

# Group 10: MLR scaled chi-square rejects reversed LL, fractional p1, negative c0, NA
trd_ok <- ch7_mlr_scaled_chisq(ll0 = -1050.0, ll1 = -1020.0, p0 = 20L, p1 = 30L, c0 = 1.1, c1 = 1.2)
stopifnot(trd_ok$df == 10L, trd_ok$cd > 0, trd_ok$trd > 0, !trd_ok$nesting_and_sample_verified_by_caller)
expect_err(ch7_mlr_scaled_chisq(ll0 = -100, ll1 = -110, p0 = 2L, p1 = 4L, c0 = 1, c1 = 1), "MLR_TRD_REVERSED_LL")
expect_err(ch7_mlr_scaled_chisq(ll0 = -1050, ll1 = -1020, p0 = 2L, p1 = 4.9, c0 = 1, c1 = 1), "INVALID_NONNEG_INT")
expect_err(ch7_mlr_scaled_chisq(ll0 = -1050, ll1 = -1020, p0 = 2L, p1 = 4L, c0 = -1, c1 = 1), "MLR_TRD_NONPOSITIVE_SCALING")
expect_err(ch7_mlr_scaled_chisq(ll0 = NA_real_, ll1 = -1020, p0 = 2L, p1 = 4L, c0 = 1, c1 = 1), "INVALID_NUMERIC")

cat("TEST_CH7_CROSS_SURVEY_GUARDRAILS_20261217: ALL 10 R3-HARDENED SCENARIO GROUPS PASS\n")
