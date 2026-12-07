# Small helper functions used across the app.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

num_or_na <- function(x) {
  v <- suppressWarnings(as.numeric(x))
  if (length(v) == 0) NA_real_ else v[1]
}

# ---- data ------------------------------------------------------------------

# Path of a template file: the app's templates/ folder (the working directory
# when the app runs), else the installed copy
template_path <- function(f) {
  p <- c(file.path("templates", f), system.file("app", "templates", f, package = "JABBA3App"))
  p <- p[nzchar(p) & file.exists(p)]
  if (length(p)) p[1] else stop("Template not found: ", f)
}

# Example data: Atlantic bigeye tuna (ICCAT), shipped with JABBA3, as a long table
# with one record per row: year, type (Catch or Index), series, value, se.
example_long <- function() {
  e <- new.env()
  utils::data("iccat", package = "JABBA3", envir = e)
  bet <- e$iccat$bet
  wide_to_long(bet$catch, bet$cpue, bet$se)
}

# JABBA-style data frames (catch, cpue, se) -> long table
wide_to_long <- function(catch, cpue, se = NULL) {
  out <- list()
  for (nm in names(catch)[-1]) {
    v <- catch[[nm]]
    ok <- is.finite(v)
    out[[length(out) + 1]] <- data.frame(year = catch$year[ok], type = "Catch",
      series = if (ncol(catch) == 2) "Total catch" else nm, value = v[ok], se = NA_real_,
      stringsAsFactors = FALSE)
  }
  inames <- names(cpue)[-1]
  for (j in seq_along(inames)) {
    v <- cpue[[inames[j]]]
    s <- if (!is.null(se) && ncol(se) >= j + 1) se[[j + 1]][match(cpue$year, se$year)] else rep(NA_real_, length(v))
    ok <- is.finite(v)
    out[[length(out) + 1]] <- data.frame(year = cpue$year[ok], type = "Index", series = inames[j],
      value = v[ok], se = s[ok], stringsAsFactors = FALSE)
  }
  do.call(rbind, out)
}

# Read an uploaded data csv and return list(ok, df, msg).
# The file needs: year, type (Catch or Index), series, value, and optionally se.
read_upload <- function(path) {
  df <- tryCatch(utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE),
                 error = function(e) NULL)
  if (is.null(df) || nrow(df) == 0)
    return(list(ok = FALSE, msg = "The file could not be read as a csv table."))
  names(df) <- tolower(trimws(names(df)))
  pick <- function(cands) { hit <- intersect(cands, names(df)); if (length(hit)) hit[1] else NA }
  cy <- pick(c("year", "yr"))
  ct <- pick(c("type", "data_type", "datatype"))
  cs <- pick(c("series", "name", "fleet", "index", "gear"))
  cv <- pick(c("value", "obs", "observation", "data"))
  ce <- pick(c("se", "log.se", "log_se", "cv"))
  miss <- c(year = cy, type = ct, series = cs, value = cv)
  if (anyNA(miss))
    return(list(ok = FALSE, msg = paste0("Column not found: ", paste(names(miss)[is.na(miss)], collapse = ", "),
      ". The file needs the columns year, type, series, value, and se (se may be blank).")))
  out <- data.frame(year = suppressWarnings(as.numeric(df[[cy]])),
                    type = tools::toTitleCase(tolower(trimws(as.character(df[[ct]])))),
                    series = trimws(as.character(df[[cs]])),
                    value = suppressWarnings(as.numeric(df[[cv]])),
                    se = if (is.na(ce)) NA_real_ else suppressWarnings(as.numeric(df[[ce]])),
                    stringsAsFactors = FALSE)
  if (anyNA(out$year))
    return(list(ok = FALSE, msg = "Some years are blank or not numbers."))
  if (!all(out$type %in% c("Catch", "Index")))
    return(list(ok = FALSE, msg = "The type column must say Catch or Index in every row."))
  out <- out[is.finite(out$value), ]
  if (!any(out$type == "Catch"))
    return(list(ok = FALSE, msg = "The file has no catch rows (type = Catch)."))
  if (!any(out$type == "Index"))
    return(list(ok = FALSE, msg = "The file has no index rows (type = Index). This version of the app needs at least one abundance index."))
  if (any(out$value[out$type == "Catch"] < 0) || any(out$value[out$type == "Index"] <= 0))
    return(list(ok = FALSE, msg = "Catch cannot be negative, and index values must be above zero."))
  if (anyDuplicated(out[, c("year", "type", "series")]))
    return(list(ok = FALSE, msg = "Some series have more than one row for the same year."))
  list(ok = TRUE, df = out)
}

# ---- standard JABBA3 input: separate catch, cpue and se files ------------------

# Read one wide csv (year, then one column per series), as passed to jb3_data(). Returns list(ok, df, msg).
read_wide <- function(path, what = "file") {
  df <- tryCatch(utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE, na.strings = c("NA", "", "-", ".")),
                 error = function(e) NULL)
  if (is.null(df) || nrow(df) == 0 || ncol(df) < 2)
    return(list(ok = FALSE, msg = paste0("The ", what, " file could not be read: it needs a year column and at least one data column.")))
  low <- tolower(trimws(names(df)))
  yc <- match(TRUE, low %in% c("year", "yr", "years"), nomatch = 1)
  out <- data.frame(year = suppressWarnings(as.numeric(df[[yc]])))
  for (nm in names(df)[-yc]) out[[trimws(nm)]] <- suppressWarnings(as.numeric(df[[nm]]))
  if (anyNA(out$year)) return(list(ok = FALSE, msg = paste0("The ", what, " file has blank or non-numeric years.")))
  if (anyDuplicated(out$year)) return(list(ok = FALSE, msg = paste0("The ", what, " file has the same year more than once.")))
  keep <- vapply(out[-1], function(v) any(is.finite(v)), logical(1))
  out <- out[, c(TRUE, keep), drop = FALSE]
  if (ncol(out) < 2) return(list(ok = FALSE, msg = paste0("The ", what, " file has no numeric data columns.")))
  list(ok = TRUE, df = out[order(out$year), , drop = FALSE])
}

