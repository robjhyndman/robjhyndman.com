# Render this post with its own locked R packages (rproj.lock).
# If index.qmd has changed, only the chunks affected are re-run (knitr cache).
# If the locked packages have changed, everything is re-run.
export QUARTO_R := $(CURDIR)/.rvenv/bin

render: .rvenv
	quarto render index.qmd --use-freezer -M freeze:auto

preview: .rvenv
	quarto preview index.qmd

# Frozen and cached results don't record package versions, so discard them here
.rvenv: rproj.toml rproj.lock
	rig proj sync
	rm -rf ../../_freeze/hyndsight/$(notdir $(CURDIR)) index_cache
	@touch $@

.PHONY: render preview
