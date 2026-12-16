#!/usr/bin/env Rscript
# Standalone, additive cross-survey LPA/LTA/MS-LTA guardrail & diagnostic helper module
# (2026-12-17 R2 — Hardened against ALL W2 B1-B5/A1-A3 & W5 B1-B6/A2-A3 findings; public-safe, zero empirical values).

.ch7_assert_scalar_pos_int <- function(x, name) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x) ||
      abs(x - round(x)) > 1e-9 || x < 1) {
    stop(sprintf("INVALID_POS_INT: %s must be a finite scalar positive integer.", name))
  }
  as.integer(round(x))
}

.ch7_assert_scalar_nonneg_int <- function(x, name) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x) ||
      abs(x - round(x)) > 1e-9 || x < 0) {
    stop(sprintf("INVALID_NONNEG_INT: %s must be a finite scalar non-negative integer.", name))
  }
  as.integer(round(x))
}

.ch7_assert_scalar_lgl <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("INVALID_LOGICAL: %s must be a non-NA scalar logical (TRUE or FALSE).", name))
  }
  x
}

.ch7_assert_scalar_finite_num <- function(x, name) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x)) {
    stop(sprintf("INVALID_NUMERIC: %s must be a finite numeric scalar.", name))
  }
  as.numeric(x)
}

# 1. Strict structural identifiability guard (W2 B1 + W5 B1)
ch7_check_mslta_t2_identifiability <- function(T_waves, K, has_G, extra_constraints = FALSE,
                                               identification_reviewed = FALSE) {
  T_waves <- .ch7_assert_scalar_pos_int(T_waves, "T_waves")
  K <- .ch7_assert_scalar_pos_int(K, "K")
  has_G <- .ch7_assert_scalar_lgl(has_G, "has_G")
  extra_constraints <- .ch7_assert_scalar_lgl(extra_constraints, "extra_constraints")
  identification_reviewed <- .ch7_assert_scalar_lgl(identification_reviewed, "identification_reviewed")

  if (has_G && T_waves == 2L && K == 4L && !extra_constraints) {
    stop(paste0(
      "UNDERIDENTIFIED_T2_MSLTA: Unconstrained T=2, K=4, G=2 MS-LTA with fixed classification errors, ",
      "free G-specific initial class distributions, and fixed stayer transitions has 1 + 2*3 + 4*3 = 19 free parameters ",
      "versus 15 independent cell probabilities (4x4 - 1). Refuse Stayer/Mover share interpretation; ",
      "use standard 15-parameter two-wave 3-Step LTA instead."
    ))
  }
  status <- if (has_G && T_waves == 2L && extra_constraints && !identification_reviewed) {
    "PENDING_MANUAL_IDENTIFICATION_REVIEW"
  } else {
    "IDENTIFIED_OR_STANDARD"
  }
  list(
    ok = TRUE,
    status = status,
    interpretable_g_shares = identical(status, "IDENTIFIED_OR_STANDARD"),
    T_waves = T_waves,
    K = K,
    has_G = has_G,
    extra_constraints_declared_by_caller = extra_constraints,
    identification_reviewed = identification_reviewed
  )
}

# 2. General profile-permutation logit remapping compatible with BOTH K x K and K x (K-1) shapes (W2 A1 + W5 B3)
ch7_remap_step1_logits_general <- function(L_mat, perm, output_shape = c("auto", "square", "reduced")) {
  output_shape <- match.arg(output_shape)
  if (!is.matrix(L_mat) || !is.numeric(L_mat)) stop("INVALID_MATRIX: L_mat must be a numeric matrix.")
  if (anyNA(L_mat) || any(!is.finite(L_mat))) stop("NONFINITE_MATRIX: L_mat contains NA/NaN/Inf.")
  K <- nrow(L_mat)
  nc <- ncol(L_mat)
  if (K < 2L) stop("INVALID_MATRIX: K must be >= 2.")

  if (nc == K) {
    L_full <- L_mat
    in_reduced <- FALSE
  } else if (nc == K - 1L) {
    L_full <- cbind(L_mat, rep(0.0, K))
    in_reduced <- TRUE
  } else {
    stop(sprintf("INVALID_MATRIX_SHAPE: L_mat must be K x K or K x (K-1), got %d x %d.", K, nc))
  }

  if (!is.numeric(perm) || length(perm) != K || anyNA(perm) || any(!is.finite(perm)) ||
      any(abs(perm - round(perm)) > 1e-9)) {
    stop("INVALID_PERM: perm must be a finite integer vector of length K.")
  }
  perm_i <- as.integer(round(perm))
  if (!setequal(perm_i, seq_len(K))) {
    stop("INVALID_PERM: perm must be a valid bijection/permutation of 1..K.")
  }

  out_full <- matrix(0.0, nrow = K, ncol = K)
  for (k in seq_len(K)) {
    for (j in seq_len(K)) {
      out_full[k, j] <- L_full[perm_i[k], perm_i[j]] - L_full[perm_i[k], perm_i[K]]
    }
  }
  want_reduced <- if (output_shape == "auto") in_reduced else (output_shape == "reduced")
  if (want_reduced) {
    out_full[, seq_len(K - 1L), drop = FALSE]
  } else {
    out_full
  }
}