# Which se column belongs to each index: by name (ignoring case and punctuation), else by position when the
# two files have the same number of columns. Returns a named character vector (index -> se column or "").
match_se <- function(cpue, se) {
  inames <- names(cpue)[-1]
  out <- stats::setNames(rep("", length(inames)), inames)
  if (is.null(se)) return(out)
  snames <- names(se)[-1]
  norm <- function(x) gsub("[^a-z0-9]", "", tolower(x))
  hit <- match(norm(inames), norm(snames))
  out[!is.na(hit)] <- snames[hit[!is.na(hit)]]
  if (all(out == "") && length(snames) == length(inames)) out[] <- snames
  out
}

# Catch columns ticked by default: all, except a total column when there are fleet columns too
default_catch_cols <- function(cc) {
  tot <- grepl("^(total|sum|all)$", tolower(cc))
  if (length(cc) > 1 && any(tot) && !all(tot)) cc[!tot] else cc
}

# Catch, cpue and se data frames -> long table, with the chosen catch columns (summed by jb3_data()) and
# the se column mapped to each index ("" = none)
files_to_long <- function(catch, cpue, se = NULL, catch_cols = names(catch)[-1], se_map = match_se(cpue, se)) {
  catch_cols <- intersect(catch_cols, names(catch)[-1])
  if (!length(catch_cols)) stop("Select at least one catch column.", call. = FALSE)
  sea <- data.frame(year = cpue$year)
  for (nm in names(cpue)[-1]) {
    sc <- se_map[[nm]] %||% ""
    sea[[nm]] <- if (!is.null(se) && nzchar(sc) && sc %in% names(se)) se[[sc]][match(cpue$year, se$year)] else NA_real_
  }
  wide_to_long(catch[, c("year", catch_cols), drop = FALSE], cpue, sea)
}

# Check a long table before use: list(ok, msg)
check_long <- function(out) {
  if (!any(out$type == "Catch")) return(list(ok = FALSE, msg = "No catch data."))
  if (!any(out$type == "Index")) return(list(ok = FALSE, msg = "No index data. This version of the app needs at least one abundance index."))
  if (any(out$value[out$type == "Catch"] < 0) || any(out$value[out$type == "Index"] <= 0))
    return(list(ok = FALSE, msg = "Catch cannot be negative, and index values must be above zero."))
  list(ok = TRUE)
}

# ---- data selection: catch years, indices, removed points ----------------------

# Parse removals typed as "SA.WC: 2024; NAM: 2004, 2017; 1990-1992": a year (or range) without a name applies to
# every index. Returns data.frame(series, year), series "*" = all indices.
parse_exclusions <- function(txt, inames) {
  txt <- trimws(txt %||% "")
  empty <- data.frame(series = character(0), year = numeric(0), stringsAsFactors = FALSE)
  if (!nzchar(txt)) return(list(ok = TRUE, df = empty))
  yrs <- function(s) {
    v <- unlist(lapply(strsplit(trimws(s), "[, ]+")[[1]], function(p) {
      if (!nzchar(p)) return(NULL)
      if (grepl("^[0-9]{4}\\s*-\\s*[0-9]{4}$", p)) { b <- as.numeric(strsplit(p, "-")[[1]]); return(seq(b[1], b[2])) }
      suppressWarnings(as.numeric(p)) }))
    v
  }
  bad <- character(0); out <- list()
  for (part in strsplit(txt, ";")[[1]]) {
    part <- trimws(part); if (!nzchar(part)) next
    if (grepl(":", part)) {
      nm <- trimws(sub(":.*$", "", part)); y <- yrs(sub("^[^:]*:", "", part))
      if (!nm %in% inames) { bad <- c(bad, paste0("unknown index '", nm, "'")); next }
    } else { nm <- "*"; y <- yrs(part) }
    if (!length(y) || anyNA(y)) { bad <- c(bad, paste0("cannot read '", part, "'")); next }
    out[[length(out) + 1]] <- data.frame(series = nm, year = y, stringsAsFactors = FALSE)
  }
  df <- if (length(out)) unique(do.call(rbind, out)) else empty
  list(ok = !length(bad), df = df, msg = if (length(bad)) paste0("Removals: ", paste(bad, collapse = "; "),
    ". Use e.g. 'SA.WC: 2024; 2004, 2017'.") else NULL)
}

# Apply the selection to the full long table. Returns list(df = rows used, dropped = rows left out with a reason).
apply_selection <- function(long, years = NULL, indices = NULL, excl = NULL) {
  why <- rep(NA_character_, nrow(long))
  if (length(years) == 2) why[is.na(why) & (long$year < years[1] | long$year > years[2])] <- "outside catch years"
  isI <- long$type == "Index"
  if (!is.null(indices)) why[is.na(why) & isI & !(long$series %in% indices)] <- "index not selected"
  if (!is.null(excl) && nrow(excl)) {
    hit <- isI & (paste(long$series, long$year) %in% paste(excl$series, excl$year) | long$year %in% excl$year[excl$series == "*"])
    why[is.na(why) & hit] <- "removed"
  }
  dropped <- long[!is.na(why), , drop = FALSE]; dropped$reason <- why[!is.na(why)]
  list(df = long[is.na(why), , drop = FALSE], dropped = dropped)
}

