#' Copy the data and life-history templates
#'
#' Writes the csv templates that the app reads, with the Atlantic bigeye tuna
#' example files, to a folder. The same files can be downloaded in the app's
#' Setup step.
#'
#' * `JABBA3_data_template.csv`: blank data template, one row per record with
#'   the columns `year`, `type` (Catch or Index), `series`, `value` and `se`
#'   (log-scale standard error of an index value; may be blank).
#' * `JABBA3_example_data_bigeye.csv`: Atlantic bigeye tuna (ICCAT), from the
#'   `iccat` dataset in JABBA3.
#' * `JABBA3_life_history_template.csv`: blank life-history template.
#' * `JABBA3_life_history_example_bigeye.csv`: approximate bigeye biology from
#'   the JABBA3 user guide (illustrative only).
#'
#' @param dir Folder to write to (created).
#' @param which `"all"`, `"data"` or `"life_history"`.
#' @param overwrite Replace existing files.
#' @return The paths of the files written, invisibly.
#' @export
#' @examples
#' jabba3app_templates(tempdir())
jabba3app_templates <- function(dir = ".", which = c("all", "data", "life_history"),
                                overwrite = FALSE) {
  which <- match.arg(which)
  src <- system.file("app", "templates", package = "JABBA3App")
  if (!nzchar(src)) stop("Templates not found: reinstall JABBA3App", call. = FALSE)
  f <- list.files(src, pattern = "\\.csv$", full.names = TRUE)
  if (which == "data") f <- f[grepl("_data_", basename(f))]
  if (which == "life_history") f <- f[grepl("_life_history_", basename(f))]
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  out <- file.path(dir, basename(f))
  ok <- file.copy(f, out, overwrite = overwrite)
  if (any(!ok)) warning("Not copied (file exists; use overwrite = TRUE): ",
                        toString(basename(out[!ok])), call. = FALSE)
  invisible(out[ok])
}
