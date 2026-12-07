# Step 3, Model setup > Priors: life history, then the chain shape (Bmsy/K) -> r -> Hmsy = r/m ->
# process error, then K, B1/K and status priors. Every prior has a median and a CV (prefilled, editable).

priors_tab_ui <- function() {
  # One row of a prior table: name and (i), median, uncertainty, note
  row <- function(name, tipx, med, unc, note) tags$tr(tags$td(tags$strong(name), " ", tip(tipx)), tags$td(med), tags$td(unc), tags$td(class = "src", note))
  head4 <- tags$thead(tags$tr(tags$th("Prior"), tags$th("Median"), tags$th("Uncertainty"), tags$th("")))
  cvin <- function(id, val, step = 0.05) div(style = "display:flex; gap:6px; align-items:center;", span("CV"),
    numericInput(id, NULL, val, min = 0.01, step = step, width = "90px"))
  ro <- function(id) span(class = "fixedval", textOutput(id, inline = TRUE))

  tagList(
    # ---- 1 life history ----
    fluidRow(box(width = 12, title = "1. Life history",
      p(class = "note", "Fields marked * are required. Values can be typed in, or read from a completed life-history template.
        Ticking Use example data in step 1 fills in approximate bigeye values from the JABBA3 user guide (illustrative only)."),
      fluidRow(
        column(6, fileInput("lh_file", "Upload life-history template (.csv)", accept = ".csv")),
        column(6, div(style = "margin-top:25px;",
          downloadButton("dl_lh_template", "Download blank template", class = "btn-sm"),
          downloadButton("dl_lh_example", "Example (bigeye)", class = "btn-sm"),
          downloadButton("dl_lh_example_monk", "Example (monk, Lophius vomerinus)", class = "btn-sm")))),
      uiOutput("lh_file_msg"),
      fluidRow(
        column(3, numericInput("lh_linf", "Linf, asymptotic length (cm) *", NA, min = 0)),
        column(3, numericInput("lh_k", "k, growth rate (per year) *", NA, min = 0)),
        column(3, numericInput("lh_t0", "t0 (years)", -0.5)),
        column(3, numericInput("lh_M", "M, natural mortality (per year) *", NA, min = 0))),
      fluidRow(
        column(3, numericInput("lh_L50", "L50, length at 50% maturity (cm) *", NA, min = 0)),
        column(3, numericInput("lh_L95", "L95, length at 95% maturity (cm)", NA, min = 0)),
        column(3, numericInput("lh_a", "a (weight-length) *", NA, min = 0)),
        column(3, numericInput("lh_b", "b (weight-length) *", NA, min = 0))),
      fluidRow(
        column(3, numericInput("lh_h", "Steepness, h", 0.7, min = 0.2, max = 1, step = 0.05)),
        column(3, numericInput("lh_amax", "Maximum age (years)", NA, min = 1)),
        column(6, div(style = "margin-top:25px;", actionButton("lh_calc", "Calculate", class = "btn-primary")))),
      p(class = "note", "Blank optional fields take the JABBA3 defaults: t0 = -0.5, L95 = L50 + 0.2 Linf, steepness 0.7, and maximum age where 1% of a cohort survives.
        Lengths in cm and a, b for weight in kg from length in cm. Sources: FishBase, SeaLifeBase, FishLife, regional assessments."),
      uiOutput("lh_warn"),
      uiOutput("lh_derived"))),

    # ---- 2 shape, r, Hmsy ----
    fluidRow(box(width = 12, title = "2. Productivity: shape, r and Hmsy",
      p(class = "note", "The r prior depends on the shape: for the same harvest rate at MSY, r = m × Hmsy, where m follows from Bmsy/K.
        Hmsy = r / m is the common currency: it sets the process error prior below, whatever the shape."),
      tags$table(class = "settab", head4, tags$tbody(
        row("Bmsy/K (shape)",
            "Where production peaks, as a fraction of K. 0.4 is the JABBA3 default (Pella-Tomlinson, m ≈ 1.19; Thorson et al. 2012); Schaefer peaks at 0.5 (m = 2), Fox at 0.37 (m = 1). Fixed by default; a CV places a lognormal prior on m so the shape is estimated (not for Fox).",
            div(style = "display:flex; gap:8px; align-items:center;",
                selectInput("pr_bk", NULL, c("0.4 (default)" = "0.4", "Schaefer (0.5)" = "schaefer", "Fox (0.37)" = "fox", "Enter manually" = "manual"), width = "170px"),
                conditionalPanel("input.pr_bk == 'manual'", numericInput("pr_bk_val", NULL, 0.4, min = 0.05, max = 0.95, step = 0.01, width = "90px"))),
            conditionalPanel("input.pr_bk != 'fox'",
              div(style = "display:flex; gap:8px; align-items:center;",
                selectInput("pr_bk_unc", NULL, c("Fixed (default)" = "fixed", "With CV" = "cv"), width = "140px"),
                conditionalPanel("input.pr_bk_unc == 'cv'", cvin("pr_bk_cv", 0.3)))),
            textOutput("pr_m_txt")),
        row("Growth rate, r",
            "From life history: r = m × Hmsy with Hmsy approximated by Leslie r / 2 (Fmsy ≈ rmax / 2), a rough life-history-only conversion. Or enter a value, for example from an age-structured equilibrium.",
            div(style = "display:flex; gap:8px; align-items:center;",
                selectInput("pr_r_src", NULL, c("From life history" = "lh", "Enter manually" = "manual"), width = "160px"),
                conditionalPanel("input.pr_r_src == 'lh'", ro("pr_r_lh")),
                conditionalPanel("input.pr_r_src == 'manual'", numericInput("pr_r_med", NULL, NA, min = 0.001, step = 0.01, width = "100px"))),
            cvin("pr_r_cv", 0.5),
            textOutput("pr_r_txt")),
        row("Hmsy = r / m",
            "Harvest rate at MSY implied by the r prior median and the shape. It is not a separate prior: it follows from r and Bmsy/K, and sets the process error prior.",
            ro("pr_hmsy"), "", "harvest rate at MSY (= Fmsy in JABBA3)")
      )))),

    # ---- 3 process error ----
    fluidRow(box(width = 12, title = "3. Process error, from Hmsy",
      p(class = "note", "The process error SD is predicted from Hmsy (JABBA3 manuscript): σ_LH = σR × min(0.9 Hmsy, 1.15) is placed at the 2.5th percentile
        of a lognormal prior, so the median is σ_LH × exp(1.96 × log-SD). Persistence ρ follows from generation time."),
      tags$table(class = "settab", head4, tags$tbody(
        row("Recruitment variability, σR", "Recruitment SD of the stock; 0.5 when unknown.",
            numericInput("pr_sigR", NULL, 0.5, min = 0.05, step = 0.05, width = "100px"), "", "used for the process error prior"),
        row("Process error SD",
            "Year-to-year variation in biomass beyond catch and production. From Hmsy (default) or entered manually. Changing the CV keeps σ_LH at the 2.5th percentile, so the median moves with it.",
            div(style = "display:flex; gap:8px; align-items:center;",
                selectInput("pr_sdb_src", NULL, c("From Hmsy" = "hmsy", "Enter manually" = "manual"), width = "140px"),
                conditionalPanel("input.pr_sdb_src == 'hmsy'", ro("pr_sdb_hmsy")),
                conditionalPanel("input.pr_sdb_src == 'manual'", numericInput("pr_sdb_med", NULL, 0.1, min = 0.001, step = 0.01, width = "100px"))),
            cvin("pr_sdb_cv", round(ls2cv(0.3), 2)),
            textOutput("pr_sdb_txt")),
        row("Persistence ρ and lag",
            "Used with the Recommended starting point (Model setup > Settings): AR(1) persistence from generation time, ρ = exp(-2.2 / GT), and a production lag at the age at 50% maturity. Standard JABBA uses ρ = 0 and no lag.",
            ro("pr_rho_lag"), "", "applied in Settings")
      )))),

    # ---- 4 scale and start ----
    fluidRow(box(width = 12, title = "4. Scale and starting biomass",
      tags$table(class = "settab", head4, tags$tbody(
        row("Carrying capacity, K",
            "Unfished biomass, scaled by the largest catch. From r (default): one-sided, flat below the median predicted from r across 73 ICES stocks (jb3_kr) and a half-normal on log K above. 8 × max catch: one-sided, as the JABBA3 default. Two-sided: lognormal with median 8 × max catch, as JABBA.",
            div(style = "display:flex; gap:8px; align-items:center;",
                selectInput("pr_K_src", NULL, c("From r, one-sided (default)" = "lh", "8 × max catch, one-sided" = "half8",
                                                "8 × max catch, two-sided (JABBA)" = "jabba", "Enter manually" = "manual"), width = "230px"),
                conditionalPanel("input.pr_K_src != 'manual'", ro("pr_K_auto")),
                conditionalPanel("input.pr_K_src == 'manual'", numericInput("pr_K_med", NULL, NA, min = 0, width = "130px"))),
            cvin("pr_K_cv", 1, 0.1),
            textOutput("pr_K_txt")),
        row("Biomass at start, B1/K",
            "How depleted the stock was in the first year of catch. The default 0.9 assumes the series starts near the beginning of the fishery; if fishing was already heavy before the first year, a lower value is needed. Can be entered as B/Bmsy instead.",
            div(style = "display:flex; gap:8px; align-items:center;",
                selectInput("pr_b_src", NULL, c("Default, B1/K = 0.9" = "default", "Enter as B/K" = "bk", "Enter as B/Bmsy" = "bbmsy"), width = "180px"),
                conditionalPanel("input.pr_b_src != 'default'", numericInput("pr_b_med", NULL, 0.9, min = 0.01, step = 0.05, width = "90px"))),
            conditionalPanel("input.pr_b_src != 'default'", cvin("pr_b_cv", 0.25)),
            textOutput("pr_b_txt")),
        row("Catchability, q",
            "One q per index (or catchability group, set in Settings › Advanced options). Default: flat on log q, as JABBA. A lognormal prior needs a median in index units per unit of biomass (in catch units), so it depends on the units of each index: the suggested median assumes the index sits at half of K on average, mean(index) / (0.5 × K prior median). A median of 1 would only make sense for an index measured in the same units as biomass.",
            div(style = "display:flex; gap:8px; align-items:flex-start; flex-wrap:wrap;",
                selectInput("pr_q_src", NULL, c("Flat on log q (default)" = "flat", "Lognormal prior" = "prior"), width = "190px"),
                conditionalPanel("input.pr_q_src == 'prior'", uiOutput("pr_q_meds"),
                                 actionButton("pr_q_reset", "Reset to suggested", class = "btn-sm"))),
            conditionalPanel("input.pr_q_src == 'prior'", cvin("pr_q_cv", 1, 0.1)),
            textOutput("pr_q_txt"))
      )))),

    # ---- 5 status priors ----
    fluidRow(box(width = 12, title = "5. Status priors (optional)",
      p(class = "note", "For independent information on status in a given year, such as a survey or expert judgement."),
      fluidRow(
        column(2, numericInput("st_year", "Year", NA)),
        column(3, selectInput("st_type", "Type", c("B/Bmsy" = "bbmsy", "B/K" = "bk", "F/Fmsy" = "ffmsy"))),
        column(2, numericInput("st_med", "Median", NA, min = 0)),
        column(2, numericInput("st_cv", "CV", 0.2, min = 0.01)),
        column(2, br(), actionButton("st_add", "Add prior"))),
      tableOutput("st_table"),
      uiOutput("st_rm_ui")))
  )
}

priors_server <- function(input, output, session, rv, r) {

  shape_lab <- function() c(schaefer = "Schaefer", pella = "Pella-Tomlinson", fox = "Fox")[[r$shape()]]

  # ---- life history ----
  observeEvent(input$lh_file, {
    res <- read_lh_upload(input$lh_file$datapath)
    if (!res$ok) { showNotification(res$msg, type = "error", duration = 10); return() }
    set_lh_inputs(session, res$lh)
    output$lh_file_msg <- renderUI(p(class = "note", paste0("Read from ", input$lh_file$name, ": ",
      paste(names(res$lh)[!is.na(res$lh)], collapse = ", "), ".")))
  })

  observeEvent(input$lh_calc, {
    lh <- r$lh()
    w <- lh_warnings(lh)
    if (anyNA(lh[c("linf", "k", "M", "L50", "a", "b")]) || length(grep("must be positive", w))) {
      showNotification("Enter Linf, k, M, L50, a, and b first.", type = "warning"); return()
    }
    rv$lhd <- derive_lh(lh)
    if (!is.null(rv$lhd$err)) showNotification(rv$lhd$err, type = "error", duration = 12)
    else if (!is.finite(num_or_na(input$pr_r_med))) updateNumericInput(session, "pr_r_med", value = signif(r_from_lh(rv$lhd, "pella", 0.4), 3))
  })

  output$lh_warn <- renderUI({
    w <- lh_warnings(r$lh())
    if (length(w)) div(class = "warnbox", tags$strong("Check: "), paste(w, collapse = " "))
  })

  output$lh_derived <- renderUI({
    if (is.null(rv$lhd)) return(p(class = "note", "Press Calculate once the values above are entered."))
    if (!is.null(rv$lhd$err)) return(div(class = "warnbox", rv$lhd$err))
    d <- rv$lhd
    tagList(
      if (!r$lhd_ok()) div(class = "warnbox", "The values above have changed since the last calculation. Press Calculate again."),
      div(
        mini_box("Leslie r (rmax)", fmt(d$leslie[["r"]]), "intrinsic rate of increase"),
        mini_box("Hmsy proxy", fmt(d$leslie[["r"]] / 2), "Leslie r / 2"),
        mini_box("Generation time (years)", fmt(d$gt)),
        mini_box("Age at 50% maturity (years)", fmt(d$amat, 2), paste0("production lag of ", d$lag, " years")),
        mini_box("Suggested persistence, ρ", fmt(d$rho, 2), "from generation time")),
      if (abs(d$amat - d$lag) >= 0.4) div(class = "warnbox", tags$strong("Check the lag. "),
        sprintf("The age at maturity (%.1f years) is rounded to a lag of %d years. The lag can be changed in Settings.", d$amat, d$lag)))
  })

  # ---- shape, r, Hmsy ----
  output$pr_m_txt <- renderText({
    m <- r$m()
    paste0("m = ", fmt(m, 3), if (r$m_est()) paste0(", estimated (CV ", fmt(r$m_cv(), 2), ")") else ", fixed",
           if (r$bk_choice() == "fox") "; Fox: fixed" else "")
  })
  output$pr_r_lh <- renderText(if (r$lhd_ok()) fmt(r$r_med()) else "calculate life history first")
  output$pr_r_txt <- renderText(if (r$r_src() == "lh") paste0("= m × Leslie r / 2 (", shape_lab(), ")") else "entered")
  output$pr_hmsy <- renderText(fmt(r$hmsy()))

  # ---- process error ----
  output$pr_sdb_hmsy <- renderText(fmt(r$sdb_prior()[1]))
  output$pr_sdb_txt <- renderText({
    if (identical(input$pr_sdb_src, "manual")) return("entered")
    H <- r$hmsy()
    if (!is.finite(H)) return("needs r")
    paste0("σ_LH = ", fmt(r$sigR() * min(0.9 * H, 1.15), 3), " at the 2.5th percentile")
  })
  output$pr_rho_lag <- renderText(if (r$lhd_ok()) paste0("ρ = ", fmt(rv$lhd$rho, 2), ", lag = ", rv$lhd$lag, " years") else "calculate life history first")

  # ---- K and B1 ----
  maxc <- reactive(tryCatch(max(r$jbdata()$catch, na.rm = TRUE), error = function(e) NA))
  observe({
    m <- maxc()
    if (is.finite(m) && !is.finite(num_or_na(isolate(input$pr_K_med)))) updateNumericInput(session, "pr_K_med", value = signif(8 * m, 3))
  })
  output$pr_K_auto <- renderText({
    pr <- tryCatch(r$priors(), error = function(e) NULL)
    if (is.null(pr)) return(if (is.null(rv$long)) "load data first" else "needs the r prior")
    fmt(pr$K[["median"]])
  })
  output$pr_K_txt <- renderText({
    pr <- tryCatch(r$priors(), error = function(e) NULL); m <- maxc()
    if (is.null(pr) || !is.finite(m)) return("")
    paste0(fmt(pr$K[["median"]] / m, 2), " × max catch; ",
           if (r$K_src() %in% c("lh", "half8")) "one-sided: flat below, CV above" else "two-sided")
  })
  observeEvent(input$pr_b_src, {
    if (input$pr_b_src == "bk") { updateNumericInput(session, "pr_b_med", value = 0.9); updateNumericInput(session, "pr_b_cv", value = 0.25) }
    if (input$pr_b_src == "bbmsy") { updateNumericInput(session, "pr_b_med", value = 2); updateNumericInput(session, "pr_b_cv", value = 0.25) }
  }, ignoreInit = TRUE)
  output$pr_b_txt <- renderText(switch(input$pr_b_src %||% "default", default = "CV 0.25 (JABBA default)",
                                       bk = "entered as B1/K", bbmsy = "entered as B1/Bmsy"))

  # ---- q prior ----
  # Suggested median per catchability group: the index at half of K on average (K prior median without a q prior)
  q_suggest <- function() {
    gs <- r$q_groups(); if (is.null(gs)) return(NULL)
    pa <- r$prior_args(); pa$q <- NULL
    pr <- tryCatch(do.call(jb3_priors, c(list(data = r$jbdata()), pa)), error = function(e) NULL)
    km <- if (is.null(pr)) NA else pr$K[["median"]]
    setNames(vapply(gs, function(g) signif(g$mean / (0.5 * km), 3), numeric(1)), vapply(gs, function(g) as.character(g$id), ""))
  }
  output$pr_q_meds <- renderUI({
    req(identical(input$pr_q_src, "prior"))
    gs <- r$q_groups(); if (is.null(gs)) return(span(class = "src", "load data first"))
    sug <- isolate(q_suggest())
    div(lapply(gs, function(g) {
      id <- paste0("pr_q_med_", g$id); cur <- isolate(num_or_na(input[[id]]))
      div(style = "display:flex; gap:6px; align-items:center;", span(style = "min-width:110px;", g$label),
          numericInput(id, NULL, if (is.finite(cur)) cur else sug[[as.character(g$id)]], min = 0, width = "130px"))
    }))
  })
  observeEvent(input$pr_q_reset, {
    sug <- q_suggest(); for (k in names(sug)) updateNumericInput(session, paste0("pr_q_med_", k), value = sug[[k]])
  })
  output$pr_q_txt <- renderText(if (identical(input$pr_q_src, "prior")) "median per index, in index units per unit of biomass" else "no prior")

  # ---- status priors ----
  observeEvent(input$st_add, {
    y <- num_or_na(input$st_year); m <- num_or_na(input$st_med); cv <- num_or_na(input$st_cv)
    if (anyNA(c(y, m, cv)) || m <= 0 || cv <= 0) { showNotification("Enter a year, a median above 0, and a CV above 0.", type = "warning"); return() }
    if (!is.null(rv$long) && !(y %in% rv$long$year[rv$long$type == "Catch"])) {
      showNotification("The year must be within the catch years.", type = "warning"); return()
    }
    rv$status <- rbind(rv$status, data.frame(year = y, type = input$st_type, median = m, cv = cv, stringsAsFactors = FALSE))
  })

  output$st_table <- renderTable({
    req(!is.null(rv$status), nrow(rv$status) > 0)
    lab <- c(bbmsy = "B/Bmsy", bk = "B/K", ffmsy = "F/Fmsy")
    data.frame(Prior = paste(lab[rv$status$type], "in", as.integer(rv$status$year)), Median = rv$status$median, CV = rv$status$cv)
  })

  output$st_rm_ui <- renderUI({
    req(!is.null(rv$status), nrow(rv$status) > 0)
    lab <- c(bbmsy = "B/Bmsy", bk = "B/K", ffmsy = "F/Fmsy")
    ch <- seq_len(nrow(rv$status)); names(ch) <- paste(lab[rv$status$type], "in", rv$status$year)
    fluidRow(column(4, selectInput("st_rm", "Remove a status prior", ch)), column(2, br(), actionButton("st_rm_go", "Remove")))
  })

  observeEvent(input$st_rm_go, {
    k <- as.integer(input$st_rm)
    if (!is.na(k) && !is.null(rv$status)) {
      s <- rv$status[-k, , drop = FALSE]
      rv$status <- if (nrow(s)) s else NULL
    }
  })

  dl_file <- function(id, f) output[[id]] <- downloadHandler(filename = function() f, content = function(file) file.copy(template_path(f), file))
  dl_file("dl_lh_template", "JABBA3_life_history_template.csv")
  dl_file("dl_lh_example", "JABBA3_life_history_example_bigeye.csv")
  dl_file("dl_lh_example_monk", "JABBA3_life_history_example_monk.csv")
}
