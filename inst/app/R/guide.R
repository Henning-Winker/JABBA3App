# Start here: landing page (what JABBA3 is, links, workflow diagram) and the
# app's own guide (guide/app-guide.md, also the package article
# "How the app works"), one tab per group of sections. Layout and style follow
# FLiccApp (dev/start_here_and_site_pattern.md there).

links <- list(
  jabba3_gh   = "https://github.com/Henning-Winker/JABBA3",
  jabba3_ug   = "https://henning-winker.github.io/JABBA3/",
  jabba_paper = "https://doi.org/10.1016/j.fishres.2018.03.010",
  app_gh      = "https://github.com/Henning-Winker/JABBA3App",
  app_site    = "https://henning-winker.github.io/JABBA3App/",
  app_ug      = "https://henning-winker.github.io/JABBA3App/articles/jabba3app-02-user-guide.html"
)

guide_sections <- function() {
  f <- c(file.path("guide", "app-guide.md"),
         system.file("app", "guide", "app-guide.md", package = "JABBA3App"))
  f <- f[nzchar(f) & file.exists(f)][1]
  if (is.na(f)) return(list())
  x <- readLines(f, warn = FALSE, encoding = "UTF-8")
  starts <- grep("^## ", x)
  ends <- c(starts[-1] - 1, length(x))
  secs <- Map(function(a, b) paste(x[(a + 1):b], collapse = "\n"), starts, ends)
  names(secs) <- sub("^## +", "", x[starts])
  secs
}

md_html <- function(txt) HTML(commonmark::markdown_html(txt, extensions = TRUE))

# Sections whose heading matches the patterns, each under its own heading
guide_pick <- function(s, patterns, headings = TRUE) {
  hit <- unique(unlist(lapply(patterns, function(p) grep(p, names(s), ignore.case = TRUE))))
  div(class = "guide", lapply(hit, function(i)
    tagList(if (headings) h3(names(s)[i]), md_html(s[[i]]))))
}

link_card <- function(href, icon_name, title, text) {
  tags$a(class = "lcard", href = href, target = "_blank", rel = "noopener",
    div(class = "lcard-icon", icon(icon_name)),
    div(div(class = "lcard-title", title), div(class = "lcard-text", text)))
}

# Banner (shared with FLiccApp, shiny-marine-template): text, links and buttons are HTML/Shiny elements;
# the picture is a separate <img>. Styled by www/marine.css.
marine_hero <- function(family, title, description, start_id = "start", start_label = "Start", website = NULL,
                        art = "marine-banner.webp") {
  tags$section(class = "marine-hero",
    tags$div(class = "marine-copy",
      tags$div(class = "marine-family", family),
      tags$h1(title), tags$p(description),
      tags$div(class = "marine-actions",
        actionButton(start_id, start_label, icon = icon("play"), class = "marine-start"),
        if (!is.null(website)) tags$a(class = "marine-link", href = website,
          target = "_blank", rel = "noopener noreferrer", icon("book-open"), "App website"))),
    tags$img(class = "marine-art", src = art, alt = "", `aria-hidden` = "true"))
}

start_here_ui <- function(s) {
  div(class = "start",
    marine_hero("Surplus production stock assessment",
      "JABBA3: Just Another Bayesian Biomass Assessment",
      paste("Estimate stock status (B/Bmsy, F/Fmsy) and catch advice from catch, abundance indices",
            "and life history, with process error that follows from the biology."),
      start_id = "go_setup", start_label = "Start: 1 Data", website = links$app_site),

    fluidRow(
      column(7, box(width = 12, title = "What JABBA3 does", status = "primary",
        guide_pick(s, "^What JABBA3 does", headings = FALSE))),
      column(5,
        box(width = 12, title = "Links", status = "primary",
          div(class = "lcards",
            link_card(links$jabba3_ug, "book", "JABBA3 user guide",
                      "The model, its options and diagnostics, from data to advice"),
            link_card(links$app_ug, "laptop-code", "App user guide",
                      "The app's example run repeated step by step in a script"),
            link_card(links$jabba3_gh, "github", "JABBA3 on GitHub",
                      "R package (RTMB, FLR): source, issues and installation"),
            link_card(links$app_gh, "github", "JABBA3App on GitHub",
                      "This app: source, issues and installation"),
            link_card(links$jabba_paper, "file-lines", "JABBA paper (2018)",
                      "Winker, Carvalho and Kapur, Fisheries Research 204"))))),

    fluidRow(column(12, box(width = 12, title = "The JABBA3 workflow", status = "primary",
      div(class = "wf",
        tags$img(src = "jabba3-workflow.svg", alt = "JABBA3 workflow: inputs, the three model components of jabba3() and outputs")),
      p(class = "note", style = "text-align:center;",
        "Inputs, the three model components of ", tags$code("jabba3()"), " and outputs. ",
        "Age-structured priors from fishery selectivity, seasonal and spatial models are available in JABBA3 scripts; the app does not take them yet.")))),

    fluidRow(column(12, box(width = 12, title = "The app", status = "primary",
      guide_pick(s, "^The app$", headings = FALSE),
      div(style = "text-align:center; margin-top:14px;",
          actionButton("go_setup2", "Start: 1 Data", class = "btn-primary",
                       style = "height:44px; font-weight:600; padding:0 28px;"))))))
}

guide_ui <- function() {
  s <- guide_sections()
  tabsetPanel(
    id = "guide_tabs",
    tabPanel("Start here", start_here_ui(s)),
    tabPanel("Method and assumptions", box(width = 12, guide_pick(s, "^Assumptions"))),
    tabPanel("Workflow", box(width = 12, guide_pick(s, c("^Workflow", "^Data format")))),
    tabPanel("References", box(width = 12, guide_pick(s, "^References"))))
}

guide_server <- function(input, output, session, rv, r) {
  observeEvent(input$go_setup, updateTabItems(session, "step", "setup"))
  observeEvent(input$go_setup2, updateTabItems(session, "step", "setup"))
}
