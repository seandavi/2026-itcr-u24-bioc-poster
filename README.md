# Bioconductor U24 — ITCR 2026 Poster

Academic poster built with **Quarto** → **Typst** (PDF output). Content is
driven by the U24 progress-update abstract.

## Render

```bash
quarto render poster.qmd      # -> poster.pdf
quarto preview poster.qmd     # live-reloading preview
```

Requires Quarto ≥ 1.9 (bundles Typst 0.14). No LaTeX toolchain needed.

## Layout

- Source: [`poster.qmd`](poster.qmd). Front-matter YAML controls size, columns,
  authors, affiliations, logo, footer, and keywords; the body is ordinary
  Quarto markdown. Each `#` heading becomes a numbered poster section and the
  text flows across columns automatically.
- Size is set with `size: "48x36"` (width × height, inches, landscape).

## Poster engine (vendored)

The [`quarto-ext/typst-templates`](https://github.com/quarto-ext/typst-templates)
poster format depends on the third-party `typst-poster` package
([pncnmnp/typst-poster](https://github.com/pncnmnp/typst-poster), MIT). Rather
than install it into a global Typst package dir, it is **vendored in-tree** at
`_extensions/quarto-ext/poster/typst-poster-lib.typ` and imported by relative
path — so the repo is self-contained and the template code is reviewable in git.

Three local modifications to the vendored library:

1. Heading `show` rule updated from the removed `locate(loc => …)` API to
   `context { counter(heading).get() }` for Typst ≥ 0.12.
2. Import rewired to the local vendored file (no `@local`/`@preview` dependency).
3. The header logo is optional. With no `institution-logo` set, the title/author
   block spans the full `title-column-size` instead of leaving an empty grid
   cell. This poster runs without a logo and sets `title-column-size: "34"`
   (≈70% of the 48in width).

## Repo activity stats

The "Development Activity" section is generated from **every GitHub repo
carrying the topic [`u24ca289073`](https://github.com/search?q=topic%3Au24ca289073&type=repositories)**
— the grant number. Tag a repo with that topic and it is picked up automatically
on the next refresh; nothing in the poster needs editing.

Stats cover a rolling **365-day** window. Refresh them with:

```bash
Rscript scripts/fetch-repo-stats.R    # writes data/*.csv + data/fetch-meta.json
```

The script authenticates via the `gh` CLI (falling back to `$GITHUB_PAT`, then
`~/.github_pat`) and caches its results into `data/`, which is committed. The
poster reads only those cached files, so **rendering never hits the network** and
is reproducible offline. Re-run the script whenever you want fresher numbers.

Two windows are used deliberately: headline counts use the strict trailing 365
days, while the monthly commit chart is drawn from 12 *complete* calendar months
(a half-month bar at either end would read as a collapse in activity). Bot
accounts are excluded from commit and contributor counts.

## To do before printing

- [ ] Verify all author names and affiliation numbers against the abstract.
- [ ] Replace the remaining figure placeholders in columns 2–3 (see below).
- [ ] Re-run `scripts/fetch-repo-stats.R` shortly before printing.
- [ ] Confirm the required print size with the conference.

### Adding figures

Drop images in `images/` and reference them from the markdown, e.g.
`![Caption](images/fig1.png){width=100%}`. For computed figures, add an R or
Python code chunk (requires the corresponding engine installed) — Quarto
executes it and embeds the output.
```
