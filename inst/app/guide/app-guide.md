<!-- The app's Guide tab and the package article "How the app works" both read this file. The app finds sections by their "## " heading, so keep the numbers at the start of the step headings. -->

## What the app does
The app runs a stock assessment with **JABBA3**, a Bayesian state-space surplus production model. A surplus production model follows the total biomass of a stock over time: each year the biomass grows by its surplus production, which depends on how large the stock is relative to its unfished size (carrying capacity, K) and on its growth rate (r), and falls by the catch. One or more abundance indices (for example, catch per unit effort or a survey) tell the model how biomass changed. Process error lets biomass depart from the deterministic path, so good and bad years are allowed.

The app follows the JABBA3 user guide. By default it fits **standard JABBA** (Schaefer shape, no production lag, independent process error), with the priors on r, K and the process error derived from life history. The **recommended starting point** of the JABBA3 guide (a production lag at the age at maturity and persistent AR(1) process error) is one setting away, for a sensitivity run. Every step calls a JABBA3 function, so a run in the app can be repeated in a script (see the user guide article).

Steps marked * in the left panel are required. Steps 5 to 9 show results once the model has run.

| Step | What happens | JABBA3 functions |
|---|---|---|
| 1 Setup * | load catch and indices; enter life history and press Calculate | `jb3_data()`, `jb3_leslie()`, `jb3_asem_prior()`, `jb3_rho_gt()` |
| 2 Explore data | look at the data; common trend and joint index | `jbplot_data()`, `jb3_trend()`, `jb3_jointindex()` |
| 3 Priors * | r, K, initial depletion, process error, status priors | `jb3_priors()`, `jb3_kr()`, `jb3_bprior()` |
| 4 Model settings * | shape, Bmsy/K, lag, persistence, catch and index error | `jb3_model()` |
| Run model | fit, save the run, go to the results | `jabba3()` |
| 5 Model results * | status, Kobe plot, fits, tables | `jbplot_trj()`, `jbplot_kobe()`, `jbplot_fits()`, `jb3_partable()` |
| 6 Check the fit | convergence, residuals, prior vs posterior, retrospective, hindcast | `jb3_convergence()`, `jb3_diags()`, `jbplot_priorpost()`, `jb3_retro()`, `jb3_hindcast()` |
| 7 Compare runs | up to six runs side by side; ensembles | `jbplot_trj()` on a list of fits, `jb3_weights()`, `jb3_ensemble()` |
| 8 Stock status | advice trajectories with Bthr and Blim; Kobe plot or biplot in any year | `jbplot_advice()`, `jbplot_kobe()`, `jbplot_biplot()` |
| 9 Forecast | projections, Kobe II matrix, harvest control rule | `jb3_project()`, `jb3_kobematrix()`, `jb3_advice()` |

## 1. Setup
**Data.** Upload one csv file in long format: one row per record, with five columns.

| Column | Content |
|---|---|
| year | the year of the record |
| type | `Catch` or `Index` |
| series | a name for each catch series or index (catch series are summed) |
| value | catch, or the index value |
| se | log-scale standard error of an index value; may be left blank |

Leave out years with no observation rather than entering zero. Catch must be given for every year of the catch series. Once loaded, the data are previewed in two tabs: **Catch** (the catch by year, with a bar plot) and **Index** (each index as value ± standard error, with the indices scaled to their mean). The blank template and the bigeye example can be downloaded in Setup, or copied with `jabba3app_templates()`. Ticking **Use example data** loads Atlantic bigeye tuna (ICCAT, from the `iccat` dataset in JABBA3) and fills in approximate bigeye biology.

**Life history.** Linf, k, M, L50 and the weight-length parameters a and b are required; t0, L95, steepness and the maximum age are optional (defaults: t0 = −0.5, L95 = L50 + 0.2 Linf, steepness 0.7, maximum age where 1% of a cohort survives). Lengths are in cm, and a and b give weight in kg from length in cm. A completed life-history template can be uploaded instead of typing.

**Fishery selectivity (optional, recommended).** SL50 and SL95, the lengths at which the main fishery catches 50% and 95% of the fish that meet the gear. Leslie r is the growth rate of the unfished population from biology alone, and Leslie r / 2 is only a proxy for Hmsy: it ignores which ages the fishery takes. With selectivity, `jb3_asem_prior()` finds Fmsy in the age-structured equilibrium (growth, M, maturity, steepness and selectivity, over 200 draws of M and steepness), and gives Hmsy, Bmsy/K of the exploitable biomass and the uncertainty of r. The later the fishery catches fish relative to maturity, the higher Hmsy and the lower Bmsy/K. The JABBA3 user guide prefers this to the proxy, which can be wrong by a factor of two. With the Schaefer shape (the default), Bmsy/K stays at 0.5 and only Hmsy is used, so r = 2 Hmsy; when the age-structured Bmsy/K is far from 0.5 this gives an r far from the age-structured one, and the app warns. Pella-Tomlinson uses the age-structured Bmsy/K and its r.