# Long table -> one column per series (year first), as JABBA3 expects
long_pivot <- function(df, col = "value") {
  yrs <- sort(unique(df$year))
  ser <- unique(df$series)
  out <- data.frame(year = yrs)
  for (s in ser) {
    d <- df[df$series == s, ]
    out[[s]] <- d[[col]][match(yrs, d$year)]
  }
  out
}

# Long table -> list(catch, cpue, se) data frames for jb3_data()
long_to_jb3 <- function(df) {
  cdf <- df[df$type == "Catch", ]
  idf <- df[df$type == "Index", ]
  catch <- long_pivot(cdf)
  cpue <- long_pivot(idf)
  se <- if (any(is.finite(idf$se))) long_pivot(idf, "se") else NULL
  list(catch = catch, cpue = cpue, se = se)
}

# Catch preview: year and one column per catch series (with the total if more than one)
preview_catch <- function(df) {
  w <- long_pivot(df[df$type == "Catch", ])
  if (ncol(w) > 2) w$Total <- rowSums(w[-1], na.rm = TRUE)
  for (j in names(w)[-1]) w[[j]] <- format(round(w[[j]]), big.mark = " ", trim = TRUE)
  w$year <- as.integer(w$year)
  names(w)[1] <- "Year"
  w
}

# Index preview: year and one column per index, "value ± se" where se is supplied
preview_index <- function(df) {
  idf <- df[df$type == "Index", ]
  v <- long_pivot(idf); s <- long_pivot(idf, "se")
  out <- data.frame(Year = as.integer(v$year))
  for (j in names(v)[-1]) {
    val <- ifelse(is.finite(v[[j]]), formatC(signif(v[[j]], 3), format = "fg", digits = 3, flag = "#"), NA)
    se <- s[[j]]
    out[[j]] <- ifelse(is.na(val), NA, ifelse(is.finite(se), paste0(trimws(val), " ± ", formatC(se, format = "f", digits = 2)), trimws(val)))
  }
  out
}

preview_text <- function(df) {
  cs <- unique(df$series[df$type == "Catch"])
  is <- unique(df$series[df$type == "Index"])
  yc <- range(df$year[df$type == "Catch"])
  idx <- vapply(is, function(s) { y <- range(df$year[df$type == "Index" & df$series == s]); paste0(s, " (", y[1], " to ", y[2], ")") }, "")
  has_se <- any(is.finite(df$se[df$type == "Index"]))
  paste0(length(cs), " catch series (", yc[1], " to ", yc[2], ") | ", length(is), " ind", if (length(is) == 1) "ex" else "ices",
         ": ", paste(idx, collapse = ", "), " | ", if (has_se) "standard errors supplied" else "no standard errors supplied")
}

# ---- life history -----------------------------------------------------------

lh_ids <- c(linf = "lh_linf", k = "lh_k", t0 = "lh_t0", M = "lh_M", L50 = "lh_L50", L95 = "lh_L95",
            a = "lh_a", b = "lh_b", s = "lh_h", amax = "lh_amax")

# Fill the life-history inputs from a named vector (example data or an uploaded template)
set_lh_inputs <- function(session, lh) {
  for (nm in names(lh_ids)) if (nm %in% names(lh) && !is.na(lh[[nm]])) updateNumericInput(session, lh_ids[[nm]], value = unname(lh[[nm]]))
}

# Approximate bigeye biology from the JABBA3 user guide (Selex chapter); illustrative only
example_lh <- function() {
  Lb <- function(a) 217.3 * (1 - exp(-0.18 * (a + 0.709)))
  c(linf = 217.3, k = 0.18, t0 = -0.709, M = 0.35, L50 = round((Lb(2) + Lb(3)) / 2, 1), L95 = round(Lb(3), 1),
    a = 2.396e-5, b = 2.9774, s = 0.8, amax = 15)
}

# Read an uploaded life-history csv: either two columns (parameter, value) or one row with a column per parameter.
read_lh_upload <- function(path) {
  df <- tryCatch(utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE), error = function(e) NULL)
  if (is.null(df) || nrow(df) == 0) return(list(ok = FALSE, msg = "The file could not be read as a csv table."))
  alias <- list(linf = c("linf", "l_inf", "loo", "linfinity"), k = c("k", "vbk", "vb_k"), t0 = c("t0", "to"),
                M = c("m", "natural_mortality", "natmort"), L50 = c("l50", "lmat", "l_50"), L95 = c("l95", "l_95"),
                a = c("a", "lwa", "lw_a"), b = c("b", "lwb", "lw_b"), s = c("h", "s", "steepness"),
                amax = c("amax", "tmax", "max_age", "maxage"))
  low <- tolower(trimws(names(df)))
  if (any(low %in% c("parameter", "param", "name")) && any(low %in% c("value", "estimate", "val"))) {
    pc <- names(df)[match(TRUE, low %in% c("parameter", "param", "name"))]
    vc <- names(df)[match(TRUE, low %in% c("value", "estimate", "val"))]
    keys <- tolower(trimws(as.character(df[[pc]]))); vals <- suppressWarnings(as.numeric(df[[vc]]))
  } else {
    keys <- low; vals <- suppressWarnings(as.numeric(unlist(df[1, ])))
  }
  out <- vapply(alias, function(al) { i <- match(TRUE, keys %in% al); if (is.na(i)) NA_real_ else vals[i] }, numeric(1))
  if (all(is.na(out))) return(list(ok = FALSE, msg = "No life-history parameters were recognised in the file."))
  list(ok = TRUE, lh = out)
}

