# Create generic hex stickers for vector of package names
generic_stickers <- function(packages) {
  # Check if the stickers already exist
  existing <- fs::dir_ls(here::here("software/stickers/"), glob = "*.png") |>
    fs::path_file() |>
    fs::path_ext_remove()
  packages <- packages[!(packages %in% existing)]
  for (name in packages) {
    create_generic_sticker(name)
  }
}
# Create a generic hex stick
create_generic_sticker <- function(name) {
  empty <- ggplot() +
    theme_void() +
    ggimage::theme_transparent()
  name_length <- nchar(name)
  p_size <- ifelse(name_length < 8, 24, round(24 - (1.1 * name_length - 8)))
  hexSticker::sticker(
    empty,
    package = name,
    p_size = p_size,
    p_y = 1,
    h_fill = "#536878",
    h_size = 2,
    h_color = "#647e91",
    filename = here::here(paste0("software/stickers/", name, ".png"))
  )
}

# Produce html table with info about some packages
# packages is a tibble with all packages
# include is a character vector saying which packages to include and in which order

package_table <- function(packages) {
  z <- packages
  out <- paste0("### ", z$section[1], "\n\n")
  out <- paste0(out, "<div class='package-grid'>")
  for (i in seq(NROW(z))) {
    # Create title with extras
    if (!is.na(z$publication[i])) {
      z$title[i] <- paste0(
        z$title[i],
        ": as described in <a href='/publications/",
        z$publication[i],
        "'>",
        z$citation[i],
        "</a>"
      )
    }
    if (!is.na(z$publication2[i])) {
      z$title[i] <- paste0(
        z$title[i],
        " and <a href='/publications/",
        z$publication2[i],
        "'>",
        z$citation2[i],
        "</a>"
      )
    }
    link <- coalesce(z$url[i], z$github_url[i], z$cran_url[i])
    out <- paste0(out, "\n<div class='package-card'>")
    out <- paste0(
      out,
      "\n  <a href='",
      link,
      "'><img src='",
      z$hex[i],
      "' class='package-hex' alt='",
      z$package[i],
      " hex logo'></a>"
    )
    out <- paste0(out, "\n  <div>")
    out <- paste0(
      out,
      "\n  <a href='",
      link,
      "' class='package-card-name'>",
      z$package[i],
      "</a>",
      "\n  <p class='package-card-desc'>",
      z$title[i],
      ".</p>\n  </div>"
    )
    out <- paste0(out, "\n  <div class='package-card-footer'>")
    if (
      !is.na(z$url[i]) &&
        (is.na(z$github_url[i]) || z$url[i] != z$github_url[i]) &&
        (is.na(z$cran_url[i]) || z$url[i] != z$cran_url[i])
    ) {
      out <- paste0(
        out,
        "<a href='",
        z$url[i],
        "' class='badge badge-small'>Website</a>"
      )
    }
    if (!is.na(z$github_url[i])) {
      out <- paste0(
        out,
        "<a href=",
        z$github_url[i],
        " class='badge badge-small badge-green'>Github</a>"
      )
    }
    if (!is.na(z$cran_url[i])) {
      out <- paste0(
        out,
        "<a href=",
        z$cran_url[i],
        " class='badge badge-small badge-blue'>CRAN</a>"
      )
    }
    if (!is.na(z$downloads[i])) {
      out <- paste0(
        out,
        "<span class='package-card-downloads'>",
        scales::comma(z$downloads[i], accuracy = 1),
        " downloads/month</span>"
      )
    }
    out <- paste0(out, "</div>\n</div>")
  }
  out <- paste0(out, "\n</div>\n\n")
  cat(out)
}

# Add reference info to packages tibble

