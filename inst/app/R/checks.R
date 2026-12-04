# Step 5: Check the fit

checks_ui <- function() {
  tagList(
    about_box(
      p("Check the fit asks whether the results can be trusted: whether the model converged, whether the residuals behave as the model assumes,
        how much the data changed each prior, whether estimates are stable as years are added (retrospective analysis),
        and whether the model can predict data it has not seen (hindcast). Retrospective and hindcast analyses refit the model several times, so they run only when their button is pressed.")),
    uiOutput("chk_empty"),
    tabsetPanel(id = "checks_tabs",
      tabPanel("Summary",
        fluidRow(box(width = 12, title = "Summary of checks", tableOutput("chk_summary"),
          p(class = "note", "Pass and Check use the thresholds in the JABBA3 user guide. Check means look more closely, not that the model is wrong.")))),
      tabPanel("Convergence",
        fluidRow(box(width = 12, title = "Did the model converge?", uiOutput("chk_conv_tier"), tableOutput("chk_conv")))),
      tabPanel("Residuals",
        fluidRow(box(width = 12, title = "Residuals by index", plot_dl("chk_resid", 360),
          p(class = "note", "Residual = observed minus predicted (log scale). Patterns over time suggest the model misses a trend in the data."))),
        fluidRow(box(width = 12, title = "Runs tests", plot_dl("chk_runs", 360),
          p(class = "note", "Tests whether residuals fall randomly above and below zero; long runs on one side suggest a pattern the model misses."))),
        fluidRow(box(width = 12, title = "Residual tests", plot_dl("chk_spdiags", 420), tableOutput("chk_diags"),
          p(class = "note", "Bias (t-test), autocorrelation (Ljung-Box), and normality (Shapiro-Wilk) on one-step-ahead (OSA) residuals, which the JABBA3 guide recommends for testing.
            Residual tests check the error assumptions; they can miss structural problems such as an omitted lag."))),
        fluidRow(box(width = 12, title = "Process deviations", plot_dl("chk_procdev", 340),
          p(class = "note", "Log-scale process deviations over time with 95% intervals (and the process SD with depletion-dependent process error).
            Long runs above or below zero suggest the production function misses part of the dynamics, for example a production lag or a regime shift.")))),
      tabPanel("Prior vs posterior",
        fluidRow(box(width = 12, title = "Prior and posterior",
          p("Compares each prior (what was assumed) with the posterior (the estimate after seeing the data). If the two are almost the same, the data carry little information on that parameter and the result mostly repeats the prior."),
          plot_dl("chk_pp", 440),
          tableOutput("chk_pp_guide")))),
      tabPanel("Retrospective",
        fluidRow(box(width = 12, title = "Retrospective analysis",
          p("Refits the model several times, each time removing the last year of data (a peel), to see whether estimates shift consistently as data are added. The same peels give the hindcast."),
          fluidRow(column(3, numericInput("rt_n", "Number of years to remove (peels)", 5, min = 2, max = 10)),
                   column(3, br(), actionButton("rt_run", "Run retrospective", class = "btn-primary"))),
          uiOutput("rt_out")))),
      tabPanel("Hindcast",
        fluidRow(box(width = 12, title = "Hindcast cross-validation",
          p("Predicts each index one year ahead of the data, to test how well the model predicts new data. It uses the retrospective peels: each peel's fit, ending one to n years before the last year, projects the stock one year ahead and predicts that year's index. Running the retrospective or the hindcast gives both; a refit is needed only for a different number of peels."),
          fluidRow(column(3, numericInput("hc_n", "Number of years to remove", 5, min = 2, max = 10)),
                   column(3, br(), actionButton("hc_run", "Run hindcast", class = "btn-primary")),
                   column(4, br(), checkboxInput("hc_ci", "Show 95% intervals of the observations", TRUE))),
          uiOutput("hc_out"))))
    )
  )
}

checks_server <- function(input, output, session, rv, r) {

  output$chk_empty <- renderUI(step_empty(rv))

  cur_run <- reactive({ req(length(rv$runs) > 0, rv$cur > 0); rv$runs[[rv$cur]] })

  diags <- reactive(tryCatch(jb3_diags(r$fit()), error = function(e) NULL))

  rho_lim <- c(-0.15, 0.2)   # range used by jb3_weights() [threshold to confirm with Henning]

  output$chk_summary <- renderTable({
    run <- cur_run(); fit <- run$fit
    pf <- function(x) if (is.na(x)) "Not available" else if (x) "Pass" else "Check"
    dg <- diags()
    rows <- list(c("Convergence", if (fit$convergence$tier == "ok") "Pass" else "Check", fit$convergence$tier, "Convergence"))
    if (!is.null(dg)) for (i in seq_len(nrow(dg)))
      rows[[length(rows) + 1]] <- c(paste("Residual tests,", dg$index[i]), pf(!dg$flag[i]),
                                    sprintf("runs p = %.2f", dg$runs.p[i]), "Residuals")
    rt <- run$retro
    rows[[length(rows) + 1]] <- if (is.null(rt)) c("Retrospective pattern (Mohn's rho, B/Bmsy)", "Not run", "", "Retrospective") else {
      v <- rt$rho$rho[rt$rho$quant == "B/Bmsy"]
      c("Retrospective pattern (Mohn's rho, B/Bmsy)", pf(v >= rho_lim[1] && v <= rho_lim[2]), fmt(v, 2), "Retrospective") }
    hc <- run$hindcast
    rows[[length(rows) + 1]] <- if (is.null(hc)) c("Prediction skill (MASE)", "Not run", "", "Hindcast") else {
      m <- hc$mase$MASE
      c("Prediction skill (MASE)", pf(all(m < 1, na.rm = TRUE)), paste(fmt(m, 2), collapse = ", "), "Hindcast") }
    out <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
    names(out) <- c("Check", "Result", "Value", "Where to look")
    out
  })

  output$chk_conv_tier <- renderUI({
    t <- r$fit()$convergence$tier
    div(class = if (t == "ok") "infobox" else "warnbox", tags$strong("Verdict: ", t), " (ok: Newton decrement below 0.001; warning: up to 0.1; fail: above 0.1 or Hessian not positive definite).")
  })
  output$chk_conv <- renderTable(jb3_convergence(r$fit()))

  rplot("chk_resid", jbplot_residuals(r$fit()))
  rplot("chk_runs", jbplot_runs(r$fit()))
  rplot("chk_spdiags", jbplot_spdiags(r$fit()))
  rplot("chk_procdev", jbplot_procdev(r$fit()))
  output$chk_diags <- renderTable({ req(diags()); diags() }, digits = 3)

  # Retrospective and hindcast are stored with the run, so they are kept when switching runs
  store <- function(what, val) { runs <- rv$runs; runs[[rv$cur]][[what]] <- val; rv$runs <- runs }

  # One set of peels serves both: the retrospective refits, and the hindcast
  # derived from them. Refits are needed only for a different number of peels.
  run_peels <- function(n) {
    run <- cur_run()
    withProgress(message = sprintf("Refitting with the last 1 to %d years removed (retrospective and hindcast).", n), value = 0.5, {
      rt <- tryCatch(jb3_retro(run$fit, n = n), error = function(e) e)
      if (inherits(rt, "error")) { showNotification(paste("Retrospective failed:", conditionMessage(rt)), type = "error", duration = 12); return() }
      hc <- tryCatch(hindcast_from_retro(run$fit, rt), error = function(e) e)
    })
    runs <- rv$runs; runs[[rv$cur]]$retro <- rt
    if (inherits(hc, "error")) showNotification(paste("Hindcast failed:", conditionMessage(hc)), type = "error", duration = 12)
    else runs[[rv$cur]]$hindcast <- hc
    rv$runs <- runs
    updateNumericInput(session, "rt_n", value = n); updateNumericInput(session, "hc_n", value = n)
  }
  have_peels <- function(n) { rt <- cur_run()$retro; !is.null(rt) && length(rt$fits) - 1 == n }

  observeEvent(input$rt_run, {
    if (have_peels(input$rt_n)) { showNotification("Already run with this number of peels.", type = "message"); return() }
    run_peels(input$rt_n)
  })

  output$rt_out <- renderUI({
    rt <- cur_run()$retro
    if (is.null(rt)) return(p(class = "note", "Not run yet for this run."))
    tagList(plot_dl("chk_retro", 420), tableOutput("chk_rho"),
      p(class = "note", "Mohn's rho: the average relative change in the final-year estimate as years are removed. [Threshold to confirm with Henning.] The ensemble weighting in JABBA3 treats Mohn's rho of B/Bmsy between -0.15 and 0.2 as acceptable."))
  })
  rplot("chk_retro", { rt <- cur_run()$retro; req(rt); jbplot_retro(rt) })
  output$chk_rho <- renderTable({ rt <- cur_run()$retro; req(rt)
    data.frame(Quantity = rt$rho$quant, `Mohn's rho` = round(rt$rho$rho, 3), check.names = FALSE) })

  observeEvent(input$hc_run, {
    if (have_peels(input$hc_n)) { showNotification("Already run with this number of peels.", type = "message"); return() }
    run_peels(input$hc_n)
  })

  output$hc_out <- renderUI({
    hc <- cur_run()$hindcast
    if (is.null(hc)) return(p(class = "note", "Not run yet for this run. The hindcast uses the retrospective peels: running either one gives both."))
    tagList(plot_dl("chk_hc", 420), tableOutput("chk_mase"),
      p(class = "note", "MASE below 1: the model predicts better than assuming no change from the previous year."))
  })
  rplot("chk_hc", {
    hc <- cur_run()$hindcast; req(hc)
    g <- jbplot_hcxval(hc, nyears = hc$n)
    if (isTRUE(input$hc_ci)) g <- hcxval_add_ci(g, cur_run()$fit, hc)
    g
  })
  output$chk_mase <- renderTable({ hc <- cur_run()$hindcast; req(hc)
    data.frame(Index = hc$mase$index, MASE = round(hc$mase$MASE, 3), `Years evaluated` = as.integer(hc$mase$n.eval), check.names = FALSE) })

  rplot("chk_pp", jbplot_priorpost(r$fit()))
  output$chk_pp_guide <- renderTable(data.frame(
    What = c("Posterior same as prior", "Posterior at the edge of the prior"),
    `Warning sign` = c("The two curves almost overlap", "The posterior peak is pushed against one side of the prior"),
    `What it means` = c("The data carry little information on this parameter; consider other prior values as sensitivity runs",
                        "Prior and data disagree; revisit the prior, the data, and the model"),
    check.names = FALSE))
}
