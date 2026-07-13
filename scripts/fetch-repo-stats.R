#!/usr/bin/env Rscript
# Collect 365-day activity stats for every GitHub repo tagged with the grant
# topic, and cache them under data/ so that rendering the poster never touches
# the network. Re-run this to refresh the numbers:
#
#   Rscript scripts/fetch-repo-stats.R
#
# Auth: uses the `gh` CLI token, else $GITHUB_PAT / $GITHUB_TOKEN, else ~/.github_pat.

suppressPackageStartupMessages({
  library(gh)
  library(dplyr)
  library(purrr)
  library(readr)
  library(lubridate)
  library(jsonlite)
})

TOPIC <- "u24ca289073"
WINDOW_DAYS <- 365
OUT_DIR <- "data"

# Bot accounts commit, but they are not "the team". Excluded from contributor
# counts and from the commit series.
BOT_PATTERN <- "\\[bot\\]$|^(github-actions|dependabot|renovate|codecov|web-flow|actions-user)$"

# Tagged with the grant topic, but not software — reporting them as development
# activity would overstate it. The awesome-list in particular carries more stars
# than any actual package. Training material and project-admin repos are
# deliberately NOT excluded; they are kept in the counts.
NOT_SOFTWARE <- c(
  "seandavi/awesome-cancer-variant-resources",      # curated link list
  "waldronlab/community-bioc-archive",              # Slack text archive
  "seandavi/2026-venice-spatial-hackathon-manuscript", # manuscript
  "billila/pca_scwf_paper",                         # manuscript
  "waldronlab/RaggedExperiment_SoftNote"            # software note (manuscript)
)

github_token <- function() {
  from_env <- Sys.getenv(c("GITHUB_PAT", "GITHUB_TOKEN"))
  from_env <- from_env[nzchar(from_env)]
  if (length(from_env)) return(unname(from_env[1]))

  gh_cli <- suppressWarnings(
    system2("gh", c("auth", "token"), stdout = TRUE, stderr = FALSE)
  )
  if (!is.null(attr(gh_cli, "status")) || !length(gh_cli) || !nzchar(gh_cli[1])) {
    pat_file <- path.expand("~/.github_pat")
    if (file.exists(pat_file)) return(trimws(readLines(pat_file, warn = FALSE)[1]))
    stop("No GitHub token found (tried $GITHUB_PAT, `gh auth token`, ~/.github_pat).")
  }
  trimws(gh_cli[1])
}

TOKEN <- github_token()
now <- Sys.time()

# Two related windows:
#   `since`      - the strict 365-day window. All headline/per-repo stats use it.
#   `fetch_since`- back to the start of that month, so the monthly commit series
#                  can be drawn from 12 COMPLETE calendar months. A half-month
#                  bar at either end would read as a collapse in activity.
since <- now - days(WINDOW_DAYS)
fetch_since <- as_datetime(floor_date(as_date(since), "month"))