# Synchronized MLCC recoding under perm[new] = old
ch7_remap_mlcc_with_perm <- function(old_mlcc, perm) {
  K <- length(perm)
  if (!is.numeric(perm) || anyNA(perm) || any(!is.finite(perm)) || any(abs(perm - round(perm)) > 1e-9)) {
    stop("INVALID_PERM: perm must be a finite integer permutation of 1..K.")
  }
  perm_i <- as.integer(round(perm))
  if (!setequal(perm_i, seq_len(K))) stop("INVALID_PERM: perm must be a valid permutation of 1..K.")
  if (!is.numeric(old_mlcc) || anyNA(old_mlcc) || any(!is.finite(old_mlcc)) ||
      any(abs(old_mlcc - round(old_mlcc)) > 1e-9) || !all(as.integer(round(old_mlcc)) %in% seq_len(K))) {
    stop("INVALID_MLCC: old_mlcc must contain valid integer classes in 1..K.")
  }
  match(as.integer(round(old_mlcc)), perm_i)
}

# 3a. Parse Mplus SAVEDATA "Order and format of variables" layout (W2 B2)
ch7_parse_savedata_layout <- function(out_lines) {
  hdr <- grep("^\\s*Order and format of variables\\s*$", out_lines, ignore.case = TRUE)
  if (length(hdr) == 0L) stop("SAVEDATA_LAYOUT_MISSING: 'Order and format of variables' block not found.")
  if (length(hdr) > 1L) stop("SAVEDATA_LAYOUT_AMBIGUOUS: Multiple 'Order and format of variables' blocks found.")

  names_v <- character(0)
  fmts_v <- character(0)
  j <- hdr[1L] + 1L
  # Skip blank lines immediately after header
  while (j <= length(out_lines) && !nzchar(trimws(out_lines[j]))) j <- j + 1L
  while (j <= length(out_lines)) {
    ln <- trimws(out_lines[j])
    if (!nzchar(ln)) break
    m <- regexec("^([A-Za-z0-9_#\\.]+)\\s+([IF][0-9]+(?:\\.[0-9]+)?)$", ln)
    toks <- regmatches(ln, m)[[1]]
    if (length(toks) != 3L) break
    names_v <- c(names_v, toupper(toks[2]))
    fmts_v <- c(fmts_v, toupper(toks[3]))
    j <- j + 1L
  }
  if (length(names_v) == 0L) stop("SAVEDATA_LAYOUT_EMPTY: No variable/format rows parsed.")
  data.frame(
    position = seq_along(names_v),
    printed_name = names_v,
    format = fmts_v,
    stringsAsFactors = FALSE
  )
}