**Calculate** derives, from the values entered:

- **Hmsy**, the harvest rate at MSY: with selectivity, the median of the age-structured equilibrium (equal to Fmsy); without, the proxy Leslie r / 2;
- the **r prior** (median and log-scale SD): r = Hmsy × m, where m is the shape factor of the production curve chosen in Model settings (m = 2 for Schaefer, `jb3_fmsy2r()`);
- **Bmsy/K** (age-structured calculation only);
- the **generation time** and the **age at 50% maturity**, which sets the **production lag** (rounded);
- the suggested **persistence ρ** of process error, from generation time (`jb3_rho_gt()`).

These values fill in Priors and Model settings. If a life-history value is changed afterwards, the app asks for Calculate again.

**Where to find life-history values.** FishBase and SeaLifeBase (growth, maturity, length-weight), FishLife (predicted parameters for any fish species, from its taxonomy), regional assessments and stock annexes, and published growth and maturity studies for the stock or a nearby one. Natural mortality can come from empirical estimators (for example, Then et al. 2015, from the maximum age or from k and Linf).

## 2. Explore data
This step looks at the data before any model is fitted. It changes the model only when the joint index is ticked.

- **Catch and indices**: the series, and each index scaled to its mean with 95% intervals. Warning signs: indices flat while catch changes (r and K are then hard to separate), indices that disagree where they overlap, very small standard errors (below 0.05), and gaps or reconstructed early catch.
- **Index agreement**: fits one shared trend to all indices (`jb3_trend()`, the JARA method built into JABBA3; variance weighting Model (default: an extra SD per index), Equal or Fixed), with the correlation between indices and the catchability of each index relative to the first. A shift in relative catchability often points to a change in vessels, gear or fishing method.
- **Joint index**: combines the indices into one series with its own standard errors (`jb3_jointindex()`). Ticking **Use the joint index** replaces the separate indices in the fit; the Setup data stay as loaded.

## 3. Priors
JABBA3 is Bayesian: every estimate combines the data with the priors. Each prior has a source; values from life history can only be changed by switching the source to Enter manually.

| Prior | From life history | Other sources |
|---|---|---|
| Growth rate, r | age-structured calculation (with selectivity), else Leslie r / 2, converted to the shape | Enter manually |
| Carrying capacity, K | median from r, by a relation fitted across 73 ICES stocks (`jb3_kr()`), scaled by the largest catch | 8 × maximum catch, one-sided; two-sided as in JABBA; Enter manually |
| Biomass at start, B1/K | | default 0.9 (near unfished, log-scale SD 0.246); Enter as B/K or as B/Bmsy |
| Process error | derived by JABBA3 from the harvest rate at MSY implied by the r prior and from recruitment variability σR (default 0.5) | Enter manually |

The default B1/K of 0.9 assumes the catch series starts near the beginning of the fishery. If fishing was already heavy before the first year, a lower value is needed.

**Status priors (optional)** add independent information on status in a given year (B/Bmsy, B/K or F/Fmsy, with a median and a CV), for example from a survey or expert judgement (`jb3_bprior()`).

## 4. Model settings
| Setting | Choices | Default |
|---|---|---|
| Starting point | Standard JABBA (no lag, independent process error); Recommended (lag + persistent process error) | Standard JABBA |
| Production curve shape | Schaefer (Bmsy/K = 0.5); Pella-Tomlinson; Fox (Bmsy/K ≈ 0.37) | Schaefer |
| Bmsy/K | fixed by Schaefer and Fox; for Pella-Tomlinson the age-structured value with selectivity, else 0.4, or Enter manually | 0.5 (Schaefer) |
| Production lag (years) | 0 with Standard JABBA; with Recommended, the age at 50% maturity, rounded, or Enter manually | 0 |
| Persistence, ρ | 0 with Standard JABBA; with Recommended, from generation time, or Enter manually | 0 |
| Catch error | on (SD 0.1) or off | on |
| Index error form | Additive (as JABBA); SPiCT form | Additive |
| Draws for intervals | 200 to 5000 | 1000 |

Guidance for ρ by generation time (`jb3_rho_table()`): up to 3 years, 0.3 to 0.4; 3 to 6 years, 0.6; 6 to 10 years, 0.75; over 10 years, 0.8.

Use **Recommended** as a sensitivity run: the JABBA3 guide found that the lag and persistent process error removed optimistic bias in simulations. Switch catch error off only when catch is known exactly, as in simulation testing. Use the SPiCT form when the supplied standard errors are unreliable, or to compare with a SPiCT assessment.