add_reference <- function(packages, pkg, pub, cite) {
  tmp <- filter(packages, package == pkg)
  if (NROW(tmp) == 0) {
    packages <- packages |>
      bind_rows(tibble(package = pkg))
  }
  pub1 <- packages |>
    filter(package == pkg) |>
    pull(publication) |>
    is.na()
  pub2 <- packages |>
    filter(package == pkg) |>
    pull(publication2) |>
    is.na()
  if (!pub1 & !pub2) {
    stop("Is this a 3rd publication?")
  }
  if (pub1) {
    packages |>
      mutate(
        publication = if_else(package == pkg, pub, publication),
        citation = if_else(package == pkg, cite, citation)
      )
  } else {
    packages |>
      mutate(
        publication2 = if_else(package == pkg, pub, publication2),
        citation2 = if_else(package == pkg, cite, citation2)
      )
  }
}

add_section <- function(packages, section_name, include) {
  # Skip listed packages missing from the metadata, rather than adding NA rows
  missing <- setdiff(include, packages$package)
  if (length(missing) > 0) {
    warning("Not in package metadata: ", paste(missing, collapse = ", "))
    include <- setdiff(include, missing)
  }
  out <- packages |>
    filter(!(package %in% include))
  inc <- packages |>
    filter(package %in% include) |>
    mutate(section = section_name)
  inc <- inc[match(include, inc$package), ]
  bind_rows(out, inc)
}

# Metadata (incl. downloads) for CRAN and Github packages.
# The query is slow, so the result is cached in software/package_meta.rds
# and only refreshed when older than max_age days (or when refresh = TRUE).
# The cache is also invalidated when this function's code or the list of
# Github repos changes, as recorded in its "key" attribute.
package_meta <- function(max_age = 30, refresh = FALSE) {
  cache <- here::here("software/package_meta.rds")
  # Github repos
  github <- read.table("~/git/CV/github_r_repos.txt")$V1
  key <- list(code = deparse(sys.function()), github = sort(github))
  if (!refresh && fs::file_exists(cache)) {
    age <- Sys.Date() - anytime::anydate(fs::file_info(cache)$modification_time)
    meta <- readRDS(cache)
    if (age < max_age && identical(attr(meta, "key"), key)) {
      return(meta)
    }
  }
  # Combine CRAN and github repos
  meta <- pkgmeta::get_meta(
    cran_author = "Hyndman",
    include_downloads = TRUE,
    start = as.character(lubridate::ymd(Sys.Date() - 91)),
    github_repos = github
  ) |>
    # Average monthly downloads in last 3 months
    mutate(downloads = downloads / 3)
  attr(meta, "key") <- key
  saveRDS(meta, file = cache)
  meta
}