# 3b. SAVEDATA 8-char truncation & layout binding policy (W2 B2 + W5 B2)
ch7_check_savedata_header_policy <- function(printed_col_names,
                                             key_cols,
                                             original_col_names = NULL,
                                             col_formats = NULL,
                                             positional_map = NULL,
                                             allow_nonkey_positional = FALSE) {
  if (!is.character(printed_col_names) || length(printed_col_names) == 0L ||
      anyNA(printed_col_names) || any(!nzchar(trimws(printed_col_names)))) {
    stop("SAVEDATA_HEADER_INVALID: printed_col_names must be non-empty, non-NA character strings.")
  }
  if (!is.character(key_cols) || length(key_cols) == 0L ||
      anyNA(key_cols) || any(!nzchar(trimws(key_cols)))) {
    stop("SAVEDATA_KEYS_INVALID: key_cols must explicitly declare active ID, wave MLCC, and covariate names.")
  }
  allow_nonkey_positional <- .ch7_assert_scalar_lgl(allow_nonkey_positional, "allow_nonkey_positional")

  trunc8 <- function(v) substr(toupper(trimws(v)), 1L, 8L)
  p_up <- trunc8(printed_col_names)
  k_up <- unique(trunc8(key_cols))

  if (!is.null(col_formats)) {
    if (!is.character(col_formats) || length(col_formats) != length(printed_col_names) ||
        anyNA(col_formats) || !all(grepl("^[IF][0-9]+(\\.[0-9]+)?$", toupper(trimws(col_formats))))) {
      stop("SAVEDATA_FORMATS_INVALID: col_formats must match printed_col_names with valid Mplus I/F formats.")
    }
  }

  if (!is.null(original_col_names)) {
    if (!is.character(original_col_names) || length(original_col_names) != length(printed_col_names) ||
        anyNA(original_col_names) || any(!nzchar(trimws(original_col_names)))) {
      stop("SAVEDATA_ORIG_INVALID: original_col_names must match length of printed_col_names.")
    }
    o_t8 <- trunc8(original_col_names)
    if (!identical(o_t8, p_up)) {
      stop("SAVEDATA_ORIG_PRINTED_MISMATCH: Truncated original_col_names do not match printed_col_names.")
    }
    o_dups <- unique(o_t8[duplicated(o_t8)])
    dup_key_orig <- intersect(k_up, o_dups)
    if (length(dup_key_orig) > 0L) {
      stop("SAVEDATA_KEY_DUPLICATE: Critical column(s) collide after 8-char Mplus truncation: ",
           paste(dup_key_orig, collapse = ", "))
    }
  }

  missing_keys <- setdiff(k_up, p_up)
  if (length(missing_keys) > 0L) {
    stop("SAVEDATA_KEY_MISSING: Required critical column(s) absent from SAVEDATA header: ",
         paste(missing_keys, collapse = ", "))
  }
  p_dups <- unique(p_up[duplicated(p_up)])
  dup_keys <- intersect(k_up, p_dups)
  if (length(dup_keys) > 0L) {
    stop("SAVEDATA_KEY_DUPLICATE: Critical column(s) duplicated in printed SAVEDATA header: ",
         paste(dup_keys, collapse = ", "))
  }

  # Validate explicit positional_map whenever provided (binds each key_col to exact 1-based column position)
  pos_verified <- FALSE
  resolved_positions <- setNames(match(k_up, p_up), k_up)
  if (!is.null(positional_map)) {
    if (!is.numeric(positional_map) || is.null(names(positional_map)) ||
        anyNA(positional_map) || any(!is.finite(positional_map)) ||
        any(abs(positional_map - round(positional_map)) > 1e-9)) {
      stop("SAVEDATA_POSITIONAL_MAP_INVALID: positional_map must be a named integer vector of 1-based column indices.")
    }
    pm_names <- trunc8(names(positional_map))
    pm_idx <- as.integer(round(positional_map))
    if (any(pm_idx < 1L | pm_idx > length(p_up)) || anyDuplicated(pm_idx) || !all(k_up %in% pm_names)) {
      stop("SAVEDATA_POSITIONAL_MAP_INVALID: Positions out of bounds, duplicated, or missing critical keys.")
    }
    for (i in seq_along(pm_names)) {
      if (!identical(p_up[pm_idx[i]], pm_names[i])) {
        stop(sprintf("SAVEDATA_POSITIONAL_MAP_MISMATCH: Position %d has '%s', expected '%s'.",
                     pm_idx[i], p_up[pm_idx[i]], pm_names[i]))
      }
    }
    resolved_positions <- setNames(pm_idx[match(k_up, pm_names)], k_up)
    pos_verified <- TRUE
  }

  if (length(p_dups) > 0L) {
    if (!allow_nonkey_positional) {
      stop("SAVEDATA_NONKEY_DUPLICATE: Duplicate column(s) rejected in strict default mode: ",
           paste(p_dups, collapse = ", "))
    }
    if (!pos_verified) {
      return(list(
        pass = FALSE,
        status = "PENDING_POSITIONAL_MAP_VERIFICATION",
        n_cols = length(p_up),
        nonkey_duplicates = p_dups,
        requires_positional_map = TRUE,
        resolved_positions = resolved_positions
      ))
    }
  }

  list(
    pass = TRUE,
    status = if (length(p_dups) > 0L) "PASS_WITH_VERIFIED_POSITIONAL_MAP" else "PASS_STRICT_UNIQUE",
    n_cols = length(p_up),
    nonkey_duplicates = p_dups,
    requires_positional_map = length(p_dups) > 0L,
    resolved_positions = resolved_positions
  )
}

