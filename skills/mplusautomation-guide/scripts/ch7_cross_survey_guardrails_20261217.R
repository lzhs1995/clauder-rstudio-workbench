#!/usr/bin/env Rscript
# Standalone, additive cross-survey LPA/LTA/MS-LTA guardrail & diagnostic helper module
# (2026-12-17, designed for zero-conflict PR alongside in-flight PR #137; public-safe, zero empirical values).

ch7_check_mslta_t2_identifiability <- function(T_waves, K, has_G = TRUE, extra_constraints = FALSE) {
  T_waves <- as.integer(T_waves)
  K <- as.integer(K)
  if (isTRUE(has_G) && T_waves == 2L && K == 4L && !isTRUE(extra_constraints)) {
    stop(paste0(
      "UNDERIDENTIFIED_T2_MSLTA: Unconstrained T=2, K=4, G=2 MS-LTA with fixed classification errors, ",
      "free G-specific initial class distributions, and fixed stayer transitions has 19 free parameters ",
      "versus 15 independent cell probabilities. Refuse Stayer/Mover share interpretation; ",
      "use standard 15-parameter two-wave 3-Step LTA instead."
    ))
  }
  list(ok = TRUE, T_waves = T_waves, K = K, has_G = isTRUE(has_G), extra_constraints = isTRUE(extra_constraints))
}

ch7_remap_step1_logits_general <- function(L_mat, perm) {
  L_mat <- as.matrix(L_mat)
  K <- nrow(L_mat)
  if (ncol(L_mat) != K) stop("L_mat must be square K x K.")
  perm <- as.integer(perm)
  if (length(perm) != K || !setequal(perm, seq_len(K))) {
    stop("perm must be a valid permutation of 1..K.")
  }
  out <- matrix(0, nrow = K, ncol = K)
  for (k in seq_len(K)) {
    for (j in seq_len(K)) {
      out[k, j] <- L_mat[perm[k], perm[j]] - L_mat[perm[k], perm[K]]
    }
  }
  out
}

ch7_check_savedata_header_policy <- function(col_names, key_cols = c("ID", "MLCC1"), allow_nonkey_positional = TRUE) {
  if (length(col_names) == 0L || any(!nzchar(trimws(col_names)))) {
    stop("SAVEDATA header contains empty column names.")
  }
  up <- toupper(trimws(col_names))
  dups <- unique(up[duplicated(up)])
  key_up <- toupper(trimws(key_cols))
  dup_keys <- intersect(key_up, dups)
  if (length(dup_keys) > 0L) {
    stop("SAVEDATA_KEY_DUPLICATE: Critical column(s) collided after 8-char truncation: ",
         paste(dup_keys, collapse = ", "))
  }
  if (!isTRUE(allow_nonkey_positional) && length(dups) > 0L) {
    stop("SAVEDATA_NONKEY_DUPLICATE: Duplicate column(s) rejected in strict mode: ",
         paste(dups, collapse = ", "))
  }
  list(
    pass = TRUE,
    n_cols = length(up),
    nonkey_duplicates = dups,
    requires_positional_map = length(dups) > 0L
  )
}

ch7_check_proxy_id_capacity <- function(source_ids, max_integer_width = 7L) {
  src <- as.character(source_ids)
  if (length(src) == 0L || anyNA(src) || any(!nzchar(src))) {
    stop("PROXY_ID_INVALID: Empty or NA source IDs detected.")
  }
  if (anyDuplicated(src)) {
    stop("PROXY_ID_DUPLICATE: Source IDs must be unique 1:1.")
  }
  n <- length(src)
  cap <- as.integer(10 ^ as.integer(max_integer_width) - 1L)
  if (n > cap) {
    stop(sprintf("PROXY_ID_OVERFLOW: Analytic N=%d exceeds %d-digit integer proxy capacity (%d).",
                 n, as.integer(max_integer_width), cap))
  }
  proxy <- seq_len(n)
  # Verify lossless round-trip formatting at fixed decimal width
  formatted <- formatC(proxy, format = "f", digits = 0)
  parsed <- as.integer(formatted)
  if (!identical(parsed, proxy)) {
    stop("PROXY_ID_ROUNDTRIP_FAIL: Lossy integer round-trip detected.")
  }
  list(
    pass = TRUE,
    n = n,
    required_digits = nchar(as.character(n)),
    max_integer_width = as.integer(max_integer_width),
    crosswalk = data.frame(proxy_id = proxy, source_id = src, stringsAsFactors = FALSE)
  )
}