# Plain checks on the life-history values (they never block a run)
lh_warnings <- function(lh) {
  w <- character(0)
  req <- c("linf", "k", "M", "L50", "a", "b")
  if (anyNA(lh[req]) || any(lh[req] <= 0, na.rm = TRUE))
    w <- c(w, "Linf, k, M, L50, a, and b must be positive numbers.")
  if (!anyNA(lh[c("linf", "L50")]) && lh[["L50"]] >= lh[["linf"]]) w <- c(w, "L50 should be below Linf.")
  if (!anyNA(lh[c("L50", "L95")]) && lh[["L95"]] <= lh[["L50"]]) w <- c(w, "L95 should be above L50.")
  if (!is.na(lh[["b"]]) && (lh[["b"]] < 2 || lh[["b"]] > 4)) w <- c(w, "b (weight-length) is usually about 2 to 4. Check the value and its units.")
  if (!is.na(lh[["s"]]) && (lh[["s"]] <= 0.2 || lh[["s"]] >= 1)) w <- c(w, "Steepness must be between 0.2 and 1.")
  w
}

# Age at 50% maturity from L50 and the growth curve (formula in the guide's thornback ray case study)
age_at_maturity <- function(lh) {
  t0 <- if (is.na(lh[["t0"]])) -0.5 else lh[["t0"]]
  t0 - log(1 - lh[["L50"]] / lh[["linf"]]) / lh[["k"]]
}

# Values derived from life history (run by the Calculate button in Model setup > Priors).
# Returns list(lh, leslie, amat, lag, gt, rho, err)
derive_lh <- function(lh) {
  base <- lh[c("linf", "k", "t0", "M", "L50", "L95", "a", "b", "s", "amax")]
  base <- base[!is.na(base)]
  les <- tryCatch(jb3_leslie(base), error = function(e) e)
  if (inherits(les, "error")) return(list(err = paste("Life-history calculation failed:", conditionMessage(les))))
  amat <- age_at_maturity(lh)
  list(lh = lh, leslie = les, amat = amat, lag = max(0, round(amat)), gt = les[["gt"]], rho = jb3_rho_gt(les[["gt"]]))
}

# ---- shape, r and Hmsy -------------------------------------------------------

# CV <-> log-scale SD of a lognormal prior
cv2ls <- function(cv) sqrt(log(1 + cv^2))
ls2cv <- function(ls) sqrt(exp(ls^2) - 1)

# Pella-Tomlinson shape m for a given Bmsy/K (Bmsy/K = m^(1/(1 - m)); Fox m = 1, Schaefer m = 2)
m_from_bk <- function(bk) {
  if (!is.finite(bk) || bk <= 0 || bk >= 1) return(NA_real_)
  if (abs(bk - exp(-1)) < 1e-4) return(1)
  f <- function(m) m^(1 / (1 - m)) - bk
  if (bk < exp(-1)) stats::uniroot(f, c(1e-4, 1 - 1e-8))$root else stats::uniroot(f, c(1 + 1e-8, 200))$root
}

# r prior median from life history for a shape: r = m x Hmsy, with Hmsy approximated by Leslie r / 2
# (Fmsy ~ rmax / 2; JABBA3 manuscript, Appendix A)
r_from_lh <- function(lhd, shape, BmsyK) jb3_fmsy2r(lhd$leslie[["r"]] / 2, BmsyK = BmsyK, shape = shape)

# Process error SD prior from Hmsy (JABBA3 "fishlife" prior): sigma_LH = sigR x min(0.9 Hmsy, 1.15) placed at
# the 2.5th percentile of a lognormal with log-SD ls (0.3 by default), so the median is sigma_LH x exp(1.96 ls)
sdb_from_hmsy <- function(H, sigR, ls = 0.3, pct = 0.025) sigR * pmin(0.9 * H, 1.15) * exp(stats::qnorm(1 - pct) * ls)

# ---- small UI pieces -------------------------------------------------------

# (i) button: click to show the explanation
tip <- function(...) {
  tags$details(class = "tip", tags$summary(title = "More information", `aria-label` = "More information", "i"), div(...))
}

# Small value box
mini_box <- function(label, value, sub = NULL) {
  div(class = "minibox", div(class = "lab", label), div(class = "val", value), if (!is.null(sub)) div(class = "sub", sub))
}

fmt <- function(x, d = 3) if (is.null(x) || length(x) != 1 || !is.finite(x)) "-" else format(signif(x, d), big.mark = " ", scientific = FALSE)

# Message shown by outputs that need data or a run
require_data <- function(rv) validate(need(!is.null(rv$long), "Load data in step 1 first."))

step_empty <- function(rv, run_text = "Run the model first, using the Run model button in the left panel.") {
  if (is.null(rv$long)) div(class = "infobox", "Load data in step 1 first.")
  else if (!length(rv$runs)) div(class = "infobox", run_text)
}

# A data frame as an HTML table (for outputs built inside renderUI)
df_html <- function(d, digits = 3) {
  d <- as.data.frame(d, stringsAsFactors = FALSE)
  for (j in seq_along(d)) if (is.numeric(d[[j]])) d[[j]] <- format(round(d[[j]], digits), big.mark = " ", trim = TRUE)
  tags$div(style = "overflow-x:auto;", tags$table(class = "table table-condensed",
    tags$thead(tags$tr(lapply(names(d), tags$th))),
    tags$tbody(lapply(seq_len(nrow(d)), function(i) tags$tr(lapply(d[i, ], function(v) tags$td(as.character(v))))))))
}

