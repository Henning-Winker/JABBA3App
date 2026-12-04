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
                downloadButton("dl_data_example", "Download example file", class = "btn-sm")))))
  )
}

setup_server <- function(input, output, session, rv, r) {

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
      set_lh_inputs(session, example_lh())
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
}
