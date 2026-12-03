# Guide: the app's own guide (guide/app-guide.md, also the package article
# "How the app works"), one tab per group of steps.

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

guide_ui <- function() {
  s <- guide_sections()
  tabsetPanel(
    id = "guide_tabs",
    tabPanel("Start here",
      box(width = 12,
        guide_pick(s, "^What the app does"),
        div(style = "text-align:center; margin-top:14px;",
            actionButton("go_setup", "Start: 1 Setup", class = "btn-primary",
                         style = "height:44px; font-weight:600; padding:0 28px;")))),
    tabPanel("Setup and data", box(width = 12, guide_pick(s, c("^1\\.", "^2\\.")))),
    tabPanel("Priors and settings", box(width = 12, guide_pick(s, c("^3\\.", "^4\\.")))),
    tabPanel("Run and results", box(width = 12, guide_pick(s, c("^Run model", "^5\\.")))),
    tabPanel("Checks and runs", box(width = 12, guide_pick(s, c("^6\\.", "^7\\.")))),
    tabPanel("Status and forecast", box(width = 12, guide_pick(s, c("^8\\.", "^9\\.")))))
}

guide_server <- function(input, output, session, rv, r) {
  observeEvent(input$go_setup, updateTabItems(session, "step", "setup"))
}
