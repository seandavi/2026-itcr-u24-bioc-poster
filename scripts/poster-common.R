# Shared setup for every poster variant: cached data, colour tokens, and the
# Typst stat-tile helpers. Sourced from the setup chunk of each poster*.qmd.

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(scales)
  library(jsonlite)
  library(knitr)
})

repo_stats <- read_csv("data/repo-stats.csv", show_col_types = FALSE)
contributors <- read_csv("data/contributors.csv", show_col_types = FALSE)
commits_monthly <- read_csv("data/commits-monthly.csv", show_col_types = FALSE)
meta <- read_json("data/fetch-meta.json", simplifyVector = TRUE)

# --- Headline figures --------------------------------------------------------

n_repos <- nrow(repo_stats)
n_active <- sum(repo_stats$commits > 0)
n_commits <- sum(repo_stats$commits)
n_prs <- sum(repo_stats$merged_prs)
n_people <- nrow(contributors)
n_releases <- sum(repo_stats$releases)
n_stars <- sum(repo_stats$stars)   # cumulative, all-time — not a 365-day count
n_forks <- sum(repo_stats$forks)   # likewise cumulative
n_closed <- sum(repo_stats$issues_closed)
n_opened <- sum(repo_stats$issues_opened)
close_rate <- round(100 * n_closed / n_opened)

# --- Colour tokens -----------------------------------------------------------
# The value carries the accent; labels stay in recessive ink. Colour is
# decorative on the tiles — every one is legible from its text alone.

BLUE <- "#2a78d6"
BLUE_DARK <- "#1a5276"
INK <- "#52514e"
MUTED <- "#898781"
TILE_BG <- "#eef3f9"
ACCENT_BG <- "#e6eff7"

# --- Typst helpers -----------------------------------------------------------

# Card and tile type is set in absolute points, so it does NOT follow the
# `body-font-size` in the poster YAML. Scale it here when the page shrinks,
# otherwise the prose shrinks and the cards do not — and a card-heavy column
# overflows. 1.0 = the 48x36 sizing; the 44x33 print size uses ~0.85.
SCALE <- as.numeric(Sys.getenv("POSTER_SCALE", "1"))
pt <- function(x) round(x * SCALE)

# A stat tile: big number over a caption.
kpi_tile <- function(value, label, value_size = pt(58), label_size = pt(20)) {
  sprintf(
    'box(fill: rgb("%s"), radius: 8pt, inset: 16pt, width: 100%%)[
       #align(center)[
         #text(size: %dpt, weight: "bold", fill: rgb("%s"))[%s]
         #linebreak()
         #text(size: %dpt, fill: rgb("%s"))[%s]
       ]
     ]',
    TILE_BG, value_size, BLUE_DARK, value, label_size, INK, label
  )
}

# Lay tiles out `ncol` across as a Typst grid.
kpi_grid <- function(tiles, ncol = 3) {
  cat("```{=typst}\n#grid(\n  columns: (")
  cat(paste(rep("1fr", ncol), collapse = ", "))
  cat("),\n  column-gutter: 14pt,\n  row-gutter: 14pt,\n  ")
  cat(paste(tiles, collapse = ",\n  "))
  cat("\n)\n```\n")
}

# A titled callout card — used for the "miscellaneous"/product-catalogue panels.
# `body` is Typst markup; keep it short.
card <- function(title, body, status = NULL) {
  status_line <- if (is.null(status)) "" else sprintf(
    '#text(size: %dpt, fill: rgb("%s"))[%s] #linebreak()', pt(18), BLUE, status
  )
  sprintf(
    'box(fill: rgb("%s"), radius: 8pt, inset: %dpt, width: 100%%)[
       #text(size: %dpt, weight: "bold", fill: rgb("%s"))[%s] #linebreak()
       %s
       #text(size: %dpt, fill: rgb("%s"))[%s]
     ]',
    TILE_BG, pt(14), pt(26), BLUE_DARK, title, status_line, pt(22), INK, body
  )
}

card_grid <- function(cards, ncol = 2) {
  cat("```{=typst}\n#grid(\n  columns: (")
  cat(paste(rep("1fr", ncol), collapse = ", "))
  cat("),\n  column-gutter: 14pt,\n  row-gutter: 14pt,\n  ")
  cat(paste(cards, collapse = ",\n  "))
  cat("\n)\n```\n")
}
