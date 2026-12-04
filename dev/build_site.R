# Builds the pkgdown site in docs/ (served by GitHub Pages from the main
# branch, /docs folder) and makes sure MathJax is loaded from the public CDN
# (on some systems pkgdown links a local copy, which does not work online).
# Run from the package root, after installing the package:
#   source("dev/build_site.R")
# The workflow diagram lives in inst/app/www (the app's copy); the site uses
# the copies in man/figures and vignettes/figures, refreshed here.
for (d in c("man/figures", "vignettes/figures"))
  file.copy("inst/app/www/jabba3-workflow.svg", file.path(d, "jabba3-workflow.svg"), overwrite = TRUE)
options(pkgdown.internet = FALSE)
pkgdown::build_site(preview = FALSE, install = FALSE, new_process = FALSE)
for (f in list.files("docs", pattern = "\\.html$", recursive = TRUE, full.names = TRUE)) {
  x <- readLines(f, warn = FALSE)
  y <- gsub('<script src="file:///[^"]*MathJax.js"[^>]*>',
            '<script src="https://cdnjs.cloudflare.com/ajax/libs/mathjax/2.7.5/MathJax.js" crossorigin="anonymous">', x)
  if (!identical(x, y)) writeLines(y, f)
}
file.create("docs/.nojekyll")