# Show any table-like output (data frame, or a list of data frames) in the page
show_tables <- function(x) {
  if (is.null(x)) return(NULL)
  if (is.data.frame(x)) return(df_html(x))
  if (is.list(x)) {
    parts <- Filter(is.data.frame, x)
    if (length(parts)) {
      nms <- names(parts); if (is.null(nms)) nms <- paste("Table", seq_along(parts))
      return(tagList(lapply(seq_along(parts), function(i) tagList(tags$h5(nms[i]), df_html(parts[[i]])))))
    }
  }
  tags$pre(paste(utils::capture.output(print(x)), collapse = "\n"))
}

# ---- runs ------------------------------------------------------------------

unique_name <- function(name, others) {
  if (!(name %in% others)) return(name)
  k <- 2
  while (paste0(name, " (", k, ")") %in% others) k <- k + 1
  paste0(name, " (", k, ")")
}

# Which settings differ between two snapshots (shown in "What changed")
diff_text <- function(prev, now) {
  if (is.null(prev)) return("First run")
  lab <- c(data = "Data", sel = "Data selection", pestart = "Process error before the first index", joint = "Joint index", lh = "Life-history values", r = "r prior", K = "K prior",
           b1 = "Starting biomass prior", sdb = "Process error prior", status = "Status priors",
           start = "Starting point", shape = "Shape", BmsyK = "Bmsy/K", lag = "Lag", rho = "Persistence",
           cerr = "Catch error", obs = "Observation error", frw = "Fishing mortality process", q = "q prior", ndraws = "Draws", adv = "Advanced options")
  out <- character(0)
  for (k in names(lab)) if (!identical(prev[[k]], now[[k]])) out <- c(out, lab[[k]])
  if (length(out)) paste("Changed:", paste(out, collapse = ", ")) else "No settings changed"
}

# Final-year value of a quantity from a fit
last_val <- function(fit, q) {
  ts <- fit$ts
  d <- ts[ts$quant == q, ]
  d[d$year == max(d$year), , drop = FALSE]
}

# ---- CSV and PNG downloads ---------------------------------------------------

dl_btn <- function(id, label = "Download CSV") downloadButton(id, label, class = "btn-sm")

run_tag <- function(rv) {
  if (length(rv$runs) && rv$cur > 0) gsub("[^A-Za-z0-9]+", "_", rv$runs[[rv$cur]]$name) else "norun"
}

csv_dl <- function(output, id, data_fn, stem) {
  output[[id]] <- downloadHandler(
    filename = function() {
      st <- if (is.function(stem)) stem() else stem
      paste0("JABBA3_", st, "_", format(Sys.Date(), "%Y%m%d"), ".csv")
    },
    content = function(file) {
      d <- tryCatch(data_fn(), error = function(e) NULL)
      if (is.null(d) || NROW(d) == 0) d <- data.frame(Note = "No data available for this output.")
      utils::write.csv(as.data.frame(d), file, row.names = FALSE)
    })
}

# plot_dl() goes in the UI in place of plotOutput(): the plot plus a Download PNG button.
# rplot() goes in the server in place of output$id <- renderPlot(): it draws the plot
# and also makes the PNG file (300 dpi) named JABBA3_<item>_<run>_<date>.png.
.plot_h <- new.env()

plot_dl <- function(id, height = 340) {
  assign(id, if (is.numeric(height)) height else 480, envir = .plot_h)
  tagList(
    plotOutput(id, height = height),
    div(style = "text-align:right; margin-top:2px;",
        downloadButton(paste0("dlp_", id), "Download PNG", class = "btn-sm")))
}

rplot <- function(id, expr, ...) {
  q <- substitute(expr)
  env <- parent.frame()
  session <- shiny::getDefaultReactiveDomain()
  session$output[[paste0("dlp_", id)]] <- shiny::downloadHandler(
    filename = function() {
      rv <- get0("rv", envir = env)
      tag <- if (is.null(rv)) "norun" else run_tag(rv)
      paste0("JABBA3_", id, "_", tag, "_", format(Sys.Date(), "%Y%m%d"), ".png")
    },
    content = function(file) {
      h_px <- get0(id, envir = .plot_h, ifnotfound = 400)
      grDevices::png(file, width = 9, height = min(14, max(3, 9 * h_px / 720)), units = "in", res = 300)
      on.exit(grDevices::dev.off(), add = TRUE)
      ok <- tryCatch({
        v <- withVisible(eval(q, env))
        if (v$visible) print(v$value)
        TRUE
      }, error = function(e) FALSE)
      if (!ok) { graphics::plot.new(); graphics::text(0.5, 0.5, "No plot available. Run the step first.") }
    })
  session$output[[id]] <- shiny::renderPlot({
    v <- withVisible(eval(q, env))
    if (v$visible) print(v$value)
  }, ...)
  invisible(NULL)
}

# ---- shared reactive objects ----------------------------------------------

