# Draw the graphics in the page banners. Each shows data about its own page.
# Rerun occasionally to bring them up to date: Rscript img/heroes/make_heroes.R
library(tidyverse)

light <- "#a9c1d6"
gold <- "#fbbf24"

hero_file <- function(name) here::here("img/heroes", name)

save_hero <- function(plot, name, width = 9, height = 3) {
  png <- withr::local_tempfile(fileext = ".png")
  ggsave(
    png,
    plot + theme_void() + theme(legend.position = "none"),
    device = ragg::agg_png,
    width = width,
    height = height,
    dpi = 150,
    bg = "transparent"
  )
  magick::image_read(png) |>
    magick::image_quantize(64, colorspace = "sRGB") |>
    magick::image_write(hero_file(paste0(name, ".png")))
}

read_pages <- function(dir) {
  here::here(dir) |>
    fs::dir_ls(recurse = TRUE, regexp = "[.]q?md$") |>
    discard(\(x) x == here::here(dir, "index.qmd")) |>
    map(rmarkdown::yaml_front_matter) |>
    discard(\(x) isTRUE(x$draft))
}

# Hyndsight: a dot for each post, stacked by quarter
posts <- tibble(
  date = map_vec(read_pages("hyndsight"), \(x) as.Date(x$date %||% NA))
) |>
  drop_na() |>
  arrange(date) |>
  mutate(
    quarter = lubridate::floor_date(date, "quarter"),
    latest = date == max(date)
  ) |>
  mutate(n = row_number(), .by = quarter)
(ggplot(posts, aes(quarter, n, colour = latest)) +
  geom_point(size = 1.7) +
  scale_colour_manual(values = c(light, gold))) |>
  save_hero("hyndsight")

# Publications: co-authors, joined when they have written together
papers <- read_pages("publications") |>
  map(\(x) str_split_1(x$author %||% "", ",\\s*(and\\s+)?|\\s+and\\s+")) |>
  map(\(x) unique(str_squish(x[x != "" & !str_detect(x, "Hyndman")])))
set.seed(1)
papers |>
  keep(\(x) between(length(x), 2, 8)) |>
  map(\(x) as_tibble(t(combn(sort(x), 2)), .name_repair = ~ c("from", "to"))) |>
  list_rbind() |>
  count(from, to) |>
  tidygraph::as_tbl_graph(directed = FALSE) |>
  mutate(
    papers = map_int(name, \(a) sum(map_lgl(papers, \(x) a %in% x))),
    group = tidygraph::group_components()
  ) |>
  filter(group == 1) |>
  ggraph::ggraph(layout = "stress") |>
  (\(p) {
    p +
      ggraph::geom_edge_link0(colour = light, alpha = 0.45, width = 0.35) +
      ggraph::geom_node_point(aes(size = papers, colour = papers >= 15)) +
      scale_size_area(max_size = 6) +
      scale_colour_manual(values = c(light, gold))
  })() |>
  save_hero("publications")

# Software: a honeycomb of the packages' own stickers
source(here::here("software/software_functions.R"))
# fmt: skip
shown <- c(
  "tsibble", "tsibbledata", "mixtime", "ggtime", "feasts", "fabletools", "fable", "forecast", "conduits",
  "gratis", "thief", "tsfeatures", "seer", "fma", "expsmooth", "fpp2", "fpp3",
  "calcal", "vital", "lookout", "stray", "oddstream", "oddwater", "oddnet", "weird", "distributional"
)
hexes <- rjh_packages() |>
  distinct(package, hex) |>
  deframe()
stickers <- unname(hexes[shown])
stopifnot(!is.na(stickers))
wide <- 150
canvas <- magick::image_blank(9 * wide, round(2.9 * wide), "none")
slots <- tibble(row = rep(1:3, c(9, 8, 9))) |>
  mutate(
    x = (row_number() - 1 + 0.5 * (row == 2)) * wide,
    y = (row - 1) * 0.868 * wide,
    .by = row
  )
