# Step 1: Setup (data and life history)

setup_ui <- function() {
  tagList(
    about_box(
      p("Setup loads the data and the biology of the stock. JABBA3 fits a ", tags$strong("surplus production model"),
        ": it follows total stock biomass over time from the catch and one or more abundance indices (for example, catch per unit effort)."),
      p("Life-history values are used to set the growth-rate (r), carrying-capacity (K), and process-error priors, the production lag, and the persistence of process error.
         Users should prepare the data template and the life-history template before starting; the app user manual lists sources for life-history parameters.")),
    tabsetPanel(id = "setup_tabs",
      tabPanel("Data",
        fluidRow(box(width = 12, title = "Catch and abundance index data",
          fluidRow(
            column(6, textInput("stock_name", "Stock name", "")),
            column(6, selectInput("catch_units", "Catch units", c("tonnes (t)", "kilograms (kg)", "numbers")))),
          fileInput("data_file", "Upload data (.csv) *", accept = ".csv"),
          checkboxInput("use_example", "Use example data (Atlantic bigeye tuna, ICCAT)", FALSE),
          uiOutput("data_msg"),
          uiOutput("data_preview"),
          div(class = "formatbox",
            tags$strong("Notes about data format. "),
            "One row per record, with five columns: ", tags$em("year"), "; ", tags$em("type"), " (Catch or Index); ",
            tags$em("series"), " (a name for each catch series or index); ", tags$em("value"), " (catch, or index value); and ",
            tags$em("se"), " (log-scale standard error of an index value; may be left blank). ",
            "Leave out years with no observation rather than entering zero. Catch must be given for every year of the catch series.",
            div(style = "margin-top:8px;",
                downloadButton("dl_data_template", "Download blank template", class = "btn-sm"),
                downloadButton("dl_data_example", "Download example file", class = "btn-sm")))))),
      tabPanel("Life history",
        fluidRow(box(width = 12, title = "Biological parameters",
          p(class = "note", "Fields marked * are required. Values can be typed in, or read from a completed life-history template.
            Ticking Use example data in the Data tab fills in approximate bigeye values from the JABBA3 user guide (illustrative only)."),
          fluidRow(
            column(6, fileInput("lh_file", "Upload life-history template (.csv)", accept = ".csv")),
            column(6, div(style = "margin-top:25px;",
              downloadButton("dl_lh_template", "Download blank template", class = "btn-sm"),
              downloadButton("dl_lh_example", "Download example file", class = "btn-sm")))),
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
            column(3, numericInput("lh_amax", "Maximum age (years)", NA, min = 1))),
          p(class = "note", "Blank optional fields take the JABBA3 defaults: t0 = -0.5, L95 = L50 + 0.2 Linf, steepness 0.7, and maximum age where 1% of a cohort survives.
            Lengths in cm and a, b for weight in kg from length in cm."))),
        fluidRow(box(width = 12, title = "Fishery selectivity (optional, recommended)",
          p("Lengths at which the main fishery catches 50% and 95% of the fish that meet the gear. When entered, the r prior and Bmsy/K come from an
            age-structured calculation, which the JABBA3 user guide prefers to the life-history-only estimate. Possible sources: gear selectivity studies,
            mesh-size or hook-size regulations, the length at first capture from catch length frequencies, or a length-based assessment (for example, FLicc)."),
          fluidRow(
            column(3, numericInput("lh_SL50", "SL50, length at 50% selectivity (cm)", NA, min = 0)),
            column(3, numericInput("lh_SL95", "SL95, length at 95% selectivity (cm)", NA, min = 0))))),
        fluidRow(box(width = 12, title = "Derived from life history",
          actionButton("lh_calc", "Calculate", class = "btn-primary"),
          uiOutput("lh_warn"),
          uiOutput("lh_derived"),
          p(class = "note", "These values fill in Priors and Model settings. They can only be changed there by switching the source to Enter manually.")))
      ))
  )
}

setup_server <- function(input, output, session, rv, r) {

  set_lh_inputs <- function(lh) {
    for (nm in names(lh_ids)) if (nm %in% names(lh) && !is.na(lh[[nm]])) updateNumericInput(session, lh_ids[[nm]], value = unname(lh[[nm]]))
  }

  # ---- data ----
  observeEvent(input$data_file, {
    res <- read_upload(input$data_file$datapath)
    if (!res$ok) { showNotification(res$msg, type = "error", duration = 10); return() }
    rv$long <- res$df; rv$source <- "upload"; rv$file_name <- input$data_file$name
    rv$trend <- NULL; rv$joint <- NULL
    updateCheckboxInput(session, "use_example", value = FALSE)
  })

  observeEvent(input$use_example, {
    if (isTRUE(input$use_example)) {
      rv$long <- example_long(); rv$source <- "example"; rv$file_name <- "example (bigeye)"
      rv$trend <- NULL; rv$joint <- NULL
      if (!nzchar(input$stock_name %||% "")) updateTextInput(session, "stock_name", value = "Atlantic bigeye tuna")
      set_lh_inputs(example_lh())
    } else if (identical(rv$source, "example")) {
      rv$long <- NULL; rv$source <- "none"; rv$file_name <- ""
    }
  }, ignoreInit = TRUE)

  output$data_msg <- renderUI({
    if (is.null(rv$long)) return(div(class = "infobox", "No data loaded. Upload a file or tick Use example data."))
    d <- tryCatch(r$jbdata(), error = function(e) e)
    tagList(
      p(class = "note", paste0("Using: ", rv$file_name)),
      div(class = "infobox", tags$strong("Preview. "), preview_text(rv$long)),
      if (inherits(d, "error")) div(class = "warnbox", paste("JABBA3 could not use these data:", conditionMessage(d))))
  })

  # Preview: catch and index tabs, each with a table and a plot
  output$data_preview <- renderUI({
    req(rv$long)
    has_idx <- any(rv$long$type == "Index")
    tabsetPanel(id = "data_prev_tabs",
      tabPanel("Catch",
        fluidRow(
          column(5, div(class = "prevtab", tableOutput("prev_catch"))),
          column(7, plot_dl("prev_catch_plot", 300)))),
      tabPanel("Index",
        if (!has_idx) div(class = "infobox", "No index in the data.") else
        fluidRow(
          column(5, div(class = "prevtab", tableOutput("prev_index")),
                 p(class = "note", "Index value ± log-scale standard error, where supplied.")),
          column(7, plot_dl("prev_index_plot", 300),
                 p(class = "note", "Each index divided by its mean, with 95% intervals from the standard errors.")))))
  })

  output$prev_catch <- renderTable({
    req(rv$long)
    preview_catch(rv$long)
  }, na = "", align = "r")

  output$prev_index <- renderTable({
    req(rv$long, any(rv$long$type == "Index"))
    preview_index(rv$long)
  }, na = "", align = "r")

  rplot("prev_catch_plot", {
    req(rv$long)
    cdf <- rv$long[rv$long$type == "Catch", ]
    unit <- sub(" \\(.*\\)$", "", input$catch_units %||% "tonnes (t)")
    g <- ggplot(cdf, aes(year, value)) +
      scale_y_continuous(labels = function(x) format(x, big.mark = " ", scientific = FALSE, trim = TRUE)) +
      labs(x = "Year", y = paste0("Catch (", unit, ")")) + theme_bw() +
      theme(legend.position = "bottom", legend.title = element_blank())
    if (length(unique(cdf$series)) > 1) g + geom_col(aes(fill = series), width = 0.9)
    else g + geom_col(fill = "#3c8dbc", width = 0.9)
  })

  rplot("prev_index_plot", {
    req(rv$long, any(rv$long$type == "Index"))
    jbplot_indices(r$jbdata())
  })

  dl_file <- function(id, f) {
    output[[id]] <- downloadHandler(filename = function() f,
      content = function(file) file.copy(template_path(f), file))
  }
  dl_file("dl_data_template", "JABBA3_data_template.csv")
  dl_file("dl_data_example", "JABBA3_example_data_bigeye.csv")
  dl_file("dl_lh_template", "JABBA3_life_history_template.csv")
  dl_file("dl_lh_example", "JABBA3_life_history_example_bigeye.csv")

  # ---- life history ----
  observeEvent(input$lh_file, {
    res <- read_lh_upload(input$lh_file$datapath)
    if (!res$ok) { showNotification(res$msg, type = "error", duration = 10); return() }
    set_lh_inputs(res$lh)
    output$lh_file_msg <- renderUI(p(class = "note", paste0("Read from ", input$lh_file$name, ": ",
      paste(names(res$lh)[!is.na(res$lh)], collapse = ", "), ".")))
  })

  observeEvent(input$lh_calc, {
    lh <- r$lh()
    w <- lh_warnings(lh)
    if (anyNA(lh[c("linf", "k", "M", "L50", "a", "b")]) || length(grep("must be positive", w))) {
      showNotification("Enter Linf, k, M, L50, a, and b first.", type = "warning"); return()
    }
    msg <- if (!anyNA(lh[c("SL50", "SL95")])) "Calculating (the age-structured calculation takes a few seconds)." else "Calculating."
    withProgress(message = msg, value = 0.5, { rv$lhd <- derive_lh(lh) })
    if (!is.null(rv$lhd$err)) showNotification(rv$lhd$err, type = "error", duration = 12)
  })

  output$lh_warn <- renderUI({
    w <- lh_warnings(r$lh())
    if (length(w)) div(class = "warnbox", tags$strong("Check: "), paste(w, collapse = " "))
  })

  output$lh_derived <- renderUI({
    if (is.null(rv$lhd)) return(p(class = "note", "Press Calculate once the values above are entered."))
    if (!is.null(rv$lhd$err)) return(div(class = "warnbox", rv$lhd$err))
    stale <- !r$lhd_ok()
    d <- rv$lhd
    rp <- r_prior_lh(d, r$shape(), r$BmsyK())
    tagList(
      if (stale) div(class = "warnbox", "The values above have changed since the last calculation. Press Calculate again."),
      div(
        mini_box(if (!is.null(d$asem)) "Hmsy, harvest rate at MSY" else "Hmsy proxy, harvest rate at MSY", fmt(hmsy_lh(d)),
                 if (!is.null(d$asem)) "age-structured, with selectivity (= Fmsy)" else "Leslie r / 2"),
        mini_box("r prior (median)", fmt(rp[1]), paste0("Hmsy × m for the ", c(schaefer = "Schaefer", pella = "Pella-Tomlinson", fox = "Fox")[[r$shape()]],
                 " shape (Bmsy/K ", fmt(r$BmsyK(), 2), ")")),
        if (!is.null(d$asem)) mini_box("Bmsy/K", fmt(d$asem$BmsyK), "age-structured"),
        mini_box("Leslie r", fmt(d$leslie[["r"]])),
        mini_box("Generation time (years)", fmt(d$gt)),
        mini_box("Age at 50% maturity (years)", fmt(d$amat, 2), paste0("production lag of ", d$lag, " years")),
        mini_box("Suggested persistence, ρ", fmt(d$rho, 2), "from generation time")),
      if (is.null(d$asem)) div(class = "warnbox", tags$strong("Rough conversion. "),
        "Without fishery selectivity, Hmsy is approximated by Leslie r / 2, which the JABBA3 user guide describes as a crude fallback that can be wrong by a factor of two. ",
        "With SL50 and SL95, Hmsy and Bmsy/K come from the age-structured equilibrium with the fishery's selectivity, and the r prior takes its uncertainty from draws of M and steepness."),
      if (!is.null(d$asem) && r$shape() != "pella" && abs(d$asem$BmsyK - r$BmsyK()) > 0.1)
        div(class = "warnbox", tags$strong("Shape and Bmsy/K. "),
          sprintf("The age-structured Bmsy/K is %.2f, but the %s shape fixes it at %.2f, so r = Hmsy × m = %s is far from the age-structured r (%s at Bmsy/K %.2f). ",
                  d$asem$BmsyK, c(schaefer = "Schaefer", fox = "Fox")[[r$shape()]], r$BmsyK(), fmt(rp[1]), fmt(d$asem$r[["median"]]), d$asem$BmsyK),
          "Choose Pella-Tomlinson in Model settings to use the age-structured Bmsy/K, or remove the selectivity to use the Leslie proxy."),
      if (!is.null(d$asem_err)) div(class = "warnbox", paste("The age-structured calculation failed, so Leslie r / 2 is used:", d$asem_err)),
      if (abs(d$amat - d$lag) >= 0.4) div(class = "warnbox", tags$strong("Check the lag. "),
        sprintf("The age at maturity (%.1f years) is rounded to a lag of %d years. The lag can be changed in Model settings.", d$amat, d$lag)))
  })
}