# 3c. Dynamic proxy ID capacity + I<w>/F<w>.<d> format check + lossless write/readback verification (W2 B2 + W5 A2)
ch7_check_proxy_id_capacity <- function(source_ids, max_integer_width = 7L,
                                        savedata_format = NULL, verify_roundtrip = FALSE) {
  if (!is.character(source_ids) || length(source_ids) == 0L ||
      anyNA(source_ids) || any(!nzchar(trimws(source_ids)))) {
    stop("PROXY_ID_INVALID: source_ids must be non-empty, non-blank character strings.")
  }
  if (anyDuplicated(source_ids)) stop("PROXY_ID_DUPLICATE: source_ids must be unique 1:1.")
  w <- .ch7_assert_scalar_pos_int(max_integer_width, "max_integer_width")
  if (w > 9L) stop("PROXY_ID_WIDTH_UNSAFE: max_integer_width must be <= 9 for 32-bit R integers.")
  verify_roundtrip <- .ch7_assert_scalar_lgl(verify_roundtrip, "verify_roundtrip")

  n <- length(source_ids)
  cap <- as.numeric(10 ^ w - 1)
  if (n > cap) {
    stop(sprintf("PROXY_ID_OVERFLOW: Analytic N=%d exceeds %d-digit proxy capacity (%.0f).", n, w, cap))
  }

  fmt_type <- NULL; fw <- NULL; fd <- 0L
  if (!is.null(savedata_format)) {
    fmt_up <- toupper(trimws(savedata_format))
    if (grepl("^I[0-9]+$", fmt_up)) {
      fmt_type <- "I"
      fw <- as.integer(sub("^I([0-9]+)$", "\\1", fmt_up))
      fd <- 0L
    } else if (grepl("^F[0-9]+\\.[0-9]+$", fmt_up)) {
      fmt_type <- "F"
      m <- regexec("^F([0-9]+)\\.([0-9]+)$", fmt_up)
      toks <- regmatches(fmt_up, m)[[1]]
      fw <- as.integer(toks[2]); fd <- as.integer(toks[3])
    } else {
      stop("INVALID_SAVEDATA_FORMAT: Expected Mplus format like 'I5', 'I6', or 'F10.3'.")
    }
    needed_chars <- nchar(as.character(n)) + (if (fd > 0L) (fd + 1L) else 0L)
    if (needed_chars > fw) {
      stop(sprintf("SAVEDATA_FORMAT_OVERFLOW: Max proxy ID %d requires %d chars under %s (width %d).",
                   n, needed_chars, savedata_format, fw))
    }
  }

  proxy <- seq_len(n)
  roundtrip_ok <- FALSE
  if (verify_roundtrip) {
    tf <- tempfile(fileext = ".dat")
    on.exit(unlink(tf), add = TRUE)
    if (is.null(fmt_type) || fmt_type == "I") {
      w_out <- if (is.null(fw)) max(w, nchar(as.character(n))) else fw
      lines_out <- sprintf(paste0("%", w_out, "d"), proxy)
      if (any(nchar(lines_out) > w_out)) stop("PROXY_ID_ROUNDTRIP_WIDTH_EXCEEDED")
    } else {
      lines_out <- sprintf(paste0("%", fw, ".", fd, "f"), as.numeric(proxy))
      if (any(nchar(lines_out) > fw)) stop("PROXY_ID_ROUNDTRIP_WIDTH_EXCEEDED")
    }
    writeLines(lines_out, tf)
    rb <- suppressWarnings(as.numeric(trimws(readLines(tf, warn = FALSE))))
    if (length(rb) != n || anyNA(rb) || max(abs(rb - proxy)) != 0 || anyDuplicated(rb)) {
      stop("PROXY_ID_ROUNDTRIP_MISMATCH: Written and read-back proxy IDs failed 1:1 exact check.")
    }
    roundtrip_ok <- TRUE
  }

  list(
    pass = TRUE,
    check_level = if (roundtrip_ok) "CAPACITY_AND_IO_ROUNDTRIP_VERIFIED" else "CAPACITY_PREFLIGHT_ONLY",
    roundtrip_verified = roundtrip_ok,
    n = n,
    required_digits = nchar(as.character(n)),
    max_integer_width = w,
    savedata_format = savedata_format,
    crosswalk = data.frame(proxy_id = proxy, source_id = source_ids, stringsAsFactors = FALSE)
  )
}

