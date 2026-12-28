# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is the source for [robjhyndman.com](https://robjhyndman.com), a personal academic website for Rob J Hyndman. It is built with [Quarto](https://quarto.org) and contains a blog, publications list, seminars, and software pages.

## Commands

```bash
make preview    # quarto preview
make build      # quarto render (main site + prato2023/)
make deploy     # make_xml.R + copy static dirs into _site/ + rsync to remote server (requires SSH access); does NOT build, so run make build first
make clean      # Delete _site/
```

The main site excludes `prato2023/` from the default render — it is built separately via `make build`. It renders straight into `../_site/prato2023`; Quarto warns about this (output dir outside the project, so it won't clean the old `site_libs/`), which is expected and accepted — don't "fix" it. It reuses the main site's styling: its `_quarto.yml` theme is `../rjh.scss` and it includes `../header.html`. It links the fonts as `../fonts/fonts.css` in its own `include-in-header` (a `/fonts/fonts.css` link would be rewritten relative to the subproject and 404), so its pages must stay at the subproject's top level.

The book *Unbelievable* moved to https://otexts.com/unbelievable/ (repo OTexts/unbelievable); `.htaccess` redirects the old `/unbelievable/` URLs there.

Two pre-render scripts are listed under `project: pre-render:` in `_quarto.yml`, so Quarto runs them before a full render and at preview start-up (each skips partial renders, e.g. `quarto render file.qmd` or preview re-renders on save). `update_podcast_date.R` bumps `hyndsight/podcasts/index.qmd`'s `date` when `podcasts.qmd` has a newer episode. `software/update_package_meta.R` refreshes `software/package_meta.rds` (CRAN/GitHub metadata and download counts, via `package_meta()` in `software/software_functions.R`) when it is 30+ days old.

## Content architecture

Content lives in section directories, each containing subdirectories with an `index.md` or `index.qmd` file:

- `hyndsight/` — blog posts (`.qmd` for posts with R code, `.md` for static posts)
- `publications/` — research papers and book chapters
- `seminars/` and `talks/` — conference talks and seminars
- `software/`, `research-team/` — other sections

Each section has a `_metadata.yml` with section-wide Quarto options (e.g., custom HTML templates, sidebar settings).

### Front matter conventions

**Blog posts** (`hyndsight/`):
```yaml
date: YYYY-MM-DD
slug: post-slug
title: "Post Title"
image: /img/image.png
categories:
- forecasting
```

**Publications** (`publications/`):
```yaml
bibkey: someKey2024        # must match an entry in ~/git/CV/rjhpubs.bib
author: Author Names
title: Paper Title
date: YYYY-MM-DD
categories: Articles        # or: Book chapters, Working papers, etc.
details: '<em>Journal Name</em> <b>volume</b>(issue), pages'
doi: 10.xxxx/xxxxx
file: paper.pdf              # optional, place file in same directory
```

Files live either flat as `publications/<slug>.md` (current convention for new entries) or as `publications/<slug>/index.md` (older layout, still present for existing entries).

`author`, `title`, `details`, and `doi` are **generated, not hand-edited**: `~/git/CV/scripts/sync_bib_fields.R` (run by `make` or `make papers` in `~/git/CV`, not by Quarto) reads `rjhpubs.bib` there, the single source of truth, and overwrites those fields from the entry matching `bibkey`. It also creates a new `publications/<slug>.md` for any bib entry with no matching file yet (skipping bibkeys listed in `EXCLUDE_KEYS`, e.g. books with their own dedicated page). Edit the bib entry in the CV repo, not the front matter here, to change these fields. `categories` is also regenerated (from the bib entry type) when it contradicts that type, e.g. `Working papers` on what is now an `@article`; a hand-set `Editorials` or `Miscellaneous` on an `@article` is kept. A separate Lua filter, `publications/inject-bibtex.lua`, injects the raw BibTeX entry into the page for the "Cite" section at render time — it reads the same bib file but doesn't touch front matter. The same filter writes Google Scholar `citation_*` meta tags into each publication page's `<head>` from that entry (parsed with pandoc's biblatex reader), with `citation_pdf_url` only for on-site PDFs (`file:`, or a `/...pdf` `link:`). Don't switch on Quarto's `google-scholar: true` instead: it reads only raw front matter (one-string `author`, no journal/pages/PDF) and claims the page is full text.

**Seminars** (`seminars/`):
```yaml
date: YYYY-MM-DD
title: "Talk Title"
venue: Venue Name
slug: talk-slug
aliases:
  - "/short-url"
pdf: https://...        # PDF slides (/talks/x.pdf for files in talks/)
youtube: videoID        # optional YouTube embed (videoID?t=3688 starts part-way)
```

`{{< pdf >}}` and `{{< youtube >}}` show the front-matter `pdf`/`youtube` wherever they're placed in the body; any not placed are added at the end of the page (video first) by `seminars/auto-embed.lua`. With an argument (`{{< pdf URL >}}`, `{{< youtube ID >}}`) they embed anything else, on any page. Both shortcodes are site-wide (`pdf.lua`, `youtube.lua`); `pdf.lua` draws PDFs with PDF.js via `pdf-embed.js`, since iframes of PDFs don't work on mobile, and `fullpage=true` is the CV page's full-window mode. HTML slides use `slides:` + `{{< slides >}}` (`seminars/slides.lua`). Videos and slides show a thumbnail (title slide) and only load the player or deck when clicked: both shortcodes emit a `.click-embed` box and `click-embed.js`, so use `{{< youtube ID >}}` rather than a hand-written YouTube iframe. Publications keep their own `file`/`link` fields (`publications/pubs.ejs`).

The list on `seminars/index.qmd` uses `seminars/seminars.ejs`, which adds Slides and Video badges from the front matter (`slides`, `pdf`, `slideshare`, `speakerdeck`, `figshare`, `youtube`); links written only in the body get no badge.

### News items

News items are stored in `news.yml` (not as individual files). Each entry has: `title`, `href`, `outlet`, `outlet-url`, `date`.

### Shared/reusable content

`podcasts.qmd` is a shared content file included by reference via `{{< include /podcasts.qmd >}}` in blog posts.

## Freeze and caching

`freeze: true` is set globally in `_quarto.yml`. Quarto caches computational outputs in `_freeze/`. R code in `.qmd` files won't re-execute unless you explicitly re-render that file. To force re-execution of a specific file:

```bash
quarto render hyndsight/podcasts/index.qmd --no-cache
```

## Plot fonts

Posts with R plots start with a setup chunk, `source(here::here("plot-setup.R"))` with `#| include: false`, as the OTexts books do with `before-each-chapter.R`. It uses the `otexts` package (`~/git/OTexts/otexts`) to set the text in Fira Sans and the maths written with `TeX()` in the KaTeX fonts (the "BookMath" family), and switches knitr to `ragg_png`, which registered fonts need. It must be a separate chunk before the first plot, because `opts_chunk$set(dev = ...)` only affects later chunks. BookMath's bold and italic faces are KaTeX fonts, so bold or italic text needs `family = "Fira Sans"`.

## RSS feed post-processing

After `quarto render`, run `Rscript make_xml.R` (done automatically by `make deploy`) to merge the publications and seminars RSS feeds into the main `index.xml` feed.

## Styling

The site is light-only: Quarto's default Bootstrap theme plus `rjh.scss` (variables under `scss:defaults`, rules under `scss:rules`). Fonts (Libron for body text, including authors and descriptions in lists; Fira Sans for the whole homepage, and for headings, item titles and dates in lists, menus and badges; Hack for code) are self-hosted in `fonts/`; their `@font-face` rules live in `fonts/fonts.css`, linked as `/fonts/fonts.css` from `include-in-header` in `_quarto.yml` (not `header.html`, which the subprojects share). `fonts/` is a project resource, so renders copy it to `_site/fonts/`. Custom HTML templates for sections live alongside content (e.g., `hyndsight/hyndsight.html`, `publications/publication.html`). The site follows a consistent card/badge/pill visual language across listing pages (homepage, hyndsight, publications, software, seminars) — check existing patterns in `rjh.scss` before introducing new component styles.

### Page banners

The six section pages (Hyndsight, Publications, Software, Seminars, Research team, About) have `title-block-banner: true` and a `body-classes: hero-<name>`, which picks the graphic in `heroes.scss` (`--hero`; not in `rjh.scss`, which `prato2023/` shares, because Quarto would look for the images in `prato2023/`). The graphics are in `img/heroes/`, drawn from each page's own data by `img/heroes/make_heroes.R`; no render runs it, so rerun it by hand to bring them up to date. Hyndsight and Publications use their own `title-block.html`, which adds the banner only when `title-block-banner` is set, so posts and papers don't get one.

## Extensions used

- `quarto-ext/fontawesome` — `{{< fa icon-name >}}` shortcodes
- `schochastics/academicons` — `{{< ai icon-name >}}` shortcodes for academic icons (Google Scholar, ORCID, etc.)