for (i in seq_len(nrow(slots))) {
  read <- if (str_ends(stickers[i], "svg")) {
    magick::image_read_svg
  } else {
    magick::image_read
  }
  sticker <- read(stickers[i]) |>
    magick::image_trim() |>
    magick::image_resize(paste0(wide - 6, "x", round(1.155 * wide) - 6, "!"))
  canvas <- magick::image_composite(
    canvas,
    sticker,
    operator = "over",
    offset = sprintf("+%d+%d", round(slots$x[i]), round(slots$y[i]))
  )
}
magick::image_write(
  canvas,
  hero_file("software.webp"),
  format = "webp",
  quality = 85
)

# Seminars: where they were given (those that name a place)
places <- tribble(
  ~pattern                                                , ~long  , ~lat  ,
  "Melbourne|Monash|NUMBAT|WOMBAT|Belz|Victoria|Creswick" ,  145   , -37.8 ,
  "Sydney|NSW|Wollongong|Reserve Bank"                    ,  151.2 , -33.9 ,
  "Canberra|ANU|Academy of Science|Knibbs|Blakers"        ,  149.1 , -35.3 ,
  "Brisbane|QUT"                                          ,  153   , -27.5 ,
  "Cairns"                                                ,  145.8 , -16.9 ,
  "Adelaide"                                              ,  138.6 , -34.9 ,
  "Western Australia"                                     ,  115.9 , -32   ,
  "Auckland"                                              ,  174.8 , -36.9 ,
  "Connecticut"                                           ,  -72.3 ,  41.8 ,
  "New York"                                              ,  -74   ,  40.7 ,
  "Stanford|Mountain View|Sunnyvale|San Francisco"        , -122.2 ,  37.5 ,
  "Riverside|Southern California"                         , -117.4 ,  34   ,
  "San Diego"                                             , -117.2 ,  32.7 ,
  "Boulder"                                               , -105.3 ,  40   ,
  "CDC"                                                   ,  -84.4 ,  33.7 ,
  "Federal Reserve"                                       ,  -77   ,  38.9 ,
  "Banff"                                                 , -115.6 ,  51.2 ,
  "Oxford"                                                ,   -1.3 ,  51.8 ,
  "Cardiff"                                               ,   -3.2 ,  51.5 ,
  "Paris"                                                 ,    2.4 ,  48.9 ,
  "Dijon"                                                 ,    5   ,  47.3 ,
  "Nice"                                                  ,    7.3 ,  43.7 ,
  "Valais"                                                ,    7.6 ,  46.2 ,
  "Eind"                                                  ,    5.5 ,  51.4 ,
  "Rotterdam"                                             ,    4.5 ,  51.9 ,
  "Berlin"                                                ,   13.4 ,  52.5 ,
  "Rostock"                                               ,   12.1 ,  54.1 ,
  "Augsburg"                                              ,   10.9 ,  48.4 ,
  "Prague"                                                ,   14.4 ,  50.1 ,
  "Vienna"                                                ,   16.4 ,  48.2 ,
  "Salzburg"                                              ,   13   ,  47.8 ,
  "Pozna"                                                 ,   16.9 ,  52.4 ,
  "Padua"                                                 ,   11.9 ,  45.4 ,
  "Misurina"                                              ,   12.3 ,  46.6 ,
  "Bologna"                                               ,   11.3 ,  44.5 ,
  "Granada"                                               ,   -3.6 ,  37.2 ,
  "Santander"                                             ,   -3.8 ,  43.5 ,
  "Albacete"                                              ,   -1.9 ,  39   ,
  "Thessaloniki"                                          ,   22.9 ,  40.6 ,
  "Cyprus"                                                ,   33   ,  34.7 ,
  "Colombo"                                               ,   79.9 ,   6.9 ,
  "Kuala Lumpur"                                          ,  101.7 ,   3.1 ,
  "Hong Kong"                                             ,  114.2 ,  22.3 ,
  "Taiwan"                                                ,  121.6 ,  25   ,
  "Beijing"                                               ,  116.4 ,  39.9 ,
  "Nanchang"                                              ,  115.9 ,  28.7 ,
  "Fuzhou"                                                ,  119.3 ,  26.1 ,
  "Seoul"                                                 ,  127   ,  37.6
)
venues <- map_chr(read_pages("seminars"), \(x) x$venue %||% "") |>
  discard(\(x) str_detect(x, regex("online", ignore_case = TRUE)))
