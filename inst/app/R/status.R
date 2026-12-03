# Step 8: Stock status (advice trajectories and Kobe plot)

status_ui <- function() {
  tagList(
    about_box(
      p("Stock status shows the trajectories used in advice, B/Bmsy, F/Fmsy and catch with their uncertainty, against the biomass threshold (Bthr) and limit (Blim),
        and the Kobe plot of stock status in a chosen year. Both use the run shown at the top of the page.")),
    uiOutput("st_empty"),
    fluidRow(box(width = 12, title = "Trajectories (advice plot)",
      fluidRow(
        column(3, checkboxGroupInput("st_panels", "Panels", c("B/Bmsy", "F/Fmsy", "Catch"), selected = c("B/Bmsy", "F/Fmsy", "Catch"))),
        column(3,
          checkboxInput("st_bthr_on", "Show the threshold, Bthr", TRUE),
          conditionalPanel("input.st_bthr_on", numericInput("st_bthr", "Bthr (× Bmsy)", 0.5, min = 0.05, max = 1.5, step = 0.05, width = "160px"))),
        column(3,
          checkboxInput("st_blim_on", "Show the limit, Blim", TRUE),
          conditionalPanel("input.st_blim_on", numericInput("st_blim", "Blim (× Bmsy)", 0.3, min = 0.05, max = 1.5, step = 0.05, width = "160px"))),
        column(3,
          checkboxInput("st_nested", "Nested 60% and 90% bands (JABBA style)", TRUE),
          checkboxInput("st_droplast", "Drop the last year of F and catch", FALSE),
          selectInput("st_layout", "Layout", c("Stacked" = "1", "Side by side" = "3"), width = "160px"))),
      uiOutput("st_trj_ui"),
      p(class = "note", "Default Bthr = 0.5 Bmsy and Blim = 0.3 Bmsy, the SPiCT benchmark defaults used in the JABBA3 user guide.
        Dropping the last year of F and catch shows only years in which F is informed by the following index year."))),
    fluidRow(box(width = 12, title = "Kobe plot",
      fluidRow(
        column(3, selectInput("st_kobe_type", "Plot", c("Kobe plot" = "kobe", "Biplot with harvest control rule zones" = "biplot"))),
        column(3, uiOutput("st_year_ui")),
        column(3, conditionalPanel("input.st_kobe_type == 'kobe'",
          selectInput("st_kobe_style", "Uncertainty", c("Points with 50/80/95% contours" = "points", "Filled 50/80/95% regions" = "contours")))),
        column(3, conditionalPanel("input.st_kobe_type == 'biplot'",
          numericInput("st_bp_ftgt", "Target F (× Fmsy)", 0.8, min = 0.1, step = 0.05),
          numericInput("st_bp_bthr", "Threshold (× Bmsy)", 0.2, min = 0.05, step = 0.05)))),
      plot_dl("st_kobe", 520),
      p(class = "note", "Kobe plot: green, not overfished and no overfishing; red, overfished and overfishing. The biplot (Quinn and Collie 2005) shows the zones of a hockey-stick harvest control rule.")))
  )
}

status_server <- function(input, output, session, rv, r) {

  output$st_empty <- renderUI(step_empty(rv))

  output$st_trj_ui <- renderUI({
    np <- max(1, length(input$st_panels))
    h <- if (identical(input$st_layout, "3")) 380 else 220 * np + 60
    plot_dl("st_trj", h)
  })

  rplot("st_trj", {
    req(length(rv$runs) > 0, length(input$st_panels) > 0)
    jbplot_advice(r$fit(), panels = input$st_panels, nested = isTRUE(input$st_nested),
                  ncol = as.integer(input$st_layout %||% "1"), drop.last = isTRUE(input$st_droplast),
                  bthr = if (isTRUE(input$st_bthr_on)) num_or_na(input$st_bthr) else NULL,
                  blim = if (isTRUE(input$st_blim_on)) num_or_na(input$st_blim) else NULL)
  })

  output$st_year_ui <- renderUI({
    req(length(rv$runs) > 0)
    yrs <- r$fit()$years
    selectInput("st_year", "Year", rev(yrs), selected = max(yrs))
  })

  rplot("st_kobe", {
    req(length(rv$runs) > 0)
    f <- r$fit()
    if (identical(input$st_kobe_type, "biplot"))
      jbplot_biplot(f, ftarget = num_or_na(input$st_bp_ftgt), bthreshold = num_or_na(input$st_bp_bthr))
    else {
      y <- suppressWarnings(as.integer(input$st_year))
      jbplot_kobe(f, year = if (!is.na(y) && y %in% f$years) y else NULL, style = input$st_kobe_style %||% "points")
    }
  })
}
