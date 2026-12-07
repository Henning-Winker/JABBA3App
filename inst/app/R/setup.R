# Step 1: Data

setup_ui <- function() {
  tagList(
    about_box(
      p("This step loads the catch and abundance index data. JABBA3 fits a ", tags$strong("surplus production model"),
        ": it follows total stock biomass over time from the catch and one or more abundance indices (for example, catch per unit effort)."),
      p("Prepare the data template before starting. Life history and the priors are set in step 3, Model setup.")),
        fluidRow(box(width = 12, title = "Catch and abundance index data",
          fluidRow(
            column(6, textInput("stock_name", "Stock name", "")),
            column(6, selectInput("catch_units", "Catch units", c("tonnes (t)", "kilograms (kg)", "numbers")))),
          radioButtons("data_format", NULL, inline = TRUE,
                       c("JABBA3 files: catch, index, se" = "files", "One long table (year, type, series, value, se)" = "long")),
          conditionalPanel("input.data_format == 'files'",
            fluidRow(
              column(4, fileInput("catch_file", "Catch (.csv) *", accept = ".csv")),
              column(4, fileInput("cpue_file", "Indices (.csv) *", accept = ".csv")),
              column(4, fileInput("se_file", "Index standard errors (.csv, optional)", accept = ".csv"))),
            uiOutput("files_map")),
          conditionalPanel("input.data_format == 'long'",
            fileInput("data_file", "Upload data (.csv) *", accept = ".csv")),
          checkboxInput("use_example", "Use example data (Atlantic bigeye tuna, ICCAT)", FALSE),
          uiOutput("data_msg"),
          div(class = "formatbox",
            tags$strong("Notes about data format. "),
            conditionalPanel("input.data_format == 'files'",
              "The standard JABBA3 input (", tags$code("jb3_data(catch, indices, se)"), "): three csv files, each with a ", tags$em("year"),
              " column followed by one column per series. ", tags$strong("Catch"), ": one column per fleet or country, summed by the model ",
              "(leave out a total column, or untick it below, so that catch is not counted twice); catch must be given for every year. ",
              tags$strong("Indices"), ": one column per abundance index, blank where there is no observation. ",
              tags$strong("Standard errors"), " (optional): log-scale SE of each index value, in the layout of the index file; ",
              "columns are matched to the indices by name, else by position.",
              div(style = "margin-top:8px;",
                  downloadButton("dl_ex_catch", "Example catch", class = "btn-sm"),
                  downloadButton("dl_ex_cpue", "Example indices", class = "btn-sm"),
                  downloadButton("dl_ex_se", "Example se", class = "btn-sm"))),
            conditionalPanel("input.data_format == 'long'",
              "One row per record, with five columns: ", tags$em("year"), "; ", tags$em("type"), " (Catch or Index); ",
              tags$em("series"), " (a name for each catch series or index); ", tags$em("value"), " (catch, or index value); and ",
              tags$em("se"), " (log-scale standard error of an index value; may be left blank). ",
              "Leave out years with no observation rather than entering zero. Catch must be given for every year of the catch series.",
              div(style = "margin-top:8px;",
                  downloadButton("dl_data_template", "Download blank template", class = "btn-sm"),
                  downloadButton("dl_data_example", "Download example file", class = "btn-sm")))))),
        fluidRow(box(width = 12, title = "Select data",
          p(class = "note", "Choose the years and indices that go into the model. Everything downstream (Explore data, the model, ",
            "the checks) uses this selection; the files themselves are not changed."),
          uiOutput("sel_ui"),
          uiOutput("data_preview")))
  )
}