# Packages tibble with hex stickers, references and sections added
rjh_packages <- function() {
  cran_github <- package_meta() |>
    mutate(
      url = if_else(
        url == "https://OTexts.com/fpp3/",
        "http://pkg.robjhyndman.com/fpp3/",
        url
      )
    )
  # Add location of hex stickers
  hex_stickers <- tribble(
    ~package                                                                              ,
    ~hex                                                                                  ,
    "mixtime"                                                                             ,
    "https://pkg.mitchelloharawild.com/mixtime/logo.svg"                                  ,
    "conformalForecast"                                                                   ,
    "https://xqnwang.github.io/conformalForecast/logo.svg"                                ,
    "distributional"                                                                      ,
    "https://github.com/mitchelloharawild/distributional/raw/main/hex/distributional.png" ,
    "cricketdata"                                                                         ,
    "http://pkg.robjhyndman.com/cricketdata/reference/figures/cricketdata.png"            ,
    "conduits"                                                                            ,
    "https://github.com/PuwasalaG/conduits/raw/master/man/figures/logo.png"               ,
    "fable"                                                                               ,
    "https://fable.tidyverts.org/reference/figures/logo.png"                              ,
    "fabletools"                                                                          ,
    "https://github.com/tidyverts/fabletools/raw/main/man/figures/logo.svg"               ,
    "fasster"                                                                             ,
    "stickers/fasstersticker.resized.png"                                                 ,
    "feasts"                                                                              ,
    "https://feasts.tidyverts.org/reference/figures/logo.png"                             ,
    "forecast"                                                                            ,
    "https://pkg.robjhyndman.com/forecast/reference/figures/logo.png"                     ,
    "gghdr"                                                                               ,
    "https://sayani07.github.io/gghdr/reference/figures/logo.png"                         ,
    "gratis"                                                                              ,
    "https://github.com/ykang/gratis/raw/master/man/figures/logo.png"                     ,
    "gravitas"                                                                            ,
    "https://github.com/Sayani07/gravitas/raw/master/man/figures/logo.png"                ,
    "hts"                                                                                 ,
    "stickers/htssticker.resized.png"                                                     ,
    "lookout"                                                                             ,
    "https://sevvandi.github.io/lookout/reference/figures/logo.png"                       ,
    "oddnet"                                                                              ,
    "https://raw.githubusercontent.com/sevvandi/oddnet/master/man/figures/oddnet.png"     ,
    "oddstream"                                                                           ,
    "https://github.com/pridiltal/oddstream/raw/master/man/figures/logo.png"              ,
    "oddwater"                                                                            ,
    "https://github.com/pridiltal/oddwater/raw/master/man/fig/logo.png"                   ,
    "rticles"                                                                             ,
    "https://pkgs.rstudio.com/rticles/logo.png"                                           ,
    "seer"                                                                                ,
    "https://github.com/thiyangt/seer/raw/master/logo/seer.png"                           ,
    "stray"                                                                               ,
    "https://github.com/pridiltal/stray/raw/master/man/figures/logo.png"                  ,
    "sugrrants"                                                                           ,
    "stickers/sugrrantssticker.resized.png"                                               ,
    "thief"                                                                               ,
    "https://pkg.robjhyndman.com/thief/reference/figures/logo.png"                        ,
    "tsibble"                                                                             ,
    "https://tsibble.tidyverts.org/reference/figures/logo.png"                            ,
    "tsibbledata"                                                                         ,
    "https://tsibbledata.tidyverts.org/reference/figures/logo.png"                        ,
    "vitae"                                                                               ,
    "https://pkg.mitchelloharawild.com/vitae/reference/figures/logo.png"                  ,
    "vital"                                                                               ,
    "https://pkg.robjhyndman.com/vital/reference/figures/vital-hex.png"                   ,
    "weird"                                                                               ,
    "https://pkg.robjhyndman.com/weird/reference/figures/weird-hex.png"                   ,
    "fpp2"                                                                                ,
    "https://pkg.robjhyndman.com/fpp2/logo.png"                                           ,
    "fpp3"                                                                                ,
    "https://pkg.robjhyndman.com/fpp3/logo.png"                                           ,
    "ozbabynames"                                                                         ,
    "https://pkg.robjhyndman.com/ozbabynames/logo.png"                                    ,
    "spiderorchid"                                                                        ,
    "https://numbats.github.io/spiderorchid/reference/figures/spiderorchid-hex.png"       ,
    "pkgmeta"                                                                             ,
    "https://pkg.robjhyndman.com/pkgmeta/reference/figures/pkgmeta-hex.png"               ,
    "eechidna"                                                                            ,
    "stickers/eechidna.png"                                                               ,
    "calcal"                                                                              ,
    "https://pkg.robjhyndman.com/calcal/logo.png"                                         ,
    "ggtime"                                                                              ,
    "https://github.com/mitchelloharawild/ggtime/raw/main/hex/ggtime.png"                 ,
    "expsmooth"                                                                           ,
    "https://pkg.robjhyndman.com/expsmooth/reference/figures/expsmooth-hex.png"           ,
    "fma"                                                                                 ,
    "https://pkg.robjhyndman.com/fma/reference/figures/fma-hex.png"                       ,
    "hdrcde"                                                                              ,
    "https://pkg.robjhyndman.com/hdrcde/reference/figures/hdrcde-hex.png"                 ,
    "tsfeatures"                                                                          ,
    "https://pkg.robjhyndman.com/tsfeatures/reference/figures/tsfeatures-hex.png"
  )
  packages <- cran_github |> left_join(hex_stickers, by = "package")

  # Exclude packages I haven't had much to do with or are outdated or archived
  # (before generating stickers, so none are created for excluded packages)
  packages <- packages |>
    filter(
      !package %in%
        c(
          "anomalous",
          "bayesforecast",
          "DescTools",
          "fracdiff",
          "nortsTest",
          "rmarkdown",
          "robets",
          "smoothAPC",
          "fpp",
          "icons",
          "TACforecasting"
        )
    )

  # Create generic hex stickers where they don't exist
  packages |>
    filter(is.na(hex)) |>
    pull(package) |>
    generic_stickers()
  packages <- packages |>
    mutate(
      hex = if_else(!is.na(hex), hex, paste0("stickers/", package, ".png"))
    )

  # Add reference links to related papers
  # Syntax: package, publication slug, citation
  references <- packages |>
    select(package) |>
    # Avoid duplicates
    distinct() |>
    mutate(
      publication = NA_character_,
      citation = NA_character_,
      publication2 = NA_character_,
      citation2 = NA_character_
    ) |>
    add_reference("bfast", "bfast1", "Verbesselt et al (2010a)") |>
    add_reference("bfast", "bfast2", "Verbesselt et al (2010b)") |>
    add_reference(
      "demography",
      "coherentfdm",
      "Hyndman, Booth & Yasmeen (2013)"
    ) |>
    add_reference("demography", "funcfor", "Hyndman & Ullah (2007)") |>
    add_reference("eechidna", "elections", "Forbes, Cook & Hyndman (2020)") |>
    add_reference(
      "forecast",
      "automatic-forecasting",
      "Hyndman & Khandakar (2008)"
    ) |>
    add_reference(
      "gghdr",
      "computing-and-graphing-highest-density-regions",
      "Hyndman (1996)"
    ) |>
    add_reference("gratis", "gratis", "Kang, Hyndman & Li (2020)") |>
    add_reference(
      "gravitas",
      "gravitas",
      "Gupta, Hyndman, Cook & Unwin (2020)"
    ) |>
    add_reference(
      "hdrcde",
      "computing-and-graphing-highest-density-regions",
      "Hyndman (1996)"
    ) |>
    add_reference(
      "hdrcde",
      "estimating-and-visualizing-conditional-densities",
      "Hyndman, Bashtannyk & Grunwald (1996)"
    ) |>
    add_reference(
      "hts",
      "hierarchical",
      "Hyndman, Ahmed, Athanasopoulos & Shang (2011)"
    ) |>
    add_reference(
      "hts",
      "mint",
      "Wickramasuriya, Athanasopoulos & Hyndman (2019)"
    ) |>
    add_reference(
      "lookout",
      "lookout",
      "Kandanaarachchi and Hyndman (2021)"
    ) |>
    add_reference(
      "MEFM",
      "peak-electricity-demand",
      "Hyndman & Fan (2010)"
    ) |>
    add_reference(
      "oddstream",
      "oddstream",
      "Talagala, Hyndman, Smith-Miles, Kandanaarachichi & Muñoz (2020)"
    ) |>
    add_reference(
      "oddwater",
      "oddwater",
      "Talagala, Hyndman, Leigh, Mengersen & Smith-Miles (2019)"
    ) |>
    add_reference("rainbow", "rainbow-fda", "Hyndman & Shang (2010)") |>
    add_reference(
      "seer",
      "fforms",
      "Talagala, Hyndman & Athanasopoulos (2018)"
    ) |>
    add_reference(
      "Rsfar",
      "sfar",
      "Zamani, Haghbin, Hashemi & Hyndman (2001)"
    ) |>
    add_reference("stR", "str", "Dokumentov & Hyndman (2020)") |>
    add_reference(
      "stray",
      "stray",
      "Talagala, Hyndman & Smith-Miles (2021)"
    ) |>
    add_reference(
      "sugrrants",
      "calendar-vis",
      "Wang, Cook & Hyndman (2020)"
    ) |>
    add_reference(
      "thief",
      "temporal-hierarchies",
      "Athanasopoulos et al (2017)"
    ) |>
    add_reference(
      "tsfeatures",
      "icdm2015",
      "Hyndman, Wang & Laptev (2015)"
    ) |>
    add_reference(
      "tsfeatures",
      "ts-feature-space",
      "Kang, Hyndman & Smith-Miles (2017)"
    ) |>
    add_reference(
      "conformalForecast",
      "cpts.html",
      "Wang & Hyndman (2024)"
    ) |>
    add_reference("conduits", "condnormts.html", "Gamakumara et al (2023)") |>
    add_reference("tsibble", "tsibble", "Wang, Cook & Hyndman (2020)") |>
    add_reference("oddnet", "oddnet", "Kandanaarachchi & Hyndman (2022)") |>
    add_reference("feasts", "fpp3", "Hyndman & Athanasopoulos (2021)") |>
    add_reference("fable", "fpp3", "Hyndman & Athanasopoulos (2021)") |>
    add_reference("fabletools", "fpp3", "Hyndman & Athanasopoulos (2021)")

  packages <- left_join(packages, references)

  # Improved titles for books and others
  extended_titles <- tribble(
    ~package                                                                                                                                                                                     ,
    ~alt_title                                                                                                                                                                                   ,
    "compenginets"                                                                                                                                                                               ,
    "Time series data from <a href='https://www.comp-engine.org/'>comp-engine.org</a>"                                                                                                           ,
    "expsmooth"                                                                                                                                                                                  ,
    "Data sets from <a href='http://www.exponentialsmoothing.net/'>Hyndman, Koehler, Ord & Snyder (2008), <i>Forecasting with exponential smoothing: the state space approach</i>, Springer</a>" ,
    "fma"                                                                                                                                                                                        ,
    "Data sets from <a href='https://robjhyndman.com/forecasting/'>Makridakis, Wheelwright & Hyndman (1998), <i>Forecasting: methods and applications</i>, Wiley</a>"                            ,
    "fpp2"                                                                                                                                                                                       ,
    "Data sets from <a href='https://OTexts.com/fpp2'>Hyndman & Athanasopoulos (2018) <i>Forecasting: principles and practice</i>, 2nd edition, OTexts</a>"                                      ,
    "fpp3"                                                                                                                                                                                       ,
    "Data sets from <a href='https://OTexts.com/fpp3'>Hyndman & Athanasopoulos (2021) <i>Forecasting: principles and practice</i>, 3rd edition, OTexts</a>"                                      ,
    "weird"                                                                                                                                                                                      ,
    "Functions and data sets from <a href='https://OTexts.com/weird/'>Hyndman (2024) <i>That's weird: anomaly detection using R</i>, OTexts</a>"                                                 ,
  )
  packages <- packages |>
    left_join(extended_titles, by = "package") |>
    mutate(title = if_else(is.na(alt_title), title, alt_title))

  # Fix URL of weird
  packages <- packages |>
    mutate(
      url = if_else(
        package == "weird",
        "https://pkg.robjhyndman.com/weird/",
        url
      )
    )
  # Add in section information
  packages <- packages |>
    arrange(package) |>
    add_section(
      "Tidy time series analysis and forecasting",
      c(
        "tsibble",
        "tsibbledata",
        "mixtime",
        "ggtime",
        "feasts",
        "fabletools",
        "fable",
        "fable.binary",
        "fasster",
        "sugrrants",
        "gravitas"
      )
    ) |>
    add_section(
      "Other time series analysis and forecasting",
      c(
        "forecast",
        "gratis",
        "hts",
        "thief",
        "tsfeatures",
        "bfast",
        "conduits",
        "seer",
        "stR",
        "MEFM"
      )
    ) |>
    add_section(
      "Time series data",
      c(
        "fma",
        "expsmooth",
        "fpp2",
        "fpp3",
        "Mcomp",
        "tscompdata",
        "tsdl",
        "compenginets"
      )
    ) |>
    add_section(
      "Anomaly detection",
      c(
        "weird",
        "lookout",
        "stray",
        "oddstream",
        "oddwater",
        "oddnet"
      )
    ) |>
    add_section(
      "Functional data and demography",
      c(
        "vital",
        "demography",
        "fds",
        "ftsa",
        "rainbow",
        "Rsfar",
        "addb"
      )
    ) |>
    add_section(
      "Rmarkdown",
      c(
        "rticles",
        "vitae",
        "binb",
        "monash"
      )
    ) |>
    replace_na(list(section = "Other"))
  # Put other packages last
  packages <- bind_rows(
    packages |> filter(section != "Other"),
    packages |> filter(section == "Other"),
  )
  packages
}