visited <- places |>
  mutate(n = map_int(pattern, \(p) sum(str_detect(venues, p)))) |>
  filter(n > 0)
land <- expand_grid(long = seq(-170, 180, 2.5), lat = seq(-54, 74, 2.5)) |>
  filter(!is.na(maps::map.where("world", long, lat)))
(ggplot(land, aes(long, lat)) +
  geom_point(colour = light, alpha = 0.45, size = 0.55) +
  geom_point(aes(size = n), data = visited, colour = gold, alpha = 0.85) +
  scale_size_area(max_size = 5) +
  coord_fixed(1.1)) |>
  save_hero("seminars", 8, 3.2)

# Research team: a branch for each student, ending when they graduated
years <- read_lines(here::here("research-team/index.qmd")) |>
  str_subset("(PhD|MSc|MCom).*(graduated|begun) \\d{4}")
set.seed(3)
students <- tibble(
  year = parse_number(str_extract(years, "(graduated|begun) \\d{4}")),
  current = str_detect(years, "begun")
) |>
  mutate(year = if_else(current, year(today()) + 1, year)) |>
  arrange(year) |>
  mutate(
    id = row_number(),
    y = (((id * 0.618) %% 1) - 0.5) * (0.35 + 0.65 * (year - min(year)) / 32)
  )
root <- min(students$year) - 7
branches <- students |>
  reframe(
    s = seq(0, 1, 0.02),
    x = root + (year - root) * s,
    y = y * (3 * s^2 - 2 * s^3),
    .by = c(id, current)
  )
(ggplot(students, aes(year, y, colour = current)) +
  geom_path(
    aes(x, y, group = id),
    data = branches,
    alpha = 0.6,
    linewidth = 0.4
  ) +
  geom_point(size = 2.6) +
  annotate("point", root, 0, size = 5, colour = light) +
  scale_colour_manual(values = c(light, gold))) |>
  save_hero("team")

# About: highest density regions of Old Faithful eruptions, and the unusual ones
eruptions <- weird::oldfaithful |>
  filter(duration < 400, waiting < 7000) |>
  transmute(
    x = duration,
    y = waiting / 60,
    # Bandwidths are a quarter of those given to kde2d()
    f = rowMeans(
      dnorm(outer(x, x, "-"), sd = 45 / 4) *
        dnorm(outer(y, y, "-"), sd = 14 / 4)
    )
  )
den <- MASS::kde2d(
  eruptions$x,
  eruptions$y,
  h = c(45, 14),
  n = 200,
  lims = c(-20, 340, 35, 130)
)
levels <- quantile(eruptions$f, 1 - c(0.1, 0.25, 0.5, 0.75, 0.9, 0.97, 0.994))
contours <- expand_grid(y = den$y, x = den$x) |> mutate(z = c(den$z))
(ggplot(contours, aes(x, y)) +
  geom_contour(
    aes(z = z, alpha = after_stat(level)),
    breaks = levels,
    colour = light
  ) +
  geom_point(
    # A little beyond the outer contour, so no point touches it
    data = filter(eruptions, f < quantile(f, 0.005)),
    colour = gold,
    size = 1.9
  ) +
  scale_alpha(range = c(0.5, 1))) |>
  save_hero("about")
