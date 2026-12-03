# JABBA3 Shiny app

A step-by-step Shiny app for the JABBA3 Bayesian surplus production model. The model itself comes from Henning Winker's JABBA3 package (github.com/Henning-Winker/JABBA3), which the app installs as a dependency; this repository contains only the app.

## Set up (once)

1. Download or clone this repository, and open `JABBA3shinyAapp.Rproj` in RStudio.
2. In the R console, install the app's dependencies, including JABBA3 from GitHub:

```r
install.packages("remotes")   # only if remotes is not yet installed
remotes::install_deps(".")
```

## Run

Open `app.R` and click **Run App**.

## Update JABBA3

When a new version of JABBA3 is released, reinstall it and restart R:

```r
remotes::install_github("Henning-Winker/JABBA3")
```

## Files

- `app.R`: entry point.
- `DESCRIPTION`: the packages the app needs, with JABBA3 installed from Henning Winker's GitHub.
- `R/`: one file per part, loaded automatically by Shiny: `ui.R` (layout), `helpers.R` (shared functions), `setup.R`, `explore.R`, `priors.R`, `model.R`, `run.R`, `results.R`, `checks.R`, `compare.R`, and `forecast.R`.
- `templates/`: data and life-history templates, with Atlantic bigeye tuna example files, offered for download in Setup.

## Example data

Atlantic bigeye tuna (ICCAT), from the `iccat` dataset in JABBA3. Life-history values are the approximate bigeye biology given in the JABBA3 user guide (Selex chapter), which the guide describes as illustrative.
