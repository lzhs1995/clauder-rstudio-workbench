#!/usr/bin/env Rscript
# Standalone, additive cross-survey LPA/LTA/MS-LTA guardrail & diagnostic helper module
# (2026-12-17 R3 — Public-safe, zero empirical values, zero local paths).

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

.ch7_parse_mplus_format_spec <- function(fmt) {
  if (!is.character(fmt) || length(fmt) != 1L || is.na(fmt) || !nzchar(trimws(fmt))) {
    stop("SAVEDATA_INVALID_FORMAT: Format must be a non-empty character string.")
  }
  fmt_up <- toupper(trimws(fmt))
  if (grepl("^I[0-9]+$", fmt_up)) {
    w <- as.integer(sub("^I([0-9]+)$", "\\1", fmt_up))
    if (is.na(w) || w < 1L) stop(sprintf("SAVEDATA_INVALID_FORMAT: Integer format '%s' must have width >= 1.", fmt))
    return(list(type = "I", width = w, decimals = 0L, normalized = fmt_up))
  }
  if (grepl("^F[0-9]+\\.[0-9]+$", fmt_up)) {
    m <- regexec("^F([0-9]+)\\.([0-9]+)$", fmt_up)
    toks <- regmatches(fmt_up, m)[[1]]
    w <- as.integer(toks[2]); d <- as.integer(toks[3])
    if (is.na(w) || is.na(d) || w < 1L || d < 0L || (d > 0L && w < d + 2L)) {
      stop(sprintf("SAVEDATA_INVALID_FORMAT: Real format '%s' has invalid width/decimal combination.", fmt))
    }
    return(list(type = "F", width = w, decimals = d, normalized = fmt_up))
  }
  stop(sprintf("SAVEDATA_UNSUPPORTED_FORMAT: Unsupported or malformed Mplus format '%s' (expected valid I<w> or F<w>.<d>).", fmt))
}

# 1. Strict structural identifiability guard (R2-B2 hardened: non-G never authorizes G; T=2 K!=4 requires review)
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

  if (!has_G) {
    status <- "STANDARD_NO_G"
    interpretable_g <- NA
  } else if (T_waves == 2L) {
    if (extra_constraints && identification_reviewed) {
      status <- "REVIEWED_CONSTRAINED_T2_G"
      interpretable_g <- TRUE
    } else {
      status <- "PENDING_MANUAL_IDENTIFICATION_REVIEW"
      interpretable_g <- FALSE
    }
  } else if (T_waves >= 3L) {
    status <- "IDENTIFIED_MULTI_WAVE_G"
    interpretable_g <- TRUE
  } else {
    status <- "INVALID_SINGLE_WAVE_G"
    interpretable_g <- FALSE
  }

  list(
    schema = "ch7_mslta_identifiability_check/v1",
    ok = TRUE,
    status = status,
    interpretable_g_shares = interpretable_g,
    T_waves = T_waves,
    K = K,
    has_G = has_G,
    extra_constraints_declared_by_caller = extra_constraints,
    identification_reviewed = identification_reviewed
  )
}

# 2. General profile-permutation logit remapping compatible with BOTH K x K and K x (K-1) shapes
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