**Advanced options** are for experienced users: the Tier 1 and Tier 2 workflows of the BioProcDyn protocol, an estimated shape, random-walk or depletion-dependent process error, and catchability or variance groups shared by several indices. Change one at a time, as a new run, and compare it with the previous run.

## Run model
The left panel shows a checklist of what is still missing. **Run model** fits the model with `jabba3()` (a few seconds), saves the run under the name typed above the button (or Run 1, Run 2, ...) and opens Model results. Up to six runs are kept; **Replace last run** overwrites the latest one. The bar at the top shows which run is displayed, whether it converged, and whether settings have changed since the last run (Model out of date). **Start over** clears everything.

## 5. Model results
- **Summary**: B/Bmsy, F/Fmsy and MSY in the final year, and the JABBA3 summary plot (`jabbaplot3()`): catch, biomass, fishing mortality, fits and the Kobe plot on one page (green: not overfished and no overfishing; red: overfished and overfishing), downloadable as a png for reports.
- **Fit and production**: the model fit to each index (over all years by default; untick to show only the years with data), the surplus production curve with the stock path, and the process deviations over time.
- **Tables**: parameters, reference points and the time series, each downloadable as csv.

Estimates are the posterior mode with 95% intervals. Check the fit (step 6) before relying on them.

## 6. Check the fit
| Check | What it asks | Warning sign |
|---|---|---|
| Convergence | did the optimiser reach a proper mode with a positive-definite Hessian? | convergence other than ok |
| Residuals and runs tests | are residuals random around zero? | trends over time, long runs on one side |
| Residual tests (OSA) | bias, autocorrelation, normality of one-step-ahead residuals | tests failed |
| Process deviations | do the process deviations wander around zero? | long runs above or below zero |
| Prior vs posterior | how much did the data change each prior? | posterior almost equal to the prior |
| Retrospective | do estimates shift consistently as years are removed? | Mohn's rho of B/Bmsy outside −0.15 to 0.2 (the range used by `jb3_weights()`) |
| Hindcast | can the model predict index values it has not seen? (from the retrospective peels) | MASE above 1 (worse than a naive forecast) |

Pass and Check use the thresholds in the JABBA3 user guide; Check means look more closely, not that the model is wrong. Retrospective and hindcast analyses share one set of refits (peels), run when either button is pressed: each peel removes the last 1 to n years of data, and its one-year projection predicts the index in the first removed year. A refit is needed only for a different number of peels. The hindcast plot shows the 95% intervals of the observations (from the total observation SD of the fit) by default. On bigeye, the MASE from the peels agrees within 0.02 with `jb3_hindcast()`, which refits with only the index removed. Residual tests check the error assumptions; they can miss structural problems such as an omitted lag.

## 7. Compare runs
Each run is kept with its settings, and the table lists what changed from the run before. The bin symbol removes a run (not the run shown). Settings carry over between runs, so a sensitivity run only needs the changed setting. Selected runs can be plotted together.

An **ensemble** combines converged runs into one result, so advice reflects uncertainty about model choices as well as about the data. Weights are equal, or score-based: runs that pass the runs tests and residual checks (and, where run for every selected run, the retrospective and hindcast checks) get more weight. The ensemble can be used in Forecast.

## 8. Stock status
- **Trajectories (advice plot)**: B/Bmsy, F/Fmsy and catch with their uncertainty (`jbplot_advice()`). The threshold Bthr (default 0.5 Bmsy) and the limit Blim (default 0.3 Bmsy) can be shown or hidden and changed; bands are nested 60% and 90% (JABBA style) or 95%; the last year of F and catch can be dropped; panels stacked or side by side.
- **Kobe plot**: B/Bmsy against F/Fmsy with the stock path and the uncertainty in a chosen year, as points with 50/80/95% contours or as filled regions (`jbplot_kobe()`); or the biplot with the zones of a hockey-stick harvest control rule (`jbplot_biplot()`, target 0.8 Fmsy and threshold 0.2 Bmsy by default).

## 9. Forecast
- **Projections**: scenarios of fishing mortality relative to Fmsy or of constant catch (TAC), over a chosen number of years, with the years between the data and the first scenario year (default 1), and the threshold (default 0.5 Bmsy) and limit (default 0.3 Bmsy). The plot can be stacked (3 rows) or side by side (1 × 3, normal or taller).
- **Kobe II matrix**: the probability of meeting management objectives for each scenario and year, in ICCAT, IOTC, GFCM or ICES style.
- **Harvest control rule**: fishing at the target F while biomass is above the trigger, reduced in a straight line below it. The advised catch is a lower percentile of the catch the rule gives (the ICES rule uses the 35th percentile).

Projections carry the model uncertainty forward, so results are probabilities, not single numbers. As with any data-limited assessment, they should support management decisions, not be their only basis.
