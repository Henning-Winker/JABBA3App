#' Start the JABBA3 app
#'
#' Opens the JABBA3 Shiny app: load catch and abundance indices, set the
#' priors from life history, choose the model settings, run and check the
#' model, compare runs and forecast, step by step in the left panel. The app
#' calls the JABBA3 functions, so everything done in the app can be repeated
#' in a script (see `vignette("jabba3app-02-user-guide")`).
#'
#' @param ... passed to [shiny::runApp()], e.g. `launch.browser = TRUE` or
#'   `port = 3838`.
#' @return called for its side effect (runs the app).
#' @export
#' @examples
#' if (interactive()) run_app()
run_app <- function(...) {
  need <- c("shiny", "shinydashboard", "commonmark")
  miss <- need[!vapply(need, requireNamespace, TRUE, quietly = TRUE)]
  if (length(miss))
    stop("The app needs: ", toString(miss), ". Install with install.packages(c(",
         paste0("\"", miss, "\"", collapse = ", "), "))", call. = FALSE)
  check_graphics()
  dir <- system.file("app", package = "JABBA3App")
  if (!nzchar(dir)) stop("App folder not found: reinstall JABBA3App", call. = FALSE)
  shiny::runApp(dir, ...)
}

# Shiny draws plots with ragg when it is installed. If ragg is installed but
# its compiled code does not load (common on Linux after an update of R or of
# system image libraries), every plot fails with "unable to load shared
# object". Fall back to the base png device and say how to repair ragg.
check_graphics <- function() {
  ragg <- "ragg"  # optional; not a dependency
  if (nzchar(system.file(package = ragg)) && !requireNamespace(ragg, quietly = TRUE)) {
    options(shiny.useragg = FALSE)
    message("JABBA3App: the 'ragg' package is installed but does not load, so plots use the ",
            "base png device. To repair it: install.packages(\"ragg\")")
  }
  if (!isTRUE(getOption("shiny.useragg", TRUE)) || !requireNamespace(ragg, quietly = TRUE)) {
    if (!any(capabilities()[c("png", "cairo")]))
      warning("R on this computer cannot draw png files, so the app shows no plots. ",
              "On Linux install the cairo libraries (e.g. libcairo2-dev) and reinstall R ",
              "or install.packages(\"ragg\").", call. = FALSE)
  }
  invisible(TRUE)
}