since_iso <- format(fetch_since, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
since_date <- format(as.Date(since), "%Y-%m-%d")

# Complete months only: from fetch_since up to the last month that has fully elapsed.
last_complete_month <- floor_date(as_date(now), "month") - months(1)

message("Stats window: ", since_date, " .. ", format(as.Date(now), "%Y-%m-%d"))
message(
  "Commit series: ", format(as_date(fetch_since), "%Y-%m"), " .. ",
  format(last_complete_month, "%Y-%m"), " (complete months)"
)

# --- 1. Which repos carry the grant topic? -----------------------------------

tagged <- gh::gh(
  "/search/repositories",
  q = paste0("topic:", TOPIC),
  per_page = 100,
  .token = TOKEN,
  .limit = 1000
)$items |>
  map_chr("full_name")

repos <- setdiff(tagged, NOT_SOFTWARE)

message("Found ", length(tagged), " repos with topic '", TOPIC, "'")
message(
  "Excluding ", length(intersect(tagged, NOT_SOFTWARE)), " non-software repos; ",
  length(repos), " remain"
)

# A typo'd entry in NOT_SOFTWARE would silently fail to exclude anything.
missing <- setdiff(NOT_SOFTWARE, tagged)
if (length(missing)) {
  warning(
    "NOT_SOFTWARE entries no longer carry the topic (stale?): ",
    paste(missing, collapse = ", ")
  )
}

# --- 2. Per-repo stats via GraphQL -------------------------------------------
# One query per repo gets metadata, releases, in-window issue/PR counts, and the
# first page of in-window commits; `commit_pages()` follows the history cursor.

REPO_QUERY <- '
query($owner: String!, $name: String!, $since: GitTimestamp!, $cursor: String,
      $prq: String!, $iq_open: String!, $iq_closed: String!) {
  repository(owner: $owner, name: $name) {
    nameWithOwner
    description
    url
    isArchived
    stargazerCount
    forkCount
    primaryLanguage { name }
    openIssues: issues(states: OPEN) { totalCount }
    releases(first: 100, orderBy: {field: CREATED_AT, direction: DESC}) {
      nodes { publishedAt }
    }
    defaultBranchRef {
      target {
        ... on Commit {
          history(since: $since, first: 100, after: $cursor) {
            totalCount
            pageInfo { hasNextPage endCursor }
            nodes {
              committedDate
              author { user { login } name }
            }
          }
        }
      }
    }
  }
  mergedPRs: search(query: $prq, type: ISSUE) { issueCount }
  issuesOpened: search(query: $iq_open, type: ISSUE) { issueCount }
  issuesClosed: search(query: $iq_closed, type: ISSUE) { issueCount }
}'

query_repo <- function(full_name, cursor = NULL) {
  parts <- strsplit(full_name, "/", fixed = TRUE)[[1]]
  res <- gh::gh_gql(
    REPO_QUERY,
    # compact(): a NULL `cursor` would serialize as {} rather than JSON null,
    # which GraphQL rejects. $cursor is nullable, so omitting it is correct.
    variables = compact(list(
      owner = parts[1],
      name = parts[2],
      since = since_iso,
      cursor = cursor,
      prq = sprintf("repo:%s is:pr is:merged merged:>=%s", full_name, since_date),
      iq_open = sprintf("repo:%s is:issue created:>=%s", full_name, since_date),
      iq_closed = sprintf("repo:%s is:issue closed:>=%s", full_name, since_date)
    )),
    .token = TOKEN
  )
  # GraphQL reports failures in a 200 body; don't let them pass as empty data.
  if (!is.null(res$errors)) {
    stop(paste(map_chr(res$errors, "message"), collapse = "; "))
  }
  res$data
}

# Walk the commit-history cursor and return every in-window commit.
commit_pages <- function(full_name, first_page) {
  hist <- first_page$repository$defaultBranchRef$target$history
  nodes <- hist$nodes
  page <- 1L
  while (isTRUE(hist$pageInfo$hasNextPage) && page < 30L) {
    nxt <- query_repo(full_name, cursor = hist$pageInfo$endCursor)
    hist <- nxt$repository$defaultBranchRef$target$history
    nodes <- c(nodes, hist$nodes)
    page <- page + 1L
  }
  nodes
}

scrape_repo <- function(full_name) {
  res <- try(query_repo(full_name), silent = TRUE)
  if (inherits(res, "try-error")) {
    warning("Skipping ", full_name, ": ", conditionMessage(attr(res, "condition")))
    return(NULL)
  }
  r <- res$repository

  # Archived repos and repos with no default branch have no history to page.
  has_history <- !is.null(r$defaultBranchRef$target$history)
  commit_nodes <- if (has_history) commit_pages(full_name, res) else list()

  commits <- tibble(
    repo = full_name,
    committed_at = map_chr(commit_nodes, "committedDate", .default = NA_character_),
    author = map_chr(
      commit_nodes,
      \(n) n$author$user$login %||% n$author$name %||% NA_character_
    )
  ) |>
    filter(!is.na(committed_at)) |>
    mutate(committed_at = as_datetime(committed_at)) |>
    filter(!grepl(BOT_PATTERN, author, ignore.case = TRUE))

  releases_in_window <- map_chr(r$releases$nodes, "publishedAt", .default = NA_character_) |>
    as_datetime() |>
    (\(x) sum(!is.na(x) & x >= since))()

  # Per-repo stats are reported on the strict 365-day window, even though we
  # fetched back to the start of that month for the monthly series.
  in_window <- filter(commits, committed_at >= since)

  # Compute these up front: inside tibble() the `commits` column would mask the
  # `commits` data frame for any later column.
  n_commits <- nrow(in_window)
  n_contributors <- n_distinct(in_window$author)

  summary <- tibble(
    repo = full_name,
    description = r$description %||% NA_character_,
    url = r$url,
    archived = r$isArchived,
    language = r$primaryLanguage$name %||% NA_character_,
    stars = r$stargazerCount,
    forks = r$forkCount,
    open_issues = r$openIssues$totalCount,
    commits = n_commits,
    contributors = n_contributors,
    merged_prs = res$mergedPRs$issueCount,
    issues_opened = res$issuesOpened$issueCount,
    issues_closed = res$issuesClosed$issueCount,
    releases = releases_in_window
  )

  message(sprintf(
    "  %-52s %4d commits  %3d PRs  %3d contributors",
    full_name, summary$commits, summary$merged_prs, summary$contributors
  ))

  list(summary = summary, commits = commits)
}

scraped <- map(repos, scrape_repo) |> compact()

repo_stats <- map(scraped, "summary") |> list_rbind()
commit_log <- map(scraped, "commits") |> list_rbind()

# --- 3. Derived tables the poster actually plots ------------------------------

commits_monthly <- commit_log |>
  mutate(month = floor_date(as_date(committed_at), "month")) |>
  filter(month <= last_complete_month) |>
  count(month, name = "commits") |>
  arrange(month)

contributors <- commit_log |>
  filter(committed_at >= since) |>
  count(author, name = "commits", sort = TRUE)

dir.create(OUT_DIR, showWarnings = FALSE)
write_csv(repo_stats, file.path(OUT_DIR, "repo-stats.csv"))
write_csv(commits_monthly, file.path(OUT_DIR, "commits-monthly.csv"))
write_csv(contributors, file.path(OUT_DIR, "contributors.csv"))

write_json(
  list(
    topic = TOPIC,
    window_days = WINDOW_DAYS,
    n_tagged = length(tagged),
    n_excluded = length(intersect(tagged, NOT_SOFTWARE)),
    excluded = intersect(tagged, NOT_SOFTWARE),
    window_start = since_date,
    window_end = format(as.Date(now), "%Y-%m-%d"),
    series_start = format(as_date(fetch_since), "%Y-%m-%d"),
    series_end = format(ceiling_date(last_complete_month, "month") - days(1), "%Y-%m-%d"),
    fetched_at = format(now, "%Y-%m-%d %H:%M:%S %Z"),
    n_repos = nrow(repo_stats)
  ),
  file.path(OUT_DIR, "fetch-meta.json"),
  auto_unbox = TRUE,
  pretty = TRUE
)

message(
  "\nWrote ", nrow(repo_stats), " repos, ",
  sum(repo_stats$commits), " commits, ",
  n_distinct(commit_log$author), " contributors to ", OUT_DIR, "/"
)
