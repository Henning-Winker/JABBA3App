# JABBA3App (development)

* **Data input in the standard JABBA3 layout**: separate catch, index and
  (optional) standard-error csv files, each `year` + one column per series, as
  `jb3_data(catch, indices, se)`. Catch columns to sum can be ticked (a total
  column is left out by default); SE columns are matched to the indices by
  name, else by position, and can be reassigned. The long one-table format is
  kept as an option. Bigeye example files in both layouts.
* **Select data** box in step 1: catch-year range (slider and first/last
  fields), indices to include, and index values to remove (e.g.
  `SA.WC: 2024; NAM: 2004, 2017; 1990-1992`). Everything downstream uses the
  selection; left-out index values are shown as open circles; the selection is
  recorded with each run.
* **Process error before the first index** (Model setup › Settings): all years
  (default), deterministic before the first index year
  (`jb3_model(start = "index")`, as JABBA `proc.dev.all = FALSE`, used for South
  Atlantic swordfish in Winker et al. 2018), or a ramp
  (`jb3_model(pe.ramp = c(y1, y2))`).
* Life-history example for monk (*Lophius vomerinus*).

# JABBA3App 0.2.0

* New step 3 **Model setup**, merging Priors and Model settings, in three tabs:
  * **Priors** starts from life history and follows the chain shape (Bmsy/K)
    → r → Hmsy = r/m → process error, then K, starting biomass and status
    priors. Every prior has a median and an editable CV.
  * Bmsy/K: 0.4 (default), Schaefer (0.5), Fox (0.37) or entered; fixed by
    default, or with a CV as a lognormal prior on m (shape estimated).
  * r from life history (m × Leslie r / 2) or entered; Hmsy follows and sets
    the process error prior (σ_LH = σR min(0.9 Hmsy, 1.15) at the 2.5th
    percentile), with an editable CV.
  * K and B1/K with CVs. **Settings**: starting point, lag, persistence,
    catch error, and observation error (extra SD estimated or input SEs
    only; minimum observation SD; SPiCT form with an optional sdi prior).
  * **Summary**: every prior and setting of the next run as cards, with CVs.
* Fishery selectivity removed for now; r comes from Leslie r.
* Default shape back to Bmsy/K = 0.4 (JABBA3 default).
* Step 1 is now **Data** only; steps renumbered (Model results 4 to Forecast 8).
* Start here in the FLiccApp style: marine banner (`marine_hero()`,
  `www/marine.css`), What JABBA3 does and link cards, the JABBA3 workflow
  diagram (`www/jabba3-workflow.svg`) and the steps of the app; guide tabs
  Method and assumptions, Workflow (by stage) and References.
* Settings: random walk on F (from the first index year, or all years as in
  SPiCT) with a prior on its SD; Workflow (Tier 1/2) removed.
* Priors: optional lognormal q prior, one median per index (suggested from the
  data) and a CV.
* Compare runs: the ensemble updates as runs are selected (no Combine button),
  shown by run or as the joint ensemble.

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