ch7_verify_byte_exact <- function(path_a, path_b) {
  if (!file.exists(path_a) || !file.exists(path_b)) stop("BYTE_EXACT_MISSING: Both files must exist.")
  raw_a <- readBin(path_a, what = "raw", n = file.info(path_a)$size)
  raw_b <- readBin(path_b, what = "raw", n = file.info(path_b)$size)
  list(byte_exact = identical(raw_a, raw_b), bytes_a = length(raw_a), bytes_b = length(raw_b))
}

# 4a. Strict LPA class-count conservation bound scaled to printed decimal precision (W2 B4 + W5 B5)
ch7_extract_lpa_min_class_strict <- function(counts, total_n, printed_decimals = 3L) {
  if (is.null(counts) || !is.numeric(counts) || length(counts) == 0L ||
      anyNA(counts) || any(!is.finite(counts))) {
    stop("LPA_COUNTS_MISSING: Refusing missing/non-finite counts or silent fallback to proportions.")
  }
  total_n <- .ch7_assert_scalar_pos_int(total_n, "total_n")
  dec <- .ch7_assert_scalar_nonneg_int(printed_decimals, "printed_decimals")
  if (any(counts < 0)) stop("LPA_COUNTS_NEGATIVE: Negative class count detected.")
  tot <- sum(counts)
  if (!is.finite(tot) || tot <= 0) stop("LPA_COUNTS_NONPOSITIVE_TOTAL")
  tol <- length(counts) * 0.5 * (10 ^ (-dec)) + 1e-9
  if (abs(tot - total_n) > tol) {
    stop(sprintf("LPA_COUNTS_SUM_MISMATCH: sum=%.6f vs total_n=%d (printed precision bound=%.6f).",
                 tot, total_n, tol))
  }
  list(min_count = min(counts), min_prop = min(counts) / tot, total_count = tot, tol_used = tol)
}

