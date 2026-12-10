# Sync the Papers/ notes in the Obsidian vault with publications/.
#
# Runs after sync_bib_fields.R as a Quarto pre-render script, so new or
# changed entries in ~/git/CV/rjhpubs.bib reach the vault in the same render.
# The work is done by the vault's own script (.claude/scripts/sync_publications.py),
# which adds new papers and refreshes bib-derived fields on notes it created.
# Skipped silently on machines without the vault.

if (
  Sys.getenv("QUARTO_PROJECT_INPUT_FILES") != "" &&
    Sys.getenv("QUARTO_PROJECT_RENDER_ALL") != "1"
) {
  quit(save = "no")
}

script <- path.expand("~/git/obsidian/.claude/scripts/sync_publications.py")
if (!file.exists(script)) {
  quit(save = "no", status = 0)
}

status <- system2("/usr/bin/python3", c("-I", shQuote(script), "--apply"))
if (status != 0) {
  message("sync_obsidian: vault sync failed (status ", status, "); render continues.")
}
