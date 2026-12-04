# Guide: the Start here page (what JABBA3 is, links, the workflow diagram) and the app's own guide
# (guide/app-guide.md, also the package article "How the app works"), one tab per group of steps.

guide_sections <- function() {
  f <- c(file.path("guide", "app-guide.md"),
         system.file("app", "guide", "app-guide.md", package = "JABBA3App"))
  f <- f[nzchar(f) & file.exists(f)][1]
  if (is.na(f)) return(list())
  x <- readLines(f, warn = FALSE, encoding = "UTF-8")
  starts <- grep("^## ", x)
  ends <- c(starts[-1] - 1, length(x))
  secs <- Map(function(a, b) paste(x[a:b], collapse = "\n"), starts, ends)
  names(secs) <- sub("^## +", "", x[starts])
  secs
}

md_html <- function(txt) HTML(commonmark::markdown_html(txt, extensions = TRUE))

guide_pick <- function(s, patterns) {
  hit <- unlist(lapply(patterns, function(p) grep(p, names(s), ignore.case = TRUE)))
  div(class = "guide", md_html(paste(unlist(s[unique(hit)]), collapse = "\n\n")))
}

# ---- workflow diagram ---------------------------------------------------------
# Five stages left to right; each card opens its step (tab) when clicked.

flow_card <- function(step, tab, title, text, sub = NULL) {
  tags$div(class = "fcard", role = "button", tabindex = "0", title = paste("Open step", step),
    onclick = sprintf(paste0("Shiny.setInputValue('guide_go', {tab: '%s', t: Date.now()});",
                             "if ('%s') setTimeout(function(){ $('a[data-toggle=\"tab\"][data-value=\"%s\"]').tab('show'); }, 400);"),
                      tab, sub %||% "", sub %||% ""),
    tags$span(class = "fstep", step), tags$div(class = "ftitle", title), tags$div(class = "ftext", text))
}

flow_stage <- function(cls, head, q, ...) tags$div(class = paste("fstage", cls),
  tags$div(class = "fhead", head), tags$div(class = "fq", q), ...)

flow_arrow <- function() tags$div(class = "farrow", HTML("&#10140;"))

flow_diagram <- function() {
  tags$div(class = "flow",
    flow_stage("s-in", "Inputs", "What do we know?",
      flow_card("1", "setup", "Data", "Catch by year and one or more abundance indices, with standard errors"),
      flow_card("3", "model", "Biology", "Life history: growth, maturity, mortality, steepness", "Priors")),
    flow_arrow(),
    flow_stage("s-set", "Model setup", "What do we assume?",
      flow_card("3", "model", "Priors", "Shape → r → Hmsy → process error; K and starting biomass", "Priors"),
      flow_card("3", "model", "Errors and structure", "Observation error of the indices, catch error, lag and persistence", "Settings")),
    flow_arrow(),
    flow_stage("s-fit", "Fit", "What do the data say?",
      flow_card("2", "explore", "Explore data", "Do the indices agree? Common trend and joint index"),
      flow_card("4", "results", "Run and results", "State-space surplus production model, fitted in seconds (RTMB)")),
    flow_arrow(),
    flow_stage("s-chk", "Diagnostics", "Can we trust it?",
      flow_card("5", "checks", "Residuals", "How good is the fit? Runs tests and residual tests", "Residuals"),
      flow_card("5", "checks", "Retrospective", "How consistent is the fit as years are added? Mohn's rho", "Retrospective"),
      flow_card("5", "checks", "Hindcast", "Prediction skill on data not yet seen (MASE)", "Hindcast"),
      flow_card("6", "compare", "Compare runs", "Sensitivity runs side by side; ensembles")),
    flow_arrow(),
    flow_stage("s-adv", "Advice", "What should we do?",
      flow_card("7", "status", "Stock status", "B/Bmsy and F/Fmsy with Bthr and Blim; Kobe plot"),
      flow_card("8", "forecast", "Forecast", "Projections, Kobe II matrix, harvest control rule and catch advice")))
}

