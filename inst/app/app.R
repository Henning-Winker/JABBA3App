# JABBA3 Shiny app: entry point. Start it with JABBA3App::run_app().
# Shiny loads every file in the R/ folder next to this file before it runs,
# so the functions defined there (one file per step) are available here.

library(shiny)
library(shinydashboard)
library(ggplot2)
library(JABBA3)

ui <- dashboardPage(
  skin = "blue",
  dashboardHeader(title = "JABBA3", titleWidth = 280),
  app_sidebar(),
  app_body()
)

server <- function(input, output, session) {
  # rv holds the app's shared state (data, life history, saved runs, which run is shown)
  rv <- reactiveValues(raw = NULL, long = NULL, files = NULL, selection = NULL, source = "none", file_name = "",
                       lhd = NULL,          # values derived from life history (Calculate button)
                       status = NULL,       # status priors added by the user
                       trend = NULL, joint = NULL,   # common trend and joint index (Explore data)
                       runs = list(), cur = 0, loaded_run = NULL,
                       ens = NULL,          # ensemble of runs (Compare runs)
                       explored = FALSE)

  # r holds the reactive objects (data object, priors, model, snapshot, ...) used by several steps
  r <- make_reactives(input, rv)

  guide_server(input, output, session, rv, r)
  setup_server(input, output, session, rv, r)
  explore_server(input, output, session, rv, r)
  priors_server(input, output, session, rv, r)
  model_server(input, output, session, rv, r)
  run_server(input, output, session, rv, r)
  results_server(input, output, session, rv, r)
  checks_server(input, output, session, rv, r)
  compare_server(input, output, session, rv, r)
  status_server(input, output, session, rv, r)
  forecast_server(input, output, session, rv, r)
}

shinyApp(ui, server)
