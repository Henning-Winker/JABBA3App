# Step 3: Model setup, in three tabs: Priors (priors.R), Settings, Summary

model_ui <- function() {
  row <- function(name, tipx, ctrl, src) tags$tr(tags$td(tags$strong(name), " ", if (!is.null(tipx)) tip(tipx)), tags$td(ctrl), tags$td(class = "src", src))
  cvin <- function(id, val) div(style = "display:flex; gap:6px; align-items:center;", span("CV"), numericInput(id, NULL, val, min = 0.01, step = 0.05, width = "90px"))
  tagList(
    about_box(
      p("Model setup has three tabs. ", tags$strong("Priors"), " starts from life history and follows the chain shape (Bmsy/K) → r → Hmsy = r/m → process error, then K, the starting biomass and optional status priors.
        ", tags$strong("Settings"), " fixes the model structure: the starting point (Standard JABBA or the lag + persistent process error), catch error and observation error.
        ", tags$strong("Summary"), " shows every prior and setting of the next run on one page, with medians and CVs."),
      p("Every prior has a median and a CV, prefilled with the default and editable. After the run, Check the fit › Prior vs posterior shows how much the data changed each prior.")),
    tabsetPanel(id = "setup3_tabs",
      tabPanel("Priors", priors_tab_ui()),
      tabPanel("Settings",
        fluidRow(box(width = 12, title = "Model structure",
          tags$table(class = "settab",
            tags$thead(tags$tr(tags$th("Setting"), tags$th("Value"), tags$th("Source"))),
            tags$tbody(
              row("Starting point",
                  tagList(tags$strong("Standard JABBA"), " (default): no lag and independent process error, as in JABBA. ",
                          tags$strong("Recommended"), ": a production lag at the age at maturity with persistent (AR(1)) process error, which the JABBA3 manuscript found removed optimistic bias in simulations; use as a sensitivity run and compare in Compare runs. Tier 1 and Tier 2 workflows are under Advanced options."),
                  selectInput("mo_start", NULL, c("Standard JABBA (default)" = "std", "Recommended (lag + persistent process error)" = "rec"), selected = "std", width = "320px"),
                  "Fills in the lag and persistence"),
              row("Production lag (years)",
                  "Years between birth and contributing to production; production in a year depends on biomass this many years earlier. From life history: the age at 50% maturity, rounded.",
                  uiOutput("mo_lag_ui"), textOutput("mo_lag_src_txt")),
              row("Persistence, ρ",
                  tagList("How strongly good or bad years carry over into the next (0 = independent, near 1 = strongly persistent). From life history: from generation time (jb3_rho_gt).",
                          " Guidance by generation time: up to 3 years, 0.3 to 0.4; 3 to 6 years, 0.6; 6 to 10 years, 0.75; over 10 years, 0.8 (jb3_rho_table)."),
                  uiOutput("mo_rho_ui"), textOutput("mo_rho_src_txt")),
              row("Process error before the first index",
                  tagList(tags$strong("All years"), " (default): process error from the first catch year. ",
                          tags$strong("Deterministic"), ": no process error before the first index year, so the early biomass follows the ",
                          "production function and the catch alone, from the starting biomass prior; as JABBA's proc.dev.all = FALSE, used for ",
                          "South Atlantic swordfish in the JABBA paper (Winker et al. 2018). Use with a long catch series that starts well before the ",
                          "indices, where early process deviations are not informed by data and can produce spurious early dynamics. ",
                          tags$strong("Ramp"), ": the process-error SD rises linearly from near zero (up to the first year) to full (from the second year), ",
                          "as the SS3 recruitment bias ramp."),
                  div(style = "display:flex; gap:8px; align-items:center; flex-wrap:wrap;",
                      selectInput("mo_pestart", NULL, c("All years (default)" = "all", "Deterministic before the first index" = "index",
                                                        "Ramp" = "ramp"), width = "290px"),
                      conditionalPanel("input.mo_pestart == 'ramp'",
                        div(style = "display:flex; gap:8px; align-items:center;",
                            span("from"), numericInput("mo_ramp1", NULL, NA, step = 1, width = "95px"),
                            span("to"), numericInput("mo_ramp2", NULL, NA, step = 1, width = "95px")))),
                  textOutput("mo_pestart_txt")),
              row("Fishing mortality",
                  tagList(tags$strong("Catch-conditioned"), " (default, as JABBA): the harvest rate follows from the catch each year. ",
                          tags$strong("Random walk"), ": the log harvest rate follows a random walk with SD sdf, estimated with a lognormal prior, from the first index year or in all years (SPiCT-like); smooth F helps identify the scale K when the data say little about it. Use with catch error on."),
                  div(style = "display:flex; gap:8px; align-items:center; flex-wrap:wrap;",
                      selectInput("mo_frw", NULL, c("Catch-conditioned (default)" = "gaps", "Random walk from the first index year" = "index",
                                                    "Random walk, all years (SPiCT-like)" = "all"), width = "300px"),
                      conditionalPanel("input.mo_frw != 'gaps'",
                        div(style = "display:flex; gap:8px; align-items:center;",
                            span("sdf median"), numericInput("mo_sdf_med", NULL, 0.3, min = 0.01, step = 0.05, width = "90px"),
                            cvin("mo_sdf_cv", 1.3)))),
                  "jb3_model(frw = ), jb3_priors(sdf = )"),
              row("Catch error",
                  "On by default (SD 0.1, about 10%): use when reported catch is uncertain, for example unreported, misreported, or reconstructed early catch. Switch off only when catch is known exactly, as in simulation testing.",
                  div(style = "display:flex; gap:8px;",
                      selectInput("mo_cerr", NULL, c("On" = "on", "Off" = "off"), width = "90px"),
                      conditionalPanel("input.mo_cerr == 'on'", numericInput("mo_sdc", NULL, 0.1, min = 0.01, step = 0.05, width = "100px"))),
                  "JABBA default"),
              row("Draws for intervals",
                  "Number of random draws used for intervals, the Kobe plot, and projections.",
                  numericInput("mo_ndraws", NULL, 1000, min = 200, max = 5000, step = 100, width = "120px"),
                  "Default"))))),
        fluidRow(box(width = 12, title = "Observation error of the indices",
          tags$table(class = "settab",
            tags$thead(tags$tr(tags$th("Setting"), tags$th("Value"), tags$th("Note"))),
            tags$tbody(
              row("Error form",
                  tagList(tags$strong("Additive"), " (default, as JABBA): total SD = sqrt(se² + extra SD²), so the input standard errors set a floor and the model can add variance on top. ",
                          tags$strong("SPiCT form"), ": SD = sdi × se, so the standard errors only weight years against one another and the model estimates the overall level sdi; use when supplied standard errors are unreliable, or to compare with a SPiCT assessment."),
                  selectInput("mo_obs", NULL, c("Additive (default)" = "additive", "SPiCT form" = "spict"), width = "200px"),
                  "JABBA default"),
              row("Additional variance",
                  "Estimate (default): one extra SD per index (or variance group) is estimated on top of the input standard errors. Fixed: only the input standard errors (with the minimum below) are used, as JABBA with fixed.obsE and sigma.est = FALSE.",
                  tagList(conditionalPanel("input.mo_obs == 'additive'",
                    selectInput("obs_sdi", NULL, c("Estimate (default)" = "est", "Fixed: input SEs only" = "fixed"), width = "200px")),
                    conditionalPanel("input.mo_obs == 'spict'", span(class = "src", "SPiCT form: the level sdi is always estimated"))),
                  conditionalPanel("input.mo_obs == 'additive'", "jb3_model(sdi.est = )")),
              row("Minimum observation SD",
                  "A floor on the observation SD of each index value. JABBA default: 0.001 when standard errors are supplied, 0.1 without. Raise it (for example to 0.1 or 0.2) to stop an index with very small standard errors from dominating the fit.",
                  div(style = "display:flex; gap:8px; align-items:center;",
                      selectInput("obs_semin_src", NULL, c("JABBA default" = "default", "Enter value" = "manual"), width = "150px"),
                      conditionalPanel("input.obs_semin_src == 'manual'", numericInput("obs_semin", NULL, 0.1, min = 0, step = 0.05, width = "90px"))),
                  "jb3_model(se.min = )"),
              row("Prior on the observation SD (SPiCT form)",
                  "Off by default (flat on log sdi). On: a lognormal prior on sdi for all indices, with the median and CV entered, as SPiCT's logsdi.",
                  tagList(conditionalPanel("input.mo_obs != 'spict'", span(class = "src", "only with the SPiCT form")),
                  conditionalPanel("input.mo_obs == 'spict'",
                    div(style = "display:flex; gap:8px; align-items:center;",
                        selectInput("obs_sdi_prior", NULL, c("Off (default)" = "off", "On" = "on"), width = "120px"),
                        conditionalPanel("input.obs_sdi_prior == 'on'",
                          div(style = "display:flex; gap:8px; align-items:center;",
                              span("Median"), numericInput("obs_sdi_med", NULL, 0.2, min = 0.001, step = 0.05, width = "90px"),
                              cvin("obs_sdi_cv", 0.5)))))),
                  conditionalPanel("input.mo_obs == 'spict'", "jb3_priors(sdi = )")))))),
        fluidRow(column(12, tags$details(class = "box adv", style = "border-top-color:#f39c12; padding:10px 16px;",
          tags$summary("Advanced options"),
          div(style = "margin-top:10px;",
            div(class = "warnbox", tags$strong("For experienced users only. "),
                "Change an advanced option only with a specific reason, one at a time, as a new run, and compare it with the previous run in Compare runs."),
            fluidRow(
              column(6, checkboxInput("mo_rw", "Random-walk process error", FALSE),
                        checkboxInput("mo_dyn", "Depletion-dependent process error", FALSE),
                        p(class = "note", "To estimate the shape, set a CV on Bmsy/K in Priors; for a prior on q, see Priors › Scale and starting biomass.")),
              column(6, textInput("mo_setsq", "Catchability groups (one number per index, e.g. 1, 1, 2)", ""),
                        textInput("mo_setsvar", "Variance groups (one number per index)", ""),
                        p(class = "note", "Blank: one group per index.")))))))),
      tabPanel("Summary",
        fluidRow(box(width = 12, title = "Priors of the next run", uiOutput("sum_priors"),
          p(class = "note", "Lognormal priors as median (CV). One-sided K: flat below the median, CV on the upper side."))),
        fluidRow(box(width = 12, title = "Settings of the next run", uiOutput("sum_settings"))))
    )
  )
}

model_server <- function(input, output, session, rv, r) {

  ro <- function(txt) span(class = "fixedval", txt)
  src_select <- function(id) selectInput(id, NULL, c("From life history" = "lh", "Enter manually" = "manual"),
                                         selected = isolate(input[[id]]) %||% "lh", width = "170px")

  output$mo_lag_ui <- renderUI({
    if (identical(input$mo_start, "std")) return(ro("0 (no lag)"))
    div(style = "display:flex; gap:8px; align-items:center;", src_select("mo_lag_src"), uiOutput("mo_lag_val"))
  })
  output$mo_lag_val <- renderUI({
    if (identical(input$mo_lag_src, "manual"))
      return(numericInput("mo_lag", NULL, isolate(if (r$lhd_ok()) rv$lhd$lag else 1), min = 0, max = 15, step = 1, width = "90px"))
    if (!r$lhd_ok()) return(span(class = "src", "Calculate life history in Priors first."))
    ro(rv$lhd$lag)
  })
  output$mo_lag_src_txt <- renderText(if (identical(input$mo_start, "std")) "Standard JABBA" else
    if (identical(input$mo_lag_src, "manual")) "Entered manually" else "Life history (age at maturity)")

  output$mo_rho_ui <- renderUI({
    if (identical(input$mo_start, "std")) return(ro("0 (independent)"))
    div(style = "display:flex; gap:8px; align-items:center;", src_select("mo_rho_src"), uiOutput("mo_rho_val"))
  })
  output$mo_rho_val <- renderUI({
    if (identical(input$mo_rho_src, "manual"))
      return(numericInput("mo_rho", NULL, isolate(if (r$lhd_ok()) rv$lhd$rho else 0.75), min = 0, max = 0.99, step = 0.05, width = "90px"))
    if (!r$lhd_ok()) return(span(class = "src", "Calculate life history in Priors first."))
    ro(fmt(rv$lhd$rho, 2))
  })
  output$mo_rho_src_txt <- renderText(if (identical(input$mo_start, "std")) "Standard JABBA" else
    if (identical(input$mo_rho_src, "manual")) "Entered manually" else "Life history (generation time)")

  # default ramp years: first catch year to first index year
  observeEvent(list(input$mo_pestart, rv$long), {
    req(identical(input$mo_pestart, "ramp"), rv$long)
    if (is.na(num_or_na(input$mo_ramp1))) updateNumericInput(session, "mo_ramp1", value = min(rv$long$year[rv$long$type == "Catch"]))
    if (is.na(num_or_na(input$mo_ramp2))) updateNumericInput(session, "mo_ramp2", value = min(rv$long$year[rv$long$type == "Index"]))
  })
  output$mo_pestart_txt <- renderText({
    fi <- if (!is.null(rv$long)) min(rv$long$year[rv$long$type == "Index"]) else NA
    switch(input$mo_pestart %||% "all", all = "JABBA default",
           index = if (is.finite(fi)) paste0("jb3_model(start = \"index\"): deterministic before ", fi) else "jb3_model(start = \"index\")",
           ramp = "jb3_model(pe.ramp = )")
  })

  # ---- Summary tab ----
  cvtxt <- function(ls) paste0("CV ", fmt(ls2cv(ls), 2))

  output$sum_priors <- renderUI({
    if (is.null(rv$long)) return(div(class = "infobox", "Load data in step 1 first."))
    pr <- tryCatch(r$priors(), error = function(e) e)
    if (inherits(pr, "error")) return(div(class = "warnbox", paste("Priors not ready:", conditionMessage(pr))))
    maxc <- pr$maxC.value
    rp <- r$r_prior(); sp <- r$sdb_prior()
    bk_sub <- if (r$m_est()) paste0("estimated: prior on m (", cvtxt(cv2ls(r$m_cv())), ")") else "fixed"
    onesided <- r$K_src() %in% c("lh", "half8")
    b1 <- if (!is.null(r$prior_args()$bbmsyinit)) list(lab = "B1/Bmsy", v = r$prior_args()$bbmsyinit) else list(lab = "B1/K", v = pr$bkinit)
    boxes <- list(
      mini_box("r", fmt(rp[1]), paste0("(", cvtxt(rp[2]), ") ", if (r$r_src() == "lh") "m × Leslie r / 2" else "entered")),
      mini_box("Bmsy/K", fmt(r$BmsyK(), 3), bk_sub),
      mini_box("Shape m", fmt(r$m(), 3), c(schaefer = "Schaefer", pella = "Pella-Tomlinson", fox = "Fox")[[r$shape()]]),
      mini_box("Hmsy = r / m", fmt(r$hmsy()), "harvest rate at MSY"),
      mini_box("Process error SD", fmt(sp[1]), paste0("(", cvtxt(sp[2]), ") ", if (identical(input$pr_sdb_src, "manual")) "entered" else paste0("from Hmsy, σR ", fmt(r$sigR(), 2)))),
      mini_box("Persistence ρ", fmt(r$rho(), 2), if (identical(input$mo_start, "std")) "Standard JABBA" else "Recommended"),
      mini_box("Production lag", paste(fmt(r$lag()), "years"), if (identical(input$mo_start, "std")) "Standard JABBA" else "age at maturity"),
      mini_box("K", fmt(pr$K[["median"]]), paste0("(", cvtxt(pr$K[["log.sd"]]), ") ", fmt(pr$K[["median"]] / maxc, 2), " × max catch, ", if (onesided) "one-sided" else "two-sided")),
      mini_box(b1$lab, fmt(b1$v[[1]], 2), paste0("(", cvtxt(b1$v[[2]]), ")")),
      mini_box("Catchability q", "flat", "on log q"))
    if (r$obs() == "spict" && !is.null(r$prior_args()$sdi)) {
      s <- r$prior_args()$sdi
      boxes <- c(boxes, list(mini_box("Observation SD, sdi", fmt(s[1], 2), paste0("(", cvtxt(s[2]), ") SPiCT form"))))
    }
    if (!is.null(rv$status) && nrow(rv$status)) {
      lab <- c(bbmsy = "B/Bmsy", bk = "B/K", ffmsy = "F/Fmsy")
      for (i in seq_len(nrow(rv$status)))
        boxes <- c(boxes, list(mini_box(paste(lab[[rv$status$type[i]]], as.integer(rv$status$year[i])), fmt(rv$status$median[i], 2),
                                        paste0("(CV ", fmt(rv$status$cv[i], 2), ") status prior"))))
    }
    div(boxes)
  })

  output$sum_settings <- renderUI({
    a <- r$model_args()
    obs <- if (a$obs.error == "spict") "SPiCT form" else if (isFALSE(a$sdi.est)) "additive, input SEs only" else "additive, extra SD estimated"
    div(
      mini_box("Starting point", if (identical(input$mo_start, "std")) "Standard JABBA" else "Recommended"),
      mini_box("Process error", switch(input$mo_pestart %||% "all", all = "all years", index = "from first index",
                                       ramp = paste0("ramp ", input$mo_ramp1, "-", input$mo_ramp2)), "before the first index"),
      mini_box("Catch error", if (a$catch.error) paste("SD", fmt(a$sdc, 2)) else "off"),
      mini_box("Observation error", obs, if (is.null(a$se.min)) "minimum SD: JABBA default" else paste("minimum SD", fmt(a$se.min, 2))),
      mini_box("Fishing mortality", c(gaps = "catch-conditioned", index = "random walk from first index year", all = "random walk, all years")[[input$mo_frw %||% "gaps"]],
               if (!identical(input$mo_frw %||% "gaps", "gaps")) paste0("sdf ", fmt(num_or_na(input$mo_sdf_med), 2), " (CV ", fmt(num_or_na(input$mo_sdf_cv), 2), ")")),
      mini_box("Draws", fmt(num_or_na(input$mo_ndraws), 4)))
  })
}
