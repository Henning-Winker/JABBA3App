# JABBA3App 0.1.0

* First release as an R package. The app, previously a folder with `app.R`,
  now lives in `inst/app` and starts with `JABBA3App::run_app()`.
* New Guide step ("Start here") in the app, from the same text as the
  package's How the app works article.
* `jabba3app_templates()` copies the data and life-history templates.
* App defaults: Schaefer shape and standard JABBA (no lag, independent
  process error); the recommended lag + AR(1) is one setting away.
* Setup: data preview in Catch and Index tabs (index ± se) with plots;
  Hmsy (or the Leslie r / 2 proxy) shown with the r prior, and a warning when
  the shape's Bmsy/K is far from the age-structured value.
* Explore data: variance weighting for the common trend (Model, Equal, Fixed).
* Model results: the JABBA3 summary plot (`jabbaplot3()`); index fits over all
  years by default.
* Check the fit: process deviations under Residuals; prior vs posterior before
  the retrospective; the hindcast comes from the retrospective peels (one set
  of refits).
* Compare runs: a bin symbol per run to remove it.
* Hindcast plot: 95% intervals of the observations (tick box, default on).
* New step 8 Stock status: advice trajectories with optional Bthr and Blim,
  Kobe plot (year, style) or biplot.
* Forecast: one year between data and the first scenario year by default;
  projection plot stacked or side by side (normal or taller).
* Package website (pkgdown) with the app guide and a user guide that repeats
  the app's steps in a script.
