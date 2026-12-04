# The layout: left panel (steps + Run block) and the page for each step.

app_sidebar <- function() {
  dashboardSidebar(
    width = 280,
    sidebarMenu(
      id = "step",
      menuItem("Start here", tabName = "guide", icon = icon("book-open"), selected = TRUE),
      menuItem("1  Data *", tabName = "setup"),
      menuItem("2  Explore data", tabName = "explore"),
      menuItem("3  Model setup *", tabName = "model"),
      menuItem("4  Model results *", tabName = "results"),
      menuItem("5  Check the fit", tabName = "checks"),
      menuItem("6  Compare runs", tabName = "compare"),
      menuItem("7  Stock status", tabName = "status"),
      menuItem("8  Forecast", tabName = "forecast")
    ),
    div(style = "padding: 4px 16px;",
      tags$p(style = "font-size:12px; color:#8aa4af;",
             "* required. Steps 4 to 8 show results once the model has run."),
      tags$hr(style = "border-color:#4b646f; margin: 8px 0;"),
      textInput("run_name", "Name this run", placeholder = "Run 1 (e.g. Fox, lag + AR(1))"),
      uiOutput("save_mode_ui"),
      tags$div(style = "font-size:12px; font-weight:600; color:#8aa4af; text-transform:uppercase;", "Before you run"),
      uiOutput("checklist"),
      actionButton("run", "Run model", class = "btn-primary", width = "100%",
                   style = "margin-top:10px; height:44px; font-weight:600;"),
      tags$p(style = "margin-top:8px; font-size:13px;", textOutput("run_help", inline = TRUE)),
      tags$p(style = "font-size:12px; color:#8aa4af;", textOutput("saved_line", inline = TRUE)),
      actionButton("start_over", "Start over", width = "100%",
                   style = "margin-top:10px; height:40px; background:transparent; color:#7fc0e8; border:1px solid #5d7480;")
    )
  )
}

app_body <- function() {
  dashboardBody(
    tags$head(tags$link(rel = "stylesheet", href = "marine.css")),
    tags$head(tags$style(HTML("
      .box { border-top-color: #3c8dbc; }
      .content-wrapper { background: #ecf0f5; }
      .skin-blue .main-header .logo { font-weight: 700; }
      .note { font-size: 13px; color: #555; margin-top: 6px; }
      .warnbox { border: 1px solid #f5a623; background: #fff4e0; color: #5c3b00; padding: 10px 12px; border-radius: 3px; margin: 8px 0; font-size: 14px; }
      .infobox { border: 1px solid #9cc3dc; background: #eef6fb; color: #22404f; padding: 10px 12px; border-radius: 3px; margin: 8px 0; font-size: 14px; }
      .formatbox { border: 1px dashed #b9c3c9; background: #fafbfc; padding: 10px 12px; font-size: 13px; margin-top: 10px; }
      .minibox { display:inline-block; vertical-align:top; background:#f7f9fa; border:1px solid #e3e7ea; border-radius:3px;
                 padding:4px 8px; margin:0 6px 6px 0; min-width:120px; }
      .minibox .lab { font-size:11.5px; color:#4a575c; }
      .minibox .val { font-size:15px; font-weight:700; color:#26343a; }
      .minibox .sub { font-size:11px; color:#5f6b70; }
      .settab { width:100%; border-collapse:collapse; }
      .settab th { text-align:left; padding:6px 8px; border-bottom:2px solid #d2d6de; font-size:13px; }
      .settab td { padding:4px 8px; border-bottom:1px solid #eceff1; font-size:13px; vertical-align:middle; }
      .settab td .form-group { margin-bottom:0; }
      .settab .src { color:#5f6b70; font-size:12px; }
      .fixedval { font-weight:600; padding:6px 0; display:inline-block; }
      details.tip { display:inline-block; vertical-align:middle; }
      details.tip > summary { list-style:none; cursor:pointer; width:20px; height:20px; border-radius:50%;
                 border:1px solid #3c8dbc; color:#2a6f99; font-size:12px; font-weight:700; text-align:center; line-height:18px; }
      details.tip > summary::-webkit-details-marker { display:none; }
      details.tip > div { margin-top:6px; max-width:520px; font-size:13px; font-weight:400; color:#22404f;
                 background:#eef6fb; border:1px solid #9cc3dc; border-radius:3px; padding:8px 10px; }
      details.adv > summary { font-size:17px; font-weight:600; cursor:pointer; }
      .cmptab { width: auto; }
      .cmptab td, .cmptab th { padding: 6px 12px !important; font-size: 14px; }
      .cmptab a.bin { color: #c0392b; font-size: 15px; }
      .cmptab a.bin:hover { color: #7b241c; }
      .cmptab .binoff { color: #c8cdd0; font-size: 15px; cursor: not-allowed; }
      .prevtab { max-height: 300px; overflow-y: auto; margin-top: 8px; }
      .prevtab table { width: auto; }
      /* Start here (as FLiccApp); banner: see www/marine.css (linked in tags$head) */
      .start { max-width: 1280px; margin: 0 auto; }
      .start .box { border-radius: 8px; }
      .start .guide { font-size: 15px; line-height: 1.55; }
      .lcards { display: flex; flex-direction: column; gap: 8px; }
      .lcard { display: flex; gap: 12px; align-items: center; padding: 10px 12px; border: 1px solid #e2e8f0; border-radius: 8px;
               color: #0f172a; text-decoration: none; transition: border-color .15s, background .15s; }
      .lcard:hover, .lcard:focus { border-color: #2b5c9e; background: #f1f6fd; text-decoration: none; color: #0f172a; }
      .lcard-icon { flex: 0 0 36px; height: 36px; border-radius: 50%; background: #e8f0fb; color: #1e3a5f;
                    display: flex; align-items: center; justify-content: center; font-size: 16px; }
      .lcard-title { font-weight: 700; font-size: 14.5px; }
      .lcard-text { font-size: 13px; color: #475569; }
      .wf { text-align: center; }
      .wf img { width: 100%; max-width: 1120px; height: auto; }
      .guide h3 { font-size: 19px; margin-top: 18px; }
      .guide h4 { font-size: 16.5px; margin-top: 16px; font-weight: 600; }
      .guide table { border-collapse: collapse; margin: 8px 0; }
      .guide th, .guide td { border: 1px solid #d8dee2; padding: 5px 9px; font-size: 13.5px; vertical-align: top; }
      .guide th { background: #f3f6f8; }
      .guide code { color: #22404f; background: #f3f6f8; }
    "))),
    div(style = "display:flex; flex-wrap:wrap; align-items:center; justify-content:flex-end; gap:14px; margin-bottom:6px;",
        uiOutput("run_selector"), uiOutput("status_pill")),
    tabItems(
      tabItem("guide", guide_ui()),
      tabItem("setup", setup_ui()),
      tabItem("explore", explore_ui()),
      tabItem("model", model_ui()),
      tabItem("results", results_ui()),
      tabItem("checks", checks_ui()),
      tabItem("compare", compare_ui()),
      tabItem("status", status_ui()),
      tabItem("forecast", forecast_ui())
    )
  )
}

# "About this section" box at the top of each step
about_box <- function(...) {
  fluidRow(column(12, tags$details(class = "infobox", open = NA,
    tags$summary(style = "font-weight:600; cursor:pointer;", "About this section"),
    div(style = "margin-top:6px;", ...))))
}