make_reactives <- function(input, rv) {
  r <- list()

  # Life-history values typed in Model setup > Priors
  r$lh <- reactive(vapply(lh_ids, function(id) num_or_na(input[[id]]), numeric(1)))

  # Are the derived values up to date with the typed values?
  r$lhd_ok <- reactive(!is.null(rv$lhd) && is.null(rv$lhd$err) && identical(unname(rv$lhd$lh), unname(r$lh())))

  # Data object for the model (jb3_data), using the joint index if ticked in Explore data
  r$jbdata <- reactive({
    req(rv$long)
    p <- long_to_jb3(rv$long)
    if (isTRUE(input$use_joint) && !is.null(rv$joint)) {
      j <- rv$joint[is.finite(rv$joint$index), ]
      p$cpue <- data.frame(year = j$year, Joint = j$index)
      p$se <- data.frame(year = j$year, Joint = j$log.se)
    }
    nm <- trimws(input$stock_name %||% "")
    jb3_data(p$catch, p$cpue, p$se, stock = if (nzchar(nm)) nm else "stock")
  })

  # ---- production shape (Model setup > Priors) ----
  # Bmsy/K choice: 0.4 (default, Pella-Tomlinson), Schaefer (0.5), Fox (0.37) or entered
  r$bk_choice <- reactive(input$pr_bk %||% "0.4")
  r$shape <- reactive({
    ch <- r$bk_choice()
    if (ch == "schaefer" && !r$m_est()) "schaefer" else if (ch == "fox") "fox" else "pella"
  })
  r$BmsyK <- reactive(switch(r$bk_choice(), "0.4" = 0.4, schaefer = 0.5, fox = exp(-1),
                             manual = num_or_na(input$pr_bk_val)))
  r$m <- reactive(if (r$bk_choice() == "fox") 1 else m_from_bk(r$BmsyK()))
  # Uncertainty on the shape: a lognormal prior on m (jb3_priors(m = )); not for Fox (m = 1 is the limit)
  r$m_est <- reactive(identical(input$pr_bk_unc, "cv") && r$bk_choice() != "fox")
  r$m_cv <- reactive(num_or_na(input$pr_bk_cv %||% 0.3))

  # ---- r and Hmsy ----
  r$r_src <- reactive(input$pr_r_src %||% "lh")
  r$r_med <- reactive({
    if (r$r_src() == "manual") return(num_or_na(input$pr_r_med))
    if (!r$lhd_ok() || !is.finite(r$BmsyK())) return(NA_real_)
    r_from_lh(rv$lhd, if (r$shape() == "fox") "fox" else "pella", r$BmsyK())
  })
  r$r_cv <- reactive(num_or_na(input$pr_r_cv %||% 0.5))
  r$r_prior <- reactive(c(r$r_med(), cv2ls(r$r_cv())))
  # Harvest rate at MSY, the common currency: Hmsy = r / m
  r$hmsy <- reactive(r$r_med() / r$m())

  # ---- process error SD prior, from Hmsy ----
  r$sigR <- reactive(num_or_na(input$pr_sigR %||% 0.5))
  r$sdb_cv <- reactive(num_or_na(input$pr_sdb_cv %||% round(ls2cv(0.3), 2)))
  r$sdb_prior <- reactive({
    ls <- cv2ls(r$sdb_cv())
    if (identical(input$pr_sdb_src, "manual")) return(c(num_or_na(input$pr_sdb_med), ls))
    c(sdb_from_hmsy(r$hmsy(), r$sigR(), ls), ls)
  })

  # ---- model settings (Model setup > Settings) ----
  r$lag <- reactive({
    if (identical(input$mo_start, "std")) return(0)
    if (identical(input$mo_lag_src, "manual")) return(num_or_na(input$mo_lag))
    if (r$lhd_ok()) rv$lhd$lag else NA_real_
  })

  r$rho <- reactive({
    if (identical(input$mo_start, "std")) return(0)
    if (identical(input$mo_rho_src, "manual")) return(num_or_na(input$mo_rho))
    if (r$lhd_ok()) rv$lhd$rho else NA_real_
  })

  # Group numbers typed as "1, 1, 2" (one per index); NULL when blank
  parse_groups <- function(txt) {
    txt <- trimws(txt %||% "")
    if (!nzchar(txt)) return(NULL)
    v <- suppressWarnings(as.integer(strsplit(txt, "[,; ]+")[[1]]))
    if (anyNA(v)) NULL else v
  }

  r$obs <- reactive(input$mo_obs %||% "additive")
  r$model_args <- reactive({
    spict <- r$obs() == "spict"
    list(shape = r$shape(), BmsyK = if (r$shape() == "pella") r$BmsyK() else NULL, lag = r$lag(), rho = r$rho(),
         catch.error = !identical(input$mo_cerr, "off"), sdc = num_or_na(input$mo_sdc %||% 0.1),
         obs.error = r$obs(),
         sdi.est = if (!spict && identical(input$obs_sdi, "fixed")) FALSE else TRUE,
         se.min = if (identical(input$obs_semin_src, "manual")) num_or_na(input$obs_semin) else NULL,
         frw = input$mo_frw %||% "gaps",
         rw = isTRUE(input$mo_rw), sdb.form = if (isTRUE(input$mo_dyn)) "dyn" else "const",
         sets.q = parse_groups(input$mo_setsq), sets.var = parse_groups(input$mo_setsvar),
         start = if (identical(input$mo_pestart, "index")) "index" else "all",
         pe.ramp = if (identical(input$mo_pestart, "ramp")) r$pe_ramp() else NULL)
  })

  # process-error ramp years c(y1, y2); NULL if not set
  r$pe_ramp <- reactive({
    y <- c(num_or_na(input$mo_ramp1), num_or_na(input$mo_ramp2))
    if (anyNA(y) || y[1] >= y[2]) NULL else y
  })

  r$model <- reactive({
    a <- r$model_args()
    a <- a[!vapply(a, is.null, logical(1))]
    do.call(jb3_model, a)
  })

  # ---- priors ----
  r$K_src <- reactive(input$pr_K_src %||% "lh")
  r$K_cv <- reactive(num_or_na(input$pr_K_cv %||% 1))

  # q prior (optional): one lognormal per catchability group, median in index units per unit of biomass
  # (catch units), entered or suggested from the data; NULL = flat on log q
  r$q_groups <- reactive({
    d <- tryCatch(r$jbdata(), error = function(e) NULL); if (is.null(d)) return(NULL)
    nm <- colnames(d$I) %||% paste("Index", seq_len(ncol(d$I)))
    g <- parse_groups(input$mo_setsq)
    if (is.null(g) || length(g) != length(nm)) g <- seq_along(nm)
    lapply(sort(unique(g)), function(k) list(id = k, label = paste(nm[g == k], collapse = " + "),
                                             mean = mean(as.matrix(d$I[, g == k]), na.rm = TRUE)))
  })
  r$q_prior <- reactive({
    if (!identical(input$pr_q_src, "prior")) return(NULL)
    gs <- r$q_groups(); if (is.null(gs)) return(NULL)
    cv <- num_or_na(input$pr_q_cv %||% 1)
    do.call(rbind, lapply(gs, function(g) c(num_or_na(input[[paste0("pr_q_med_", g$id)]]), cv2ls(cv), 1)))
  })

  r$prior_args <- reactive({
    a <- list(r = r$r_prior())
    ks <- r$K_src()
    maxc <- tryCatch(max(r$jbdata()$catch, na.rm = TRUE), error = function(e) NA)
    if (ks == "lh") { a$K <- "half+r"; a$K.cv <- r$K_cv() }
    if (ks == "half8") { a$K <- "half8"; a$K.cv <- r$K_cv() }
    if (ks == "jabba") a$K <- c(8 * maxc, cv2ls(r$K_cv()), 1)
    if (ks == "manual") a$K <- c(num_or_na(input$pr_K_med), cv2ls(r$K_cv()), 1)
    bsrc <- input$pr_b_src %||% "default"
    if (bsrc == "bk") a$bkinit <- c(num_or_na(input$pr_b_med), cv2ls(num_or_na(input$pr_b_cv)), 1)
    if (bsrc == "bbmsy") a$bbmsyinit <- c(num_or_na(input$pr_b_med), cv2ls(num_or_na(input$pr_b_cv)))
    a$sigR <- r$sigR()
    # Process error: JABBA3's own Hmsy prior ("fishlife") when the defaults are kept, else the same
    # construction with the CV entered (or a manual median)
    if (identical(input$pr_sdb_src, "manual") || abs(cv2ls(r$sdb_cv()) - 0.3) > 0.005) a$sdb <- c(r$sdb_prior(), 1)
    if (r$m_est()) a$m <- c(r$m(), cv2ls(r$m_cv()), 1)   # explicit median: m = c(NA, ...) does not fit
    if (!identical(input$mo_frw %||% "gaps", "gaps")) a$sdf <- c(num_or_na(input$mo_sdf_med), cv2ls(num_or_na(input$mo_sdf_cv)), 1)
    qp <- r$q_prior(); if (!is.null(qp)) a$q <- qp
    if (r$obs() == "spict" && identical(input$obs_sdi_prior, "on"))
      a$sdi <- c(num_or_na(input$obs_sdi_med), cv2ls(num_or_na(input$obs_sdi_cv)), 1)
    if (!is.null(rv$status) && nrow(rv$status))
      a$status <- do.call(rbind, lapply(seq_len(nrow(rv$status)), function(i) {
        s <- rv$status[i, ]
        jb3_bprior(s$median, cv = s$cv, year = s$year, type = s$type)
      }))
    a
  })

  r$priors <- reactive({
    d <- r$jbdata()
    do.call(jb3_priors, c(list(data = d), r$prior_args()))
  })

  # ---- everything that needs a re-run if it changes ----
  r$snap <- reactive({
    pa <- r$prior_args()
    list(data = rv$file_name, sel = rv$selection[c("years", "indices", "removed")], joint = isTRUE(input$use_joint),
         pestart = c(input$mo_pestart, if (identical(input$mo_pestart, "ramp")) r$pe_ramp()), lh = unname(r$lh()),
         r = pa$r, K = c(r$K_src(), pa$K, pa$K.cv), b1 = c(input$pr_b_src, pa$bkinit, pa$bbmsyinit), sdb = c(input$pr_sdb_src, r$sdb_prior(), pa$sigR),
         status = rv$status, start = input$mo_start, shape = c(r$bk_choice(), r$m_est(), if (r$m_est()) r$m_cv()), BmsyK = r$BmsyK(),
         lag = r$lag(), rho = r$rho(), cerr = c(input$mo_cerr, input$mo_sdc),
         obs = c(r$obs(), input$obs_sdi, input$obs_semin_src, input$obs_semin, pa$sdi),
         frw = c(input$mo_frw, pa$sdf), q = pa$q,
         ndraws = input$mo_ndraws,
         adv = list(input$mo_rw, input$mo_dyn, input$mo_setsq, input$mo_setsvar))
  })

  # Can the model be run? (and what is missing)
  r$ready <- reactive({
    miss <- character(0)
    if (is.null(rv$long)) miss <- c(miss, "load data")
    needs_lh <- r$r_src() != "manual" || r$K_src() == "lh" ||
      (!identical(input$mo_start, "std") && (!identical(input$mo_lag_src, "manual") || !identical(input$mo_rho_src, "manual")))
    if (needs_lh && !r$lhd_ok()) miss <- c(miss, "calculate the life-history values in Model setup > Priors (or enter r manually)")
    if (!needs_lh || r$lhd_ok()) {
      rp <- r$r_prior()
      if (anyNA(rp) || any(rp <= 0)) miss <- c(miss, "set the r prior and its CV")
      if (anyNA(c(r$lag(), r$rho()))) miss <- c(miss, "set the lag and persistence")
      if (identical(input$mo_pestart, "ramp") && is.null(r$pe_ramp())) miss <- c(miss, "set the process-error ramp years (first < second)")
      if (!is.finite(r$BmsyK()) || r$BmsyK() <= 0 || r$BmsyK() >= 1) miss <- c(miss, "set Bmsy/K between 0 and 1")
      sp <- r$sdb_prior()
      if (anyNA(sp) || any(sp <= 0)) miss <- c(miss, "set the process error prior")
    }
    list(ok = length(miss) == 0, missing = miss)
  })

  r$fit <- reactive({
    req(length(rv$runs) > 0, rv$cur > 0)
    rv$runs[[rv$cur]]$fit
  })

  r
}