setup_server <- function(input, output, session, rv, r) {

  # ---- data ----
  # rv$raw: everything loaded; rv$long: the selection used downstream (see Select data)
  set_raw <- function(df, source, name) {
    rv$raw <- df; rv$source <- source; rv$file_name <- name
    rv$trend <- NULL; rv$joint <- NULL
  }

  observeEvent(input$data_file, {
    res <- read_upload(input$data_file$datapath)
    if (!res$ok) { showNotification(res$msg, type = "error", duration = 10); return() }
    rv$files <- NULL
    set_raw(res$df, "upload", input$data_file$name)
    updateCheckboxInput(session, "use_example", value = FALSE)
  })

  # standard JABBA3 files: read each as it arrives
  read_file <- function(id, what) {
    f <- input[[id]]; if (is.null(f)) return(NULL)
    res <- read_wide(f$datapath, what)
    if (!res$ok) { showNotification(res$msg, type = "error", duration = 10); return(NULL) }
    res$df
  }
  observeEvent(input$catch_file, { rv$files$catch <- read_file("catch_file", "catch"); rv$files$catch_name <- input$catch_file$name })
  observeEvent(input$cpue_file, { rv$files$cpue <- read_file("cpue_file", "index"); rv$files$cpue_name <- input$cpue_file$name })
  observeEvent(input$se_file, { rv$files$se <- read_file("se_file", "standard error"); rv$files$se_name <- input$se_file$name })

  # catch columns to sum and the se column of each index
  output$files_map <- renderUI({
    fl <- rv$files; if (is.null(fl$catch) && is.null(fl$cpue)) return(NULL)
    cc <- if (!is.null(fl$catch)) names(fl$catch)[-1]
    tot <- grepl("^(total|sum|all)$", tolower(cc))
    sel_c <- default_catch_cols(cc)
    sm <- if (!is.null(fl$cpue)) match_se(fl$cpue, fl$se)
    fluidRow(
      column(5, if (length(cc)) tagList(
        checkboxGroupInput("catch_cols", "Catch columns to sum", cc, selected = sel_c),
        if (length(cc) > 1 && any(tot)) p(class = "note", "A total column is left unticked so that catch is not counted twice."))),
      column(7, if (!is.null(fl$cpue) && !is.null(fl$se)) tagList(
        tags$label("Standard-error column of each index"),
        lapply(names(sm), function(nm) div(style = "display:flex; gap:8px; align-items:center;",
          span(style = "min-width:140px;", nm),
          selectInput(paste0("semap_", make.names(nm)), NULL, c("(none)" = "", names(fl$se)[-1]), selected = sm[[nm]], width = "200px"))),
        if (any(sm == "")) p(class = "note", "Indices without a standard-error column take the model's estimated observation error only."))
        else if (!is.null(fl$cpue)) p(class = "note", "No standard-error file: the observation error is estimated by the model.")))
  })

  observe({
    fl <- rv$files
    if (is.null(fl$catch) || is.null(fl$cpue)) return()
    cols <- input$catch_cols %||% default_catch_cols(names(fl$catch)[-1])
    sm <- stats::setNames(vapply(names(fl$cpue)[-1], function(nm) {
      v <- input[[paste0("semap_", make.names(nm))]]
      if (is.null(v)) match_se(fl$cpue, fl$se)[[nm]] else v }, ""), names(fl$cpue)[-1])
    long <- tryCatch(files_to_long(fl$catch, fl$cpue, fl$se, cols, sm), error = function(e) e)
    if (inherits(long, "error")) { showNotification(conditionMessage(long), type = "error", duration = 8); return() }
    ck <- check_long(long)
    if (!ck$ok) { showNotification(ck$msg, type = "error", duration = 10); return() }
    isolate({
      set_raw(long, "files", paste(c(fl$catch_name, fl$cpue_name, fl$se_name), collapse = " + "))
      updateCheckboxInput(session, "use_example", value = FALSE)
    })
  })

  observeEvent(input$use_example, {
    if (isTRUE(input$use_example)) {
      set_raw(example_long(), "example", "example (bigeye)")
      if (!nzchar(input$stock_name %||% "")) updateTextInput(session, "stock_name", value = "Atlantic bigeye tuna")
      set_lh_inputs(session, example_lh())
    } else if (identical(rv$source, "example")) {
      rv$raw <- NULL; rv$source <- "none"; rv$file_name <- ""
    }
  }, ignoreInit = TRUE)

  # ---- select data ----
  output$sel_ui <- renderUI({
    req(rv$raw)
    yc <- range(rv$raw$year[rv$raw$type == "Catch"])
    inames <- unique(rv$raw$series[rv$raw$type == "Index"])
    tagList(
      fluidRow(
        column(6,
          sliderInput("sel_years", "Catch years (first and last year of the model)", min = yc[1], max = yc[2], value = yc,
                      step = 1, sep = "", width = "100%"),
          div(style = "display:flex; gap:8px; align-items:center;",
              span("First"), numericInput("sel_y1", NULL, yc[1], min = yc[1], max = yc[2], step = 1, width = "100px"),
              span("Last"), numericInput("sel_y2", NULL, yc[2], min = yc[1], max = yc[2], step = 1, width = "100px"))),
        column(6,
          checkboxGroupInput("sel_idx", "Indices to include", inames, selected = inames, inline = TRUE),
          textInput("sel_excl", "Remove index values (e.g. outliers)", "", placeholder = "SA.WC: 2024; NAM: 2004, 2017; 1990-1992",
                    width = "100%"),
          p(class = "note", "Name: years, separated by semicolons; years without a name are removed from every index. Ranges as 1990-1992."))),
      uiOutput("sel_summary"))
  })

  # keep the slider and the first/last fields in step
  observeEvent(input$sel_years, {
    if (!identical(num_or_na(input$sel_y1), input$sel_years[1])) updateNumericInput(session, "sel_y1", value = input$sel_years[1])
    if (!identical(num_or_na(input$sel_y2), input$sel_years[2])) updateNumericInput(session, "sel_y2", value = input$sel_years[2])
  })
  observeEvent(list(input$sel_y1, input$sel_y2), {
    y <- c(num_or_na(input$sel_y1), num_or_na(input$sel_y2))
    if (anyNA(y) || y[1] > y[2] || is.null(input$sel_years)) return()
    if (!identical(as.numeric(input$sel_years), y)) updateSliderInput(session, "sel_years", value = y)
  }, ignoreInit = TRUE)

  sel_excl <- reactive({
    req(rv$raw)
    parse_exclusions(input$sel_excl, unique(rv$raw$series[rv$raw$type == "Index"]))
  })

  sel <- reactive({
    req(rv$raw)
    ex <- sel_excl()
    apply_selection(rv$raw, years = input$sel_years, indices = if (is.null(input$sel_idx) && !is.null(input$sel_years)) character(0) else input$sel_idx,
                    excl = ex$df)
  })

  # the selection drives rv$long; a change resets the explored trend
  observe({
    if (is.null(rv$raw)) { rv$long <- NULL; return() }
    s <- sel()
    ck <- check_long(s$df)
    new <- if (ck$ok) s$df else NULL
    isolate({
      if (!identical(new, rv$long)) { rv$long <- new; rv$trend <- NULL; rv$joint <- NULL }
      rv$selection <- list(years = input$sel_years, indices = input$sel_idx, removed = input$sel_excl %||% "",
                           dropped = s$dropped)
    })
  })

  output$sel_summary <- renderUI({
    s <- sel(); ex <- sel_excl(); d <- s$dropped
    ck <- check_long(s$df)
    nI <- table(factor(d$reason[d$type == "Index"], c("outside catch years", "index not selected", "removed")))
    tagList(
      if (!ex$ok) div(class = "warnbox", ex$msg),
      if (!ck$ok) div(class = "warnbox", paste("The selection cannot be used:", ck$msg)),
      if (nrow(d)) div(class = "infobox", tags$strong("Left out. "),
        paste0(length(unique(d$year[d$type == "Catch"])), " catch years; index values: ", nI[1], " outside the catch years, ", nI[2],
               " in unselected indices, ", nI[3], " removed",
               if (nI[3]) paste0(" (", paste(unique(paste(d$series, d$year)[d$reason == "removed"]), collapse = ", "), ")") else "", ".")))
  })

  output$data_msg <- renderUI({
    if (is.null(rv$raw)) return(div(class = "infobox", "No data loaded. Upload the files or tick Use example data."))
    if (is.null(rv$long)) return(div(class = "warnbox", "The data selection leaves no usable catch or index: see Select data."))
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

  # all loaded index values, each divided by the mean of its selected values; left-out values as open circles
  rplot("prev_index_plot", {
    req(rv$raw, rv$long, any(rv$raw$type == "Index"))
    d <- rv$raw[rv$raw$type == "Index", ]
    used <- paste(rv$long$series, rv$long$year, rv$long$type)
    d$use <- ifelse(paste(d$series, d$year, d$type) %in% used, "used", "left out")
    m <- tapply(d$value[d$use == "used"], d$series[d$use == "used"], mean)
    d$rel <- d$value / ifelse(is.na(m[d$series]), mean(d$value), m[d$series])
    d$lo <- d$rel * exp(-1.96 * ifelse(is.finite(d$se), d$se, 0)); d$hi <- d$rel * exp(1.96 * ifelse(is.finite(d$se), d$se, 0))
    ggplot(d, aes(year, rel, colour = series)) +
      geom_errorbar(data = d[d$use == "used", ], aes(ymin = lo, ymax = hi), width = 0, alpha = 0.5) +
      geom_line(data = d[d$use == "used", ], alpha = 0.6) +
      geom_point(aes(shape = use), size = 2, fill = "white") +
      scale_shape_manual(values = c(used = 16, `left out` = 21), name = NULL) +
      labs(x = "Year", y = "Index / mean", colour = NULL) + theme_bw() + theme(legend.position = "bottom")
  })

  dl_file <- function(id, f) {
    output[[id]] <- downloadHandler(filename = function() f,
      content = function(file) file.copy(template_path(f), file))
  }
  dl_file("dl_data_template", "JABBA3_data_template.csv")
  dl_file("dl_data_example", "JABBA3_example_data_bigeye.csv")

  # bigeye example in the standard JABBA3 layout (three files)
  dl_bet <- function(id, part) {
    output[[id]] <- downloadHandler(filename = function() paste0("JABBA3_example_bigeye_", part, ".csv"),
      content = function(file) {
        e <- new.env(); utils::data("iccat", package = "JABBA3", envir = e)
        utils::write.csv(e$iccat$bet[[part]], file, row.names = FALSE, na = "")
      })
  }
  dl_bet("dl_ex_catch", "catch"); dl_bet("dl_ex_cpue", "cpue"); dl_bet("dl_ex_se", "se")
}