quarto_extension <- function(repo, description) {
  section_id <- paste0("monash-", repo, "-template")
  if (repo == "ims-journals") {
    repo <- "robjhyndman/quarto-ims-journals"
    repo_url <- paste0("https://github.com/", repo)
    section <- "IMS Journal Template"
    img <- "https://robjhyndman.com/img/ims.jpg"
  } else {
    repo_url <- paste0("https://github.com/quarto-monash/", repo)
    section <- paste(
      "Monash",
      tools::toTitleCase(
        if (repo == "workingpaper") {
          "Working paper"
        } else if (repo == "honours-thesis") {
          "Honours thesis"
        } else {
          repo
        }
      ),
      "Template"
    )
    if (repo == "unit") {
      img <- "https://robjhyndman.com/img/iml.png"
    } else {
      img <- paste0(
        repo_url,
        "/raw/main/examples/",
        if (repo == "presentation") "pdftemplate" else "template",
        ".png"
      )
    }
    repo <- paste0("quarto-monash/", repo)
  }
  cat(
    "<div class='template-card'>\n<a href='",
    repo_url,
    "' class='template-card-img-link'><img src='",
    img,
    "' class='template-card-img' alt='",
    section,
    " example'></a>\n<div class='template-card-body'>\n\n#### [",
    section,
    "](",
    repo_url,
    ")\n\n",
    description,
    ".\n\n<pre class='template-card-cmd'><code>quarto use template ",
    repo,
    "</code></pre>\n</div>\n</div>\n\n",
    sep = ""
  )
}

