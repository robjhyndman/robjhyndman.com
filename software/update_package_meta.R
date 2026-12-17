# Run as a Quarto pre-render script: skip partial renders (single files, and
# re-renders during preview) so this only runs for full renders and preview
# start-up. Still runs when called directly with Rscript.
if (
  Sys.getenv("QUARTO_PROJECT_INPUT_FILES") != "" &&
    Sys.getenv("QUARTO_PROJECT_RENDER_ALL") != "1"
) {
  quit(save = "no")
}

# Skip when previewing a post with its own locked packages (see
# hyndsight/vital3/Makefile), as they don't include those needed here
if (grepl("/.rvenv/", .libPaths()[1], fixed = TRUE)) {
  quit(save = "no")
}

# Refresh the cached package metadata (incl. downloads) if it is 30+ days old,
# so the slow fetch happens up front rather than when the software page renders
suppressMessages(library(dplyr))
source("software/software_functions.R")
invisible(package_meta())