# ---- hindcast from the retrospective peels ----------------------------------

# Hindcast from the retrospective peels, so no second set of refits is needed:
# each peel (all data to year T - p) predicts the index in year T - p + 1 from
# its one-year projection of biomass, which depends only on the peel's last
# state and catch, with the peel's own catchability. Same output and MASE as
# jb3_hindcast() (which refits with only the index removed); on bigeye the MASE
# of the two agree within 0.02.
hindcast_from_retro <- function(fit, rt, MAE.base.adj = 0.1, ndraws = 500) {
  ix0 <- fit$index; yrs <- fit$years; N <- length(yrs); n <- length(rt$fits) - 1
  pred <- do.call(rbind, lapply(seq_len(n), function(p) {
    f <- rt$fits[[p + 1]]
    if (is.null(f)) return(NULL)
    yt <- yrs[N] - p + 1
    pj <- tryCatch(jb3_project(f, catch = 0, nyears = 1, ndraws = ndraws, imp.years = 0), error = function(e) NULL)
    if (is.null(pj)) return(NULL)
    Bt <- pj$ts$est[pj$ts$quant == "B" & pj$ts$year == yt][1]
    Bf <- f$ts[f$ts$quant == "B", c("year", "est")]
    fi <- f$index[is.finite(f$index$hat), c("index", "year", "hat")]
    fi$B <- Bf$est[match(fi$year, Bf$year)]
    q <- tapply(fi$hat / fi$B, fi$index, stats::median)
    rbind(data.frame(index = fi$index, year = fi$year, hat = fi$hat, peel = p),
          data.frame(index = names(q), year = yt, hat = unname(q) * Bt, peel = p))
  }))
  obs <- ix0[, c("index", "year", "obs")]
  pred <- merge(pred, obs, by = c("index", "year"), all.x = TRUE)
  r0 <- data.frame(index = ix0$index, year = ix0$year, hat = ix0$hat, peel = 0, obs = ix0$obs)
  pred <- rbind(r0, pred[, names(r0)])
  ty <- yrs[N]; ev <- ty - c(0, seq_len(n))
  mase <- do.call(rbind, lapply(split(pred, pred$index), function(di) {
    ref <- di[di$peel == 0, ]; ow <- ref[ref$year %in% ev, ]; ow <- ow[order(ow$year), ]
    pr <- do.call(rbind, lapply(seq_len(n), function(p) { yt <- ty - p + 1
      h <- di$hat[di$peel == p & di$year == yt]; o <- ref$obs[ref$year == yt]
      if (length(h) == 1 && length(o) == 1) data.frame(year = yt, pred.res = log(h) - log(o)) }))
    nv <- if (nrow(ow) > 1) data.frame(year = ow$year[-1], naive.res = diff(log(ow$obs)))
    r <- if (!is.null(pr) && !is.null(nv)) merge(pr, nv, by = "year") else NULL
    if (is.null(r) || !nrow(r)) return(data.frame(index = di$index[1], MASE = NA, MASE.adj = NA, MAE.PR = NA, MAE.base = NA, n.eval = 0))
    a <- mean(abs(r$pred.res)); b <- mean(abs(r$naive.res))
    data.frame(index = di$index[1], MASE = a / b, MASE.adj = a / max(b, MAE.base.adj), MAE.PR = a, MAE.base = b, n.eval = nrow(r))
  }))
  structure(list(pred = pred, mase = mase, run = fit$run, terminal = ty, n = n, from = "retro"), class = "jb3hindcast")
}

# 95% intervals of the observed index values on a hindcast plot: obs x exp(+-1.96 sd),
# with sd the total observation SD of the reference fit (input SE and estimated
# extra SD), drawn beneath the lines and points of jbplot_hcxval()
hcxval_add_ci <- function(g, fit, hc) {
  ix <- fit$index
  keep <- hc$mase$index[hc$mase$n.eval > 0]
  ob <- ix[is.finite(ix$obs) & is.finite(ix$sd) & ix$index %in% keep & ix$year >= hc$terminal - 2 * hc$n, ]
  if (!nrow(ob)) return(g)
  ob$lo <- ob$obs * exp(-1.96 * ob$sd); ob$hi <- ob$obs * exp(1.96 * ob$sd)
  ob$index <- factor(ob$index, levels = levels(factor(g$data$index)))
  eb <- ggplot2::geom_errorbar(data = ob, ggplot2::aes(x = year, ymin = lo, ymax = hi), inherit.aes = FALSE,
                               width = 0.25, colour = "grey55")
  g$layers <- c(list(eb), g$layers)
  g
}