# Packages in the banner honeycomb and the top left corner of each hex, in units
# of the hex spacing. Used to draw the image (img/heroes/make_heroes.R) and to
# link it (hero_links()), so rerun make_heroes.R after changing it.
hero_hexes <- function() {
  # fmt: skip
  shown <- c(
    "tsibble", "tsibbledata", "mixtime", "ggtime", "feasts", "fabletools", "fable", "forecast", "conduits",
    "gratis", "thief", "tsfeatures", "seer", "fma", "expsmooth", "fpp2", "fpp3",
    "calcal", "vital", "lookout", "stray", "oddstream", "oddwater", "oddnet", "weird", "distributional"
  )
  tibble(package = shown, row = rep(1:3, c(9, 8, 9))) |>
    mutate(
      x = row_number() - 1 + 0.5 * (row == 2),
      y = (row - 1) * 0.868,
      .by = row
    )
}

# Transparent links to lay over the banner honeycomb. Hidden from keyboards and
# screen readers, which have the same links in the package cards.
hero_links <- function(packages) {
  hexes <- hero_hexes() |>
    left_join(
      packages |>
        transmute(package, link = coalesce(url, github_url, cran_url)) |>
        distinct(package, .keep_all = TRUE),
      by = "package"
    ) |>
    drop_na(link)
  cat(
    # A raw block, or pandoc adds line breaks to the titles
    "\n```{=html}",
    "<svg class='hero-hexes' viewBox='0 0 9 2.9' aria-hidden='true'>",
    paste0(
      "<a href='",
      hexes$link,
      "' tabindex='-1'><title>",
      hexes$package,
      "</title><polygon transform='translate(",
      hexes$x,
      " ",
      hexes$y,
      ")' points='.48,0 .96,.28 .96,.835 .48,1.115 0,.835 0,.28'/></a>"
    ),
    "</svg>",
    "```\n",
    sep = "\n"
  )
}