ch7_verify_byte_exact <- function(path_a, path_b) {
  if (!file.exists(path_a) || !file.exists(path_b)) {
    stop("BYTE_EXACT_MISSING: Both files must exist.")
  }
  raw_a <- readBin(path_a, what = "raw", n = file.info(path_a)$size)
  raw_b <- readBin(path_b, what = "raw", n = file.info(path_b)$size)
  list(
    byte_exact = identical(raw_a, raw_b),
    bytes_a = length(raw_a),
    bytes_b = length(raw_b)
  )
}

ch7_extract_lpa_min_class_strict <- function(counts, total_n) {
  if (is.null(counts) || length(counts) == 0L || anyNA(counts)) {
    stop("LPA_COUNTS_MISSING: Refusing silent fallback to 5-decimal printed proportions.")
  }
  if (any(counts < 0)) stop("LPA_COUNTS_NEGATIVE: Negative class count detected.")
  if (abs(sum(counts) - total_n) > 0.5) {
    stop(sprintf("LPA_COUNTS_SUM_MISMATCH: sum=%.4f vs total_n=%d.", sum(counts), total_n))
  }
  list(min_count = min(counts), min_prop = min(counts) / sum(counts), total_count = sum(counts))
}

ch7_summarize_estimated_patterns <- function(df, K, T_waves, has_G = TRUE, total_n = NULL) {
  K <- as.integer(K)
  T_waves <- as.integer(T_waves)
  req_cols <- c(if (isTRUE(has_G)) "G", paste0("C", seq_len(T_waves)), "count")
  miss <- setdiff(req_cols, names(df))
  if (length(miss) > 0L) stop("PATTERN_MISSING_COLS: ", paste(miss, collapse = ", "))
  if (anyNA(df$count) || any(df$count < 0)) stop("PATTERN_NEGATIVE_OR_NA_COUNT")
  if (isTRUE(has_G) && !all(df$G %in% c(1L, 2L))) stop("PATTERN_INVALID_G_DOMAIN")
  for (t in seq_len(T_waves)) {
    vals <- df[[paste0("C", t)]]
    if (!all(vals %in% seq_len(K))) stop(sprintf("PATTERN_INVALID_CLASS_DOMAIN: C%d", t))
  }
  key_cols <- c(if (isTRUE(has_G)) "G", paste0("C", seq_len(T_waves)))
  keys <- do.call(paste, c(df[key_cols], sep = "-"))
  if (anyDuplicated(keys)) stop("PATTERN_DUPLICATE_KEY")
  expected_n <- (if (isTRUE(has_G)) 2L else 1L) * (K ^ T_waves)
  if (length(keys) != expected_n) {
    stop(sprintf("PATTERN_INCOMPLETE_KEYSET: got=%d expected=%d", length(keys), expected_n))
  }
  tot <- sum(df$count)
  if (!is.null(total_n) && abs(tot - total_n) > 0.5) {
    stop(sprintf("PATTERN_SUM_MISMATCH: sum=%.4f expected=%d", tot, total_n))
  }
  if (tot <= 0) stop("PATTERN_ZERO_TOTAL")

  changed_any <- rep(FALSE, nrow(df))
  period_transition_rates <- numeric(max(0L, T_waves - 1L))
  if (T_waves >= 2L) {
    for (t in seq_len(T_waves - 1L)) {
      step_chg <- df[[paste0("C", t)]] != df[[paste0("C", t + 1L)]]
      period_transition_rates[t] <- sum(df$count[step_chg]) / tot
      changed_any <- changed_any | step_chg
    }
    names(period_transition_rates) <- paste0("T", seq_len(T_waves - 1L), "_to_T", seq_len(T_waves - 1L) + 1L)
  }

  wave_marginals <- lapply(seq_len(T_waves), function(t) {
    col <- df[[paste0("C", t)]]
    vapply(seq_len(K), function(k) sum(df$count[col == k]) / tot, numeric(1))
  })
  names(wave_marginals) <- paste0("T", seq_len(T_waves))

  res <- list(
    total_count = tot,
    n_patterns = nrow(df),
    wave_marginals = wave_marginals,
    period_transition_rates = period_transition_rates,
    ever_transition_rate = sum(df$count[changed_any]) / tot
  )
  if (isTRUE(has_G)) {
    res$mover_group_share <- sum(df$count[df$G == 1L]) / tot
    res$stayer_group_share <- sum(df$count[df$G == 2L]) / tot
    stayer_tot <- sum(df$count[df$G == 2L])
    res$stayer_residual_transition_rate <- if (stayer_tot > 0) sum(df$count[df$G == 2L & changed_any]) / stayer_tot else NA_real_
  }
  res
}