# 4b. Joint pattern summary with identification guard, precision-scaled conservation, & marginal/flow checks (W2 B1+B4 + W5 B1+B5)
ch7_summarize_estimated_patterns <- function(df, K, T_waves, has_G, total_n = NULL,
                                             printed_decimals = 3L,
                                             structure_check = NULL,
                                             expected_marginals = NULL,
                                             archival_readback_only = FALSE) {
  K <- .ch7_assert_scalar_pos_int(K, "K")
  T_waves <- .ch7_assert_scalar_pos_int(T_waves, "T_waves")
  has_G <- .ch7_assert_scalar_lgl(has_G, "has_G")
  dec <- .ch7_assert_scalar_nonneg_int(printed_decimals, "printed_decimals")
  archival_readback_only <- .ch7_assert_scalar_lgl(archival_readback_only, "archival_readback_only")

  g_shares_interpretable <- TRUE
  if (has_G && T_waves == 2L && K == 4L) {
    if (is.null(structure_check) || !isTRUE(structure_check$interpretable_g_shares)) {
      if (!archival_readback_only) {
        stop("UNREVIEWED_T2_MSLTA_SUMMARY: Refusing G(2) group-share summary for T=2, K=4 without reviewed identification.")
      }
      g_shares_interpretable <- FALSE
    }
  }

  req_cols <- c(if (has_G) "G", paste0("C", seq_len(T_waves)), "count")
  miss <- setdiff(req_cols, names(df))
  if (length(miss) > 0L) stop("PATTERN_MISSING_COLS: ", paste(miss, collapse = ", "))
  if (!is.numeric(df$count) || anyNA(df$count) || any(!is.finite(df$count)) || any(df$count < 0)) {
    stop("PATTERN_INVALID_COUNT: Counts must be finite and non-negative.")
  }
  if (has_G) {
    if (!is.numeric(df$G) || anyNA(df$G) || any(abs(df$G - round(df$G)) > 1e-9) || !all(as.integer(round(df$G)) %in% c(1L, 2L))) {
      stop("PATTERN_INVALID_G_DOMAIN")
    }
  }
  for (t in seq_len(T_waves)) {
    vals <- df[[paste0("C", t)]]
    if (!is.numeric(vals) || anyNA(vals) || any(abs(vals - round(vals)) > 1e-9) || !all(as.integer(round(vals)) %in% seq_len(K))) {
      stop(sprintf("PATTERN_INVALID_CLASS_DOMAIN: C%d", t))
    }
  }
  key_cols <- c(if (has_G) "G", paste0("C", seq_len(T_waves)))
  keys <- do.call(paste, c(df[key_cols], sep = "-"))
  if (anyDuplicated(keys)) stop("PATTERN_DUPLICATE_KEY")
  expected_n <- (if (has_G) 2L else 1L) * (K ^ T_waves)
  if (length(keys) != expected_n) {
    stop(sprintf("PATTERN_INCOMPLETE_KEYSET: got=%d expected=%d", length(keys), expected_n))
  }
  tot <- sum(df$count)
  if (!is.finite(tot) || tot <= 0) stop("PATTERN_NONPOSITIVE_TOTAL")

  n_verified <- FALSE
  tol <- nrow(df) * 0.5 * (10 ^ (-dec)) + 1e-9
  if (!is.null(total_n)) {
    total_n <- .ch7_assert_scalar_pos_int(total_n, "total_n")
    if (abs(tot - total_n) > tol) {
      stop(sprintf("PATTERN_SUM_MISMATCH: sum=%.6f vs total_n=%d (printed precision bound=%.6f).",
                   tot, total_n, tol))
    }
    n_verified <- TRUE
  }

  changed_any <- rep(FALSE, nrow(df))
  period_transition_rates <- numeric(max(0L, T_waves - 1L))
  flow_max_err <- 0.0
  if (T_waves >= 2L) {
    for (t in seq_len(T_waves - 1L)) {
      c_from <- df[[paste0("C", t)]]
      c_to <- df[[paste0("C", t + 1L)]]
      step_chg <- c_from != c_to
      period_transition_rates[t] <- sum(df$count[step_chg]) / tot
      changed_any <- changed_any | step_chg
      # Verify flow conservation between period transitions and wave marginals
      for (k in seq_len(K)) {
        out_sum <- sum(df$count[c_from == k])
        stay_plus_out <- sum(df$count[c_from == k & c_to == k]) + sum(df$count[c_from == k & c_to != k])
        flow_max_err <- max(flow_max_err, abs(out_sum - stay_plus_out))
      }
    }
    names(period_transition_rates) <- paste0("T", seq_len(T_waves - 1L), "_to_T", seq_len(T_waves - 1L) + 1L)
  }

  wave_marginals <- lapply(seq_len(T_waves), function(t) {
    col <- df[[paste0("C", t)]]
    vapply(seq_len(K), function(k) sum(df$count[col == k]) / tot, numeric(1))
  })
  names(wave_marginals) <- paste0("T", seq_len(T_waves))

  marginal_check_status <- "UNCHECKED_NO_EXTERNAL_MARGINALS"
  if (!is.null(expected_marginals)) {
    if (!is.list(expected_marginals) || length(expected_marginals) != T_waves) {
      stop("PATTERN_MARGINALS_INVALID: expected_marginals must be a list of length T_waves.")
    }
    prop_tol <- tol / tot + 1e-6
    for (t in seq_len(T_waves)) {
      em <- expected_marginals[[t]]
      if (!is.numeric(em) || length(em) != K || anyNA(em) || any(!is.finite(em))) {
        stop(sprintf("PATTERN_MARGINALS_INVALID: Wave %d expected marginal malformed.", t))
      }
      if (max(abs(wave_marginals[[t]] - em)) > prop_tol) {
        stop(sprintf("PATTERN_MARGINAL_MISMATCH: Wave %d marginal exceeds tolerance %.6f.", t, prop_tol))
      }
    }
    marginal_check_status <- "VERIFIED"
  }

  res <- list(
    total_count = tot,
    n_verified_against_total_n = n_verified,
    n_check_status = if (n_verified) "VERIFIED" else "UNCHECKED_NO_INDEPENDENT_N",
    marginal_check_status = marginal_check_status,
    flow_conservation_max_abs_err = flow_max_err,
    n_patterns = nrow(df),
    wave_marginals = wave_marginals,
    period_transition_rates = period_transition_rates,
    ever_transition_rate = sum(df$count[changed_any]) / tot,
    g_shares_interpretable = if (has_G) g_shares_interpretable else NA
  )
  if (has_G) {
    if (g_shares_interpretable) {
      res$mover_group_share <- sum(df$count[df$G == 1L]) / tot
      res$stayer_group_share <- sum(df$count[df$G == 2L]) / tot
      stayer_tot <- sum(df$count[df$G == 2L])
      res$stayer_residual_transition_rate <- if (stayer_tot > 0) sum(df$count[df$G == 2L & changed_any]) / stayer_tot else NA_real_
    } else {
      res$mover_group_share <- NA_real_
      res$stayer_group_share <- NA_real_
      res$stayer_residual_transition_rate <- NA_real_
    }
  }
  res
}