# 3a. Parse Mplus SAVEDATA "Order and format of variables" layout (R2-B3: refuses unsupported formats instead of truncating!)
ch7_parse_savedata_layout <- function(out_lines) {
  hdr <- grep("^\\s*Order and format of variables\\s*$", out_lines, ignore.case = TRUE)
  if (length(hdr) == 0L) stop("SAVEDATA_LAYOUT_MISSING: 'Order and format of variables' block not found.")
  if (length(hdr) > 1L) stop("SAVEDATA_LAYOUT_AMBIGUOUS: Multiple 'Order and format of variables' blocks found.")

  names_v <- character(0)
  fmts_v <- character(0)
  j <- hdr[1L] + 1L
  while (j <= length(out_lines) && !nzchar(trimws(out_lines[j]))) j <- j + 1L
  while (j <= length(out_lines)) {
    ln <- trimws(out_lines[j])
    if (!nzchar(ln)) break
    # Stop cleanly ONLY at recognized full Mplus SAVEDATA footer / next-section headers
    # (never match bare variable prefixes like TECHIDX/TECHUSE/PLOTGRP/PLOTSIZE!)
    if (grepl("^(Save file|Save file format|Save file record length|Record length|Format statement|Number of records|THE MODEL|SAVEDATA INFORMATION|DIAGRAM INFORMATION|PLOT INFORMATION|TECHNICAL [0-9]+ OUTPUT)\\b", ln, ignore.case = TRUE)) {
      break
    }
    toks <- strsplit(ln, "\\s+")[[1]]
    if (length(toks) != 2L) {
      stop(sprintf("SAVEDATA_LAYOUT_MALFORMED_ROW: Cannot parse layout row '%s' without risking truncated column table.", ln))
    }
    var_nm <- toupper(toks[1])
    fmt_spec <- .ch7_parse_mplus_format_spec(toks[2])
    names_v <- c(names_v, var_nm)
    fmts_v <- c(fmts_v, fmt_spec$normalized)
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

# 3b. SAVEDATA 8-char truncation & full-name/layout/format binding policy (R2-B3 hardened)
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

  norm_full <- function(v) toupper(trimws(v))
  trunc8 <- function(v) substr(norm_full(v), 1L, 8L)

  p_full <- norm_full(printed_col_names)
  p_up <- trunc8(printed_col_names)
  k_full <- norm_full(key_cols)
  if (anyDuplicated(k_full)) {
    stop("SAVEDATA_KEYS_DUPLICATE_DECL: key_cols contains duplicate entries.")
  }
  k_t8 <- trunc8(k_full)
  if (anyDuplicated(k_t8)) {
    stop("SAVEDATA_KEY_DUPLICATE: Distinct key_cols collapse to the same 8-char Mplus prefix: ",
         paste(unique(k_t8[duplicated(k_t8)]), collapse = ", "))
  }

  # Validate col_formats strictly if supplied (rejects I0, F3.5, E12.4, wrong length)
  if (!is.null(col_formats)) {
    if (!is.character(col_formats) || length(col_formats) != length(printed_col_names)) {
      stop("SAVEDATA_FORMATS_INVALID: col_formats must be a character vector matching printed_col_names length.")
    }
    for (f in col_formats) .ch7_parse_mplus_format_spec(f)
  }

  o_full <- NULL
  if (!is.null(original_col_names)) {
    if (!is.character(original_col_names) || length(original_col_names) != length(printed_col_names) ||
        anyNA(original_col_names) || any(!nzchar(trimws(original_col_names)))) {
      stop("SAVEDATA_ORIG_INVALID: original_col_names must match length of printed_col_names.")
    }
    o_full <- norm_full(original_col_names)
    if (anyDuplicated(o_full)) {
      stop("SAVEDATA_ORIG_DUPLICATE: original_col_names contains duplicate full variable names.")
    }
    o_t8 <- trunc8(o_full)
    if (!identical(o_t8, p_up)) {
      stop("SAVEDATA_ORIG_PRINTED_MISMATCH: Truncated original_col_names do not match printed_col_names.")
    }
    # Require EVERY key_col to exist in full original_col_names (prevents LONGNAME1 matching LONGNAME2!)
    miss_orig <- setdiff(k_full, o_full)
    if (length(miss_orig) > 0L) {
      stop("SAVEDATA_KEY_ORIG_MISSING: Declared key_cols absent from original_col_names: ",
           paste(miss_orig, collapse = ", "))
    }
    o_dups <- unique(o_t8[duplicated(o_t8)])
    dup_key_orig <- intersect(k_t8, o_dups)
    if (length(dup_key_orig) > 0L) {
      stop("SAVEDATA_KEY_DUPLICATE: Critical column(s) collide after 8-char Mplus truncation: ",
           paste(dup_key_orig, collapse = ", "))
    }
  }

  missing_keys <- setdiff(k_t8, p_up)
  if (length(missing_keys) > 0L) {
    stop("SAVEDATA_KEY_MISSING: Required critical column(s) absent from SAVEDATA header: ",
         paste(missing_keys, collapse = ", "))
  }
  p_dups <- unique(p_up[duplicated(p_up)])
  dup_keys <- intersect(k_t8, p_dups)
  if (length(dup_keys) > 0L) {
    stop("SAVEDATA_KEY_DUPLICATE: Critical column(s) duplicated in printed SAVEDATA header: ",
         paste(dup_keys, collapse = ", "))
  }

  # Validate explicit positional_map binding printed names, full original names, AND refusing conflicting explicit long names
  pos_verified <- FALSE
  all_cols_disambiguated <- (length(p_dups) == 0L)
  full_names_verified <- !is.null(o_full) || all(nchar(k_full) <= 8L)
  resolved_positions <- setNames(match(k_t8, p_up), k_full)
  if (!is.null(positional_map)) {
    if (!is.numeric(positional_map) || is.null(names(positional_map)) ||
        anyNA(positional_map) || any(!is.finite(positional_map)) ||
        any(abs(positional_map - round(positional_map)) > 1e-9)) {
      stop("SAVEDATA_POSITIONAL_MAP_INVALID: positional_map must be a named integer vector of 1-based column indices.")
    }
    pm_full <- norm_full(names(positional_map))
    pm_t8 <- trunc8(pm_full)
    pm_idx <- as.integer(round(positional_map))
    if (any(pm_idx < 1L | pm_idx > length(p_up)) || anyDuplicated(pm_idx) || anyDuplicated(pm_full)) {
      stop("SAVEDATA_POSITIONAL_MAP_INVALID: Positions or names out of bounds or duplicated.")
    }
    # Match each key_col strictly: exact full name match OR 8-char printed name ONLY if positional_map did NOT specify a conflicting long name
    key_match_idx <- integer(length(k_full))
    for (ki in seq_along(k_full)) {
      exact_i <- match(k_full[ki], pm_full)
      if (!is.na(exact_i)) {
        key_match_idx[ki] <- exact_i
      } else {
        t8_hits <- which(pm_t8 == k_t8[ki])
        if (length(t8_hits) == 0L) {
          stop(sprintf("SAVEDATA_POSITIONAL_MAP_INVALID: positional_map missing critical key '%s'.", k_full[ki]))
        }
        if (length(t8_hits) > 1L) {
          stop(sprintf("SAVEDATA_POSITIONAL_MAP_AMBIGUOUS: Multiple positional_map entries share 8-char prefix '%s'.", k_t8[ki]))
        }
        pm_cand <- pm_full[t8_hits[1L]]
        # Refuse explicit conflicting long names (e.g., key 'LONGNAME1' vs positional_map 'LONGNAME2'!)
        if (!identical(pm_cand, k_t8[ki])) {
          stop(sprintf("SAVEDATA_POSITIONAL_MAP_NAME_CONFLICT: Key '%s' conflicts with explicit positional_map name '%s'.",
                       k_full[ki], pm_cand))
        }
        key_match_idx[ki] <- t8_hits[1L]
        if (nchar(k_full[ki]) > 8L) full_names_verified <- FALSE
      }
    }
    for (i in seq_along(pm_full)) {
      if (!identical(p_up[pm_idx[i]], pm_t8[i])) {
        stop(sprintf("SAVEDATA_POSITIONAL_MAP_MISMATCH: Position %d has printed '%s', expected '%s'.",
                     pm_idx[i], p_up[pm_idx[i]], pm_t8[i]))
      }
      if (!is.null(o_full) && !identical(o_full[pm_idx[i]], pm_full[i])) {
        stop(sprintf("SAVEDATA_POSITIONAL_MAP_ORIG_MISMATCH: Position %d has original '%s', expected '%s'.",
                     pm_idx[i], o_full[pm_idx[i]], pm_full[i]))
      }
    }
    resolved_positions <- setNames(pm_idx[key_match_idx], k_full)
    pos_verified <- TRUE
    if (length(pm_idx) == length(p_up) && !is.null(o_full) && !is.null(col_formats)) {
      all_cols_disambiguated <- TRUE
    }
  }

  if (length(p_dups) > 0L) {
    if (!allow_nonkey_positional) {
      stop("SAVEDATA_NONKEY_DUPLICATE: Duplicate column(s) rejected in strict default mode: ",
           paste(p_dups, collapse = ", "))
    }
    if (is.null(col_formats)) {
      stop("SAVEDATA_FORMATS_REQUIRED: col_formats must be supplied when allow_nonkey_positional=TRUE with duplicates.")
    }
    if (!pos_verified) {
      return(list(
        pass = FALSE,
        status = "PENDING_POSITIONAL_MAP_VERIFICATION",
        n_cols = length(p_up),
        nonkey_duplicates = p_dups,
        nonkey_disambiguated = FALSE,
        full_names_verified = full_names_verified,
        requires_positional_map = TRUE,
        resolved_positions = resolved_positions
      ))
    }
    return(list(
      pass = TRUE,
      status = if (all_cols_disambiguated) "PASS_FULL_LAYOUT_DISAMBIGUATED" else "PASS_KEYS_POSITIONALLY_BOUND_NONKEY_UNRESOLVED",
      n_cols = length(p_up),
      nonkey_duplicates = p_dups,
      nonkey_disambiguated = all_cols_disambiguated,
      full_names_verified = full_names_verified,
      requires_positional_map = TRUE,
      resolved_positions = resolved_positions
    ))
  }

  list(
    pass = TRUE,
    status = if (full_names_verified) "PASS_STRICT_UNIQUE" else "PASS_PRINTED_8CHAR_UNIQUE_FULL_NAMES_UNVERIFIED",
    n_cols = length(p_up),
    nonkey_duplicates = p_dups,
    nonkey_disambiguated = TRUE,
    full_names_verified = full_names_verified,
    requires_positional_map = FALSE,
    resolved_positions = resolved_positions
  )
}

# 3c. Dynamic proxy ID capacity + I<w>/F<w>.<d> format check + lossless write/readback verification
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

  fmt_spec <- NULL
  if (!is.null(savedata_format)) {
    fmt_spec <- .ch7_parse_mplus_format_spec(savedata_format)
    needed_chars <- nchar(as.character(n)) + (if (fmt_spec$decimals > 0L) (fmt_spec$decimals + 1L) else 0L)
    if (needed_chars > fmt_spec$width) {
      stop(sprintf("SAVEDATA_FORMAT_OVERFLOW: Max proxy ID %d requires %d chars under %s (width %d).",
                   n, needed_chars, savedata_format, fmt_spec$width))
    }
  }

  proxy <- seq_len(n)
  roundtrip_ok <- FALSE
  if (verify_roundtrip) {
    tf <- tempfile(fileext = ".dat")
    on.exit(unlink(tf), add = TRUE)
    if (is.null(fmt_spec) || fmt_spec$type == "I") {
      w_out <- if (is.null(fmt_spec)) max(w, nchar(as.character(n))) else fmt_spec$width
      lines_out <- sprintf(paste0("%", w_out, "d"), proxy)
      if (any(nchar(lines_out) > w_out)) stop("PROXY_ID_ROUNDTRIP_WIDTH_EXCEEDED")
    } else {
      lines_out <- sprintf(paste0("%", fmt_spec$width, ".", fmt_spec$decimals, "f"), as.numeric(proxy))
      if (any(nchar(lines_out) > fmt_spec$width)) stop("PROXY_ID_ROUNDTRIP_WIDTH_EXCEEDED")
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

# 4a. Strict LPA class-count conservation bound scaled to printed decimal precision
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

# 4b. Joint pattern summary (R2-B2 + R2-B4 hardened)
ch7_summarize_estimated_patterns <- function(df, K, T_waves, has_G, total_n = NULL,
                                             printed_decimals = 3L,
                                             structure_check = NULL,
                                             expected_marginals = NULL,
                                             expected_marginal_decimals = NULL,
                                             archival_readback_only = FALSE) {
  K <- .ch7_assert_scalar_pos_int(K, "K")
  T_waves <- .ch7_assert_scalar_pos_int(T_waves, "T_waves")
  has_G <- .ch7_assert_scalar_lgl(has_G, "has_G")
  dec <- .ch7_assert_scalar_nonneg_int(printed_decimals, "printed_decimals")
  archival_readback_only <- .ch7_assert_scalar_lgl(archival_readback_only, "archival_readback_only")
  if (!is.null(expected_marginal_decimals)) {
    expected_marginal_decimals <- .ch7_assert_scalar_nonneg_int(expected_marginal_decimals, "expected_marginal_decimals")
  }

  # R2-B4: Reject duplicate column names in df (prevents duplicate 'count' silent first-col pick!)
  if (!is.data.frame(df)) stop("PATTERN_INVALID_DF: df must be a data.frame.")
  if (anyDuplicated(names(df))) {
    stop("PATTERN_DUPLICATE_COLNAMES: df contains duplicate column names: ",
         paste(unique(names(df)[duplicated(names(df))]), collapse = ", "))
  }

  # R2-B2: Strict structure_check binding & archival_readback_only precedence
  g_shares_interpretable <- NA
  if (has_G) {
    if (archival_readback_only) {
      # Archival readback mode ALWAYS masks G shares to NA regardless of structure_check
      g_shares_interpretable <- FALSE
    } else if (T_waves == 2L) {
      req_sc <- c("schema", "ok", "T_waves", "K", "has_G", "status",
                  "interpretable_g_shares", "extra_constraints_declared_by_caller", "identification_reviewed")
      if (!is.list(structure_check) || !all(req_sc %in% names(structure_check)) ||
          !identical(structure_check$schema, "ch7_mslta_identifiability_check/v1") ||
          !isTRUE(structure_check$ok) ||
          !identical(structure_check$T_waves, T_waves) ||
          !identical(structure_check$K, K) ||
          !identical(structure_check$has_G, TRUE) ||
          !isTRUE(structure_check$extra_constraints_declared_by_caller) ||
          !isTRUE(structure_check$identification_reviewed) ||
          !identical(structure_check$status, "REVIEWED_CONSTRAINED_T2_G") ||
          !isTRUE(structure_check$interpretable_g_shares)) {
        stop(sprintf(
          "UNREVIEWED_OR_MISMATCHED_T2_MSLTA_SUMMARY: Refusing G(2) group-share summary for T=%d, K=%d without matching reviewed structure_check.",
          T_waves, K
        ))
      }
      g_shares_interpretable <- TRUE
    } else if (T_waves >= 3L) {
      if (!is.null(structure_check)) {
        if (!is.list(structure_check) || !identical(structure_check$schema, "ch7_mslta_identifiability_check/v1") ||
            !isTRUE(structure_check$ok) ||
            !identical(structure_check$T_waves, T_waves) || !identical(structure_check$K, K) ||
            !identical(structure_check$has_G, TRUE) || !isTRUE(structure_check$interpretable_g_shares)) {
          stop("MISMATCHED_STRUCTURE_CHECK: Supplied structure_check does not match T_waves/K/has_G.")
        }
      }
      g_shares_interpretable <- TRUE
    } else {
      stop("INVALID_SINGLE_WAVE_MSLTA: MS-LTA with G requires T_waves >= 2.")
    }
  } else if (!is.null(structure_check)) {
    if (!is.list(structure_check) || !identical(structure_check$schema, "ch7_mslta_identifiability_check/v1") ||
        !isTRUE(structure_check$ok) ||
        !identical(structure_check$T_waves, T_waves) || !identical(structure_check$K, K) ||
        !identical(structure_check$has_G, FALSE)) {
      stop("MISMATCHED_STRUCTURE_CHECK: Supplied structure_check does not match non-G T_waves/K.")
    }
  }

  req_cols <- c(if (has_G) "G", paste0("C", seq_len(T_waves)), "count")
  miss <- setdiff(req_cols, names(df))
  if (length(miss) > 0L) stop("PATTERN_MISSING_COLS: ", paste(miss, collapse = ", "))
  if (!is.numeric(df$count) || anyNA(df$count) || any(!is.finite(df$count)) || any(df$count < 0)) {
    stop("PATTERN_INVALID_COUNT: Counts must be finite and non-negative.")
  }

  # R2-B4: Strict exact integer validation (rejects 1 + 1e-10!) and canonical integer storage for ALL downstream sums
  work <- df[, req_cols, drop = FALSE]
  if (has_G) {
    gv <- work$G
    if (!is.numeric(gv) || anyNA(gv) || any(!is.finite(gv)) || any(gv != floor(gv)) || !all(as.integer(gv) %in% c(1L, 2L))) {
      stop("PATTERN_INVALID_G_DOMAIN: G must contain exact integer values in {1, 2}.")
    }
    work$G <- as.integer(gv)
  }
  for (t in seq_len(T_waves)) {
    cname <- paste0("C", t)
    vals <- work[[cname]]
    if (!is.numeric(vals) || anyNA(vals) || any(!is.finite(vals)) || any(vals != floor(vals)) || !all(as.integer(vals) %in% seq_len(K))) {
      stop(sprintf("PATTERN_INVALID_CLASS_DOMAIN: %s must contain exact integer classes in 1..%d.", cname, K))
    }
    work[[cname]] <- as.integer(vals)
  }

  key_cols <- c(if (has_G) "G", paste0("C", seq_len(T_waves)))
  keys <- do.call(paste, c(work[key_cols], sep = "-"))
  if (anyDuplicated(keys)) stop("PATTERN_DUPLICATE_KEY")
  expected_n <- (if (has_G) 2L else 1L) * (K ^ T_waves)
  if (length(keys) != expected_n) {
    stop(sprintf("PATTERN_INCOMPLETE_KEYSET: got=%d expected=%d", length(keys), expected_n))
  }
  tot <- sum(work$count)
  if (!is.finite(tot) || tot <= 0) stop("PATTERN_NONPOSITIVE_TOTAL")

  n_verified <- FALSE
  tol <- nrow(work) * 0.5 * (10 ^ (-dec)) + 1e-9
  if (!is.null(total_n)) {
    total_n <- .ch7_assert_scalar_pos_int(total_n, "total_n")
    if (abs(tot - total_n) > tol) {
      stop(sprintf("PATTERN_SUM_MISMATCH: sum=%.6f vs total_n=%d (printed precision bound=%.6f).",
                   tot, total_n, tol))
    }
    n_verified <- TRUE
  }

  wave_marginals <- lapply(seq_len(T_waves), function(t) {
    col <- work[[paste0("C", t)]]
    vapply(seq_len(K), function(k) sum(work$count[col == k]) / tot, numeric(1))
  })
  names(wave_marginals) <- paste0("T", seq_len(T_waves))

  changed_any <- rep(FALSE, nrow(work))
  period_transition_rates <- numeric(max(0L, T_waves - 1L))
  flow_max_err <- 0.0
  if (T_waves >= 2L) {
    for (t in seq_len(T_waves - 1L)) {
      c_from <- work[[paste0("C", t)]]
      c_to <- work[[paste0("C", t + 1L)]]
      step_chg <- c_from != c_to
      period_transition_rates[t] <- sum(work$count[step_chg]) / tot
      changed_any <- changed_any | step_chg
      # Full K x K transition matrix verifying BOTH outflow to all j=1..K AND inflow from all i=1..K
      tmat <- matrix(0.0, nrow = K, ncol = K)
      for (i in seq_len(K)) {
        for (j in seq_len(K)) {
          tmat[i, j] <- sum(work$count[c_from == i & c_to == j])
        }
      }
      out_marg <- vapply(seq_len(K), function(i) sum(work$count[c_from == i]), numeric(1))
      in_marg  <- vapply(seq_len(K), function(j) sum(work$count[c_to == j]), numeric(1))
      flow_max_err <- max(
        flow_max_err,
        abs(sum(tmat) - tot),
        max(abs(rowSums(tmat) - out_marg)),
        max(abs(colSums(tmat) - in_marg))
      )
    }
    names(period_transition_rates) <- paste0("T", seq_len(T_waves - 1L), "_to_T", seq_len(T_waves - 1L) + 1L)
  }

  marginal_check_status <- "UNCHECKED_NO_EXTERNAL_MARGINALS"
  if (!is.null(expected_marginals)) {
    if (!is.list(expected_marginals) || length(expected_marginals) != T_waves) {
      stop("PATTERN_MARGINALS_INVALID: expected_marginals must be a list of length T_waves.")
    }
    ext_dec_tol <- if (is.null(expected_marginal_decimals)) 0.0 else (0.5 * (10 ^ (-expected_marginal_decimals)))
    sum_tol <- (if (is.null(expected_marginal_decimals)) 1e-9 else K * ext_dec_tol + 1e-9)
    prop_tol <- (tol / tot) + ext_dec_tol + 1e-9
    for (t in seq_len(T_waves)) {
      em <- expected_marginals[[t]]
      if (!is.numeric(em) || length(em) != K || anyNA(em) || any(!is.finite(em))) {
        stop(sprintf("PATTERN_MARGINALS_INVALID: Wave %d expected marginal malformed.", t))
      }
      if (any(em < 0.0 | em > 1.0)) {
        stop(sprintf("PATTERN_MARGINALS_OUT_OF_RANGE: Wave %d expected marginal contains probability outside [0, 1].", t))
      }
      if (abs(sum(em) - 1.0) > sum_tol) {
        stop(sprintf("PATTERN_MARGINALS_SUM_INVALID: Wave %d expected marginal sum=%.8f violates sum-to-1 bound %.8f.", t, sum(em), sum_tol))
      }
      if (max(abs(wave_marginals[[t]] - em)) > prop_tol) {
        stop(sprintf("PATTERN_MARGINAL_MISMATCH: Wave %d marginal exceeds tolerance %.8f.", t, prop_tol))
      }
    }
    marginal_check_status <- if (is.null(expected_marginal_decimals)) "VERIFIED_EXACT" else sprintf("VERIFIED_PRINTED_%dDEC", expected_marginal_decimals)
  }

  res <- list(
    total_count = tot,
    n_verified_against_total_n = n_verified,
    n_check_status = if (n_verified) "VERIFIED" else "UNCHECKED_NO_INDEPENDENT_N",
    marginal_check_status = marginal_check_status,
    flow_conservation_max_abs_err = flow_max_err,
    n_patterns = nrow(work),
    wave_marginals = wave_marginals,
    period_transition_rates = period_transition_rates,
    ever_transition_rate = sum(work$count[changed_any]) / tot,
    g_shares_interpretable = g_shares_interpretable
  )
  if (has_G) {
    if (isTRUE(g_shares_interpretable)) {
      res$mover_group_share <- sum(work$count[work$G == 1L]) / tot
      res$stayer_group_share <- sum(work$count[work$G == 2L]) / tot
      stayer_tot <- sum(work$count[work$G == 2L])
      res$stayer_residual_transition_rate <- if (stayer_tot > 0) sum(work$count[work$G == 2L & changed_any]) / stayer_tot else NA_real_
    } else {
      res$mover_group_share <- NA_real_
      res$stayer_group_share <- NA_real_
      res$stayer_residual_transition_rate <- NA_real_
    }
  }
  res
}

# 5. Section-anchored Mplus diagnostics parser (R3-B2 hardened: INPUT INSTRUCTIONS delimitation via INPUT READING / SUMMARY OF ANALYSIS)
ch7_parse_mplus_diagnostics <- function(out_lines) {
  in_echo <- grep("^\\s*INPUT INSTRUCTIONS\\s*$", out_lines)
  anchors <- grep("^\\s*(INPUT READING TERMINATED NORMALLY|SUMMARY OF ANALYSIS)\\s*$", out_lines)

  if (length(in_echo) > 0L) {
    after_anchors <- anchors[anchors > in_echo[1L]]
    if (length(after_anchors) == 0L) {
      return(list(
        body_located = FALSE,
        body_parse_mode = "UNLOCATED_INPUT_ECHO_ONLY",
        normal_terminated = FALSE,
        ll_replication_status = "UNLOCATED_BODY",
        ll_replicated = FALSE,
        overall_entropy = NA_real_,
        overall_entropy_status = "UNLOCATED_BODY",
        g_entropy = NA_real_,
        g_entropy_status = "UNLOCATED_BODY",
        auto_fixed_parse_status = "UNLOCATED_BODY",
        auto_fixed_params = character(0),
        auto_fixed_params_df = data.frame(
          param_no = integer(0), model_block = character(0), raw_line = character(0),
          stringsAsFactors = FALSE
        )
      ))
    }
    body <- out_lines[seq.int(after_anchors[1L] + 1L, length(out_lines))]
    body_located <- TRUE
    body_parse_mode <- "DELIMITED_AFTER_INPUT_ECHO"
  } else if (length(anchors) > 0L) {
    body <- out_lines[seq.int(anchors[1L] + 1L, length(out_lines))]
    body_located <- TRUE
    body_parse_mode <- "DELIMITED_FRAGMENT_AFTER_ANCHOR"
  } else {
    body <- out_lines
    body_located <- TRUE
    body_parse_mode <- "BODY_FRAGMENT_ASSUMED_NO_INPUT_ECHO"
  }

  normal_term <- any(grepl("^\\s*THE MODEL ESTIMATION TERMINATED NORMALLY\\s*$", body))
  # Match BOTH standalone lines and native Mplus 'WARNING:  ...' / '*** WARNING' prefixed lines strictly in body
  ll_rep_yes <- any(grepl("^\\s*(?:(?:WARNING:|\\*\\*\\*\\s*WARNING:?)\\s*)?THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED\\.", body))
  ll_rep_no  <- any(grepl("^\\s*(?:(?:WARNING:|\\*\\*\\*\\s*WARNING:?)\\s*)?THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED\\.", body))
  ll_replication_status <- if (ll_rep_yes && ll_rep_no) {
    "CONFLICTING"
  } else if (ll_rep_no) {
    "NOT_REPLICATED"
  } else if (ll_rep_yes) {
    "REPLICATED"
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
        if (grepl("^\\s*Entropy\\s+", ln)) {
          rest <- trimws(sub("^\\s*Entropy\\s+", "", ln))
          # Must be a single strict numeric token on the line (rejects '0.84oops'!)
          if (!grepl("^[+-]?[0-9]+(?:\\.[0-9]+)?$", rest)) {
            return(list(value = NA_real_, status = "UNPARSEABLE_VALUE"))
          }
          val <- suppressWarnings(as.numeric(rest))
          if (!is.finite(val)) return(list(value = NA_real_, status = "UNPARSEABLE_VALUE"))
          if (val < 0.0 || val > 1.0) return(list(value = NA_real_, status = "OUT_OF_RANGE"))
          return(list(value = val, status = "OK"))
        }
      }
    }
    list(value = NA_real_, status = "ENTROPY_LINE_MISSING_IN_SECTION")
  }

  cq_idx <- grep("^\\s*CLASSIFICATION QUALITY\\s*$", body)
  g_idx  <- grep("^\\s*Classification Quality for\\s+G\\s*$", body, ignore.case = TRUE)
  ov_res <- extract_section_entropy(body, cq_idx)
  g_res  <- extract_section_entropy(body, g_idx)

  # Match BOTH standalone 'THE FOLLOWING PARAMETERS WERE FIXED:' AND native Mplus 'VARIABLES.  THE FOLLOWING PARAMETERS WERE FIXED:'
  param_nos <- integer(0)
  raw_lines <- character(0)
  model_blocks <- character(0)
  fix_idx <- grep("(?:^|\\.)\\s*THE FOLLOWING PARAMETERS WERE FIXED\\b", body, ignore.case = TRUE)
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
    body_located = body_located,
    body_parse_mode = body_parse_mode,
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

# 6. Strict MLR scaled chi-square difference test (allows 1e-6 numerical rounding tolerance at ll1 == ll0 boundary)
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
    stop("MLR_TRD_REVERSED_LL: Alternative model has lower log-likelihood than nested null (ll1 < ll0 - 1e-6); verify nesting and local optima.")
  }
  cd <- (p0 * c0 - p1 * c1) / (p0 - p1)
  if (!is.finite(cd) || cd <= 0) {
    stop("MLR_TRD_INVALID_CD: Scaling correction factor cd must be strictly positive.")
  }
  trd <- max(0.0, -2.0 * (ll0 - ll1) / cd)
  pval <- stats::pchisq(trd, df = df, lower.tail = FALSE)
  list(df = df, cd = cd, trd = trd, p_value = pval, nesting_and_sample_verified_by_caller = FALSE)
}
