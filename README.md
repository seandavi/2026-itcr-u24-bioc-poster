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

Two local modifications to the vendored library:

1. Heading `show` rule updated from the removed `locate(loc => …)` API to
   `context { counter(heading).get() }` for Typst ≥ 0.12.
2. Import rewired to the local vendored file (no `@local`/`@preview` dependency).

## To do before printing

- [ ] Replace `images/logo.svg` with the real institution / Bioconductor logo.
- [ ] Verify all author names and affiliation numbers against the abstract.
- [ ] Add figures/results to fill columns 2–3 (see below).
- [ ] Confirm the required print size with the conference.

### Adding figures

Drop images in `images/` and reference them from the markdown, e.g.
`![Caption](images/fig1.png){width=100%}`. For computed figures, add an R or
Python code chunk (requires the corresponding engine installed) — Quarto
executes it and embeds the output.
```