# 5. Section-anchored Mplus diagnostics parser (W2 B3 + W5 B4)
ch7_parse_mplus_diagnostics <- function(out_lines) {
  inp_end <- grep("^\\s*INPUT READING TERMINATED NORMALLY\\s*$", out_lines)
  body <- if (length(inp_end) > 0L) out_lines[seq.int(inp_end[1L] + 1L, length(out_lines))] else out_lines

  normal_term <- any(grepl("^\\s*THE MODEL ESTIMATION TERMINATED NORMALLY\\s*$", body))
  ll_rep_yes <- any(grepl("^\\s*THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED\\.", body))
  ll_rep_no  <- any(grepl("^\\s*THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED\\.", body))
  ll_replication_status <- if (ll_rep_yes && ll_rep_no) {
    "CONFLICTING"
  } else if (ll_rep_yes) {
    "REPLICATED"
  } else if (ll_rep_no) {
    "NOT_REPLICATED"
  } else {
    "NOT_REPORTED"
  }

  extract_section_entropy <- function(lines, idx_vec) {
    if (length(idx_vec) == 0L) return(list(value = NA_real_, status = "MISSING_SECTION"))
    if (length(idx_vec) > 1L) return(list(value = NA_real_, status = "AMBIGUOUS_DUPLICATE_SECTION"))
    s <- idx_vec[1L] + 1L
    e <- min(length(lines), s + 15L)
    if (s <= e) {
      for (j in s:e) {
        ln <- lines[j]
        if (grepl("^\\s*Classification Quality for\\b", ln, ignore.case = TRUE) ||
            grepl("^\\s*[A-Z][A-Z ]{4,}\\s*$", ln)) break
        if (grepl("^\\s*Entropy\\s+[0-9\\.]+", ln)) {
          val <- suppressWarnings(as.numeric(sub("^\\s*Entropy\\s+([0-9\\.]+).*$", "\\1", ln)))
          if (is.finite(val)) return(list(value = val, status = "OK"))
          return(list(value = NA_real_, status = "UNPARSEABLE_VALUE"))
        }
      }
    }
    list(value = NA_real_, status = "ENTROPY_LINE_MISSING_IN_SECTION")
  }

  cq_idx <- grep("^\\s*CLASSIFICATION QUALITY\\s*$", body)
  g_idx  <- grep("^\\s*Classification Quality for\\s+G\\s*$", body, ignore.case = TRUE)
  ov_res <- extract_section_entropy(body, cq_idx)
  g_res  <- extract_section_entropy(body, g_idx)

  # Structured auto-fixed parameters parsing with blank-line tolerance & explicit parse status
  param_nos <- integer(0)
  raw_lines <- character(0)
  model_blocks <- character(0)
  fix_idx <- grep("^\\s*THE FOLLOWING PARAMETERS WERE FIXED", body, ignore.case = TRUE)
  if (length(fix_idx) > 0L) {
    for (i in fix_idx) {
      j <- i + 1L
      blanks <- 0L
      while (j <= length(body) && !nzchar(trimws(body[j])) && blanks < 2L) {
        j <- j + 1L; blanks <- blanks + 1L
      }
      while (j <= length(body)) {
        ln_t <- trimws(body[j])
        if (!nzchar(ln_t)) break
        m <- regexec("^Parameter\\s+([0-9]+)\\s*,\\s*(.*)$", ln_t, ignore.case = TRUE)
        toks <- regmatches(ln_t, m)[[1]]
        if (length(toks) == 3L) {
          pno <- as.integer(toks[2])
          desc <- toks[3]
          mb <- if (grepl("%[^%]+%", desc)) sub("^.*(%[^%]+%).*$", "\\1", desc) else "UNSPECIFIED"
          param_nos <- c(param_nos, pno)
          raw_lines <- c(raw_lines, ln_t)
          model_blocks <- c(model_blocks, mb)
        } else if (grepl("^[A-Z0-9 _-]+:$", ln_t) || grepl("^THE MODEL", ln_t)) {
          break
        }
        j <- j + 1L
      }
    }
  }
  auto_fixed_status <- if (length(fix_idx) == 0L) {
    "NONE_REPORTED"
  } else if (length(raw_lines) > 0L) {
    "PARSED"
  } else {
    "HEADER_FOUND_NO_ITEMS_PARSED"
  }
  auto_fixed_df <- data.frame(
    param_no = param_nos,
    model_block = model_blocks,
    raw_line = raw_lines,
    stringsAsFactors = FALSE
  )

  list(
    normal_terminated = normal_term,
    ll_replication_status = ll_replication_status,
    ll_replicated = identical(ll_replication_status, "REPLICATED"),
    overall_entropy = ov_res$value,
    overall_entropy_status = ov_res$status,
    g_entropy = g_res$value,
    g_entropy_status = g_res$status,
    auto_fixed_parse_status = auto_fixed_status,
    auto_fixed_params = raw_lines,
    auto_fixed_params_df = auto_fixed_df
  )
}