flow_css <- "
.jhero { display:flex; gap:24px; align-items:flex-start; flex-wrap:wrap; }
.jhero .jtext { flex: 1 1 520px; font-size:15px; line-height:1.55; }
.jhero .jtext h2 { margin-top:0; font-size:24px; font-weight:600; color:#22404f; }
.jhero .jtext .jsub { color:#5b7480; font-size:14px; margin-top:-6px; margin-bottom:10px; }
.jhero .jlinks { flex: 0 0 260px; background:#f4f8fa; border:1px solid #dbe5ea; border-radius:6px; padding:12px 16px; }
.jhero .jlinks h4 { margin:2px 0 8px; font-size:14px; text-transform:uppercase; letter-spacing:0.04em; color:#5b7480; }
.jhero .jlinks a { display:block; padding:5px 0; font-size:14px; }
.flow { display:flex; align-items:stretch; gap:6px; margin:14px 0 6px; overflow-x:auto; padding-bottom:6px; }
.fstage { flex:1 1 0; min-width:170px; border-radius:8px; padding:10px 10px 8px; display:flex; flex-direction:column; gap:8px; }
.fhead { font-weight:700; font-size:15px; letter-spacing:0.02em; }
.fq { font-size:12.5px; font-style:italic; margin-top:-6px; opacity:0.85; }
.farrow { align-self:center; font-size:22px; color:#9aaab3; flex:0 0 auto; }
.fcard { position:relative; background:#fff; border-radius:6px; padding:8px 10px 8px 34px; cursor:pointer;
         box-shadow:0 1px 2px rgba(0,0,0,0.08); border:1px solid rgba(0,0,0,0.06); transition: transform .08s, box-shadow .08s; }
.fcard:hover, .fcard:focus { transform: translateY(-1px); box-shadow:0 3px 8px rgba(0,0,0,0.15); outline:none; }
.fstep { position:absolute; left:8px; top:8px; width:19px; height:19px; border-radius:50%; color:#fff; font-size:11.5px;
         font-weight:700; display:flex; align-items:center; justify-content:center; }
.ftitle { font-weight:600; font-size:14px; color:#22404f; }
.ftext { font-size:12.5px; color:#4d626c; line-height:1.35; margin-top:2px; }
.s-in  { background:#e8f1f8; } .s-in .fhead { color:#1f5f8b; } .s-in .fstep { background:#3c8dbc; }
.s-set { background:#eaf5ef; } .s-set .fhead { color:#22764a; } .s-set .fstep { background:#2e9e62; }
.s-fit { background:#f3eefa; } .s-fit .fhead { color:#5b3c8f; } .s-fit .fstep { background:#7a55b8; }
.s-chk { background:#fdf3e6; } .s-chk .fhead { color:#9a5b0f; } .s-chk .fstep { background:#e08a1e; }
.s-adv { background:#fbeaea; } .s-adv .fhead { color:#9b2c2c; } .s-adv .fstep { background:#c94a4a; }
.flegend { font-size:12.5px; color:#6b7f88; }
"

guide_ui <- function() {
  s <- guide_sections()
  tabsetPanel(
    id = "guide_tabs",
    tabPanel("Start here",
      tags$style(HTML(flow_css)),
      box(width = 12,
        div(class = "jhero",
          div(class = "jtext",
            tags$h2("JABBA3"),
            div(class = "jsub", "Just Another Bayesian Biomass Assessment, version 3"),
            p("JABBA3 is a Bayesian state-space surplus production model for stock assessment. It follows the exploitable biomass of a stock
              from the catch and one or more abundance indices, and estimates stock status (B/Bmsy, F/Fmsy) with its uncertainty, and the
              catch that would keep or bring the stock to its target."),
            p("It builds on JABBA (Winker, Carvalho and Kapur 2018), which has been used widely in tuna RFMO and other assessments.
              JABBA3 reimplements the model in RTMB (Kristensen et al. 2016), so a fit takes seconds rather than minutes, with full posteriors by NUTS
              when needed. It adds priors and process error that follow from life history: the harvest rate at MSY (Hmsy) sets the size of the
              process error, generation time its persistence, and the age at maturity the production lag, so that the model can reflect delayed,
              persistent production as in age-structured populations."),
            p("This app runs a JABBA3 assessment step by step. Every step calls a JABBA3 function, so a run in the app can be repeated in a script.")),
          div(class = "jlinks",
            tags$h4("Learn more"),
            tags$a(href = "https://henning-winker.github.io/JABBA3/", target = "_blank", icon("book"), " JABBA3 user guide"),
            tags$a(href = "https://github.com/Henning-Winker/JABBA3", target = "_blank", icon("github"), " JABBA3 on GitHub"),
            tags$a(href = "https://henning-winker.github.io/JABBA3App/", target = "_blank", icon("book-open"), " App website and guides"),
            tags$a(href = "https://github.com/Henning-Winker/JABBA3App", target = "_blank", icon("github"), " App on GitHub"),
            tags$a(href = "https://doi.org/10.1016/j.fishres.2018.03.010", target = "_blank", icon("file-lines"), " JABBA paper (2018)"))),
        tags$h3(style = "margin-top:18px; font-size:19px;", "The assessment workflow"),
        p(class = "flegend", "Click a card to open its step. Numbers are the steps in the left panel."),
        flow_diagram(),
        div(style = "text-align:center; margin-top:14px;",
            actionButton("go_setup", "Start: 1 Data", class = "btn-primary",
                         style = "height:44px; font-weight:600; padding:0 28px;"))),
      box(width = 12, guide_pick(s, "^What the app does"))),
    tabPanel("Data and exploring", box(width = 12, guide_pick(s, c("^1\\.", "^2\\.")))),
    tabPanel("Model setup", box(width = 12, guide_pick(s, c("^3\\.")))),
    tabPanel("Run and results", box(width = 12, guide_pick(s, c("^Run model", "^4\\.")))),
    tabPanel("Checks and runs", box(width = 12, guide_pick(s, c("^5\\.", "^6\\.")))),
    tabPanel("Status and forecast", box(width = 12, guide_pick(s, c("^7\\.", "^8\\.")))))
}

guide_server <- function(input, output, session, rv, r) {
  observeEvent(input$go_setup, updateTabItems(session, "step", "setup"))
  # A card in the workflow diagram: open its step, and its tab within the step where given
  observeEvent(input$guide_go, {
    g <- input$guide_go
    updateTabItems(session, "step", g$tab)   # the tab within the step is opened in the browser (flow_card)
  })
}