ch7_parse_mplus_diagnostics <- function(out_lines) {
  normal_term <- any(grepl("THE MODEL ESTIMATION TERMINATED NORMALLY", out_lines, fixed = TRUE))
  ll_rep <- any(grepl("THE BEST LOGLIKELIHOOD VALUE HAS BEEN REPLICATED", out_lines, fixed = TRUE))
  ll_not_rep <- any(grepl("THE BEST LOGLIKELIHOOD VALUE WAS NOT REPLICATED", out_lines, fixed = TRUE))
  ent_idx <- grep("^\\s*Entropy\\s+[0-9\\.]+", out_lines)
  ent_vals <- as.numeric(sub("^\\s*Entropy\\s+([0-9\\.]+).*$", "\\1", out_lines[ent_idx]))
  has_g <- any(grepl("\\bG\\s*\\(\\s*2\\s*\\)|Latent Class Variable\\s+G\\b|C1\\s+ON\\s+G", out_lines, ignore.case = TRUE))

  fixed_params <- character(0)
  fix_idx <- grep("THE FOLLOWING PARAMETERS WERE FIXED", out_lines, ignore.case = TRUE)
  if (length(fix_idx) > 0L) {
    for (i in fix_idx) {
      j <- i + 1L
      while (j <= length(out_lines) && nzchar(trimws(out_lines[j]))) {
        fixed_params <- c(fixed_params, trimws(out_lines[j]))
        j <- j + 1L
      }
    }
  }

  list(
    normal_terminated = normal_term,
    ll_replicated = ll_rep && !ll_not_rep,
    overall_entropy = if (length(ent_vals) >= 1L) ent_vals[1L] else NA_real_,
    g_entropy = if (has_g && length(ent_vals) >= 2L) ent_vals[2L] else NA_real_,
    auto_fixed_params = fixed_params
  )
}

ch7_mlr_scaled_chisq <- function(ll0, ll1, p0, p1, c0, c1) {
  df <- as.integer(p1 - p0)
  if (df <= 0L) stop("MLR_TRD_NONPOSITIVE_DF: Nested alternative model must have strictly more free parameters.")
  cd <- (p0 * c0 - p1 * c1) / (p0 - p1)
  if (!is.finite(cd) || cd <= 0) {
    stop("MLR_TRD_INVALID_CD: Scaling correction factor cd must be strictly positive.")
  }
  trd <- -2 * (ll0 - ll1) / cd
  pval <- stats::pchisq(trd, df = df, lower.tail = FALSE)
  list(df = df, cd = cd, trd = trd, p_value = pval)
}