# 6. Strict MLR scaled chi-square difference test (W2 A2 + W5 B6)
ch7_mlr_scaled_chisq <- function(ll0, ll1, p0, p1, c0, c1) {
  ll0 <- .ch7_assert_scalar_finite_num(ll0, "ll0")
  ll1 <- .ch7_assert_scalar_finite_num(ll1, "ll1")
  p0 <- .ch7_assert_scalar_nonneg_int(p0, "p0")
  p1 <- .ch7_assert_scalar_nonneg_int(p1, "p1")
  c0 <- .ch7_assert_scalar_finite_num(c0, "c0")
  c1 <- .ch7_assert_scalar_finite_num(c1, "c1")

  if (c0 <= 0 || c1 <= 0) stop("MLR_TRD_NONPOSITIVE_SCALING: c0 and c1 must be strictly positive.")
  df <- p1 - p0
  if (df <= 0L) stop("MLR_TRD_NONPOSITIVE_DF: Nested alternative model must have strictly more free parameters (p1 > p0).")
  if (ll1 < ll0 - 1e-6) {
    stop("MLR_TRD_REVERSED_LL: Alternative model has lower log-likelihood than nested null (ll1 < ll0); verify nesting and local optima.")
  }
  cd <- (p0 * c0 - p1 * c1) / (p0 - p1)
  if (!is.finite(cd) || cd <= 0) {
    stop("MLR_TRD_INVALID_CD: Scaling correction factor cd must be strictly positive.")
  }
  trd <- max(0.0, -2.0 * (ll0 - ll1) / cd)
  pval <- stats::pchisq(trd, df = df, lower.tail = FALSE)
  list(df = df, cd = cd, trd = trd, p_value = pval, nesting_and_sample_verified_by_caller = FALSE)
}
