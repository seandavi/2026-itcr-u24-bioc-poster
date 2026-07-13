#!/usr/bin/env Rscript
# Build the poster's data figures from verified source data. Writes SVGs into
# images/, which the poster variants embed. Re-run after editing data/*.csv:
#
#   Rscript scripts/make-figures.R

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(ggplot2)
  library(forcats)
  library(scales)
  library(patchwork)
})

INK <- "#52514e"
MUTED <- "#898781"
GRID <- "#e1e0d9"

# Two-series categorical (validated: worst adjacent CVD ΔE 73.6). Aqua sits
# below 3:1 on white, so both series carry direct value labels — the relief rule.
FMT_COLS <- c(HDF5 = "#2a78d6", Zarr = "#1baf7a")

# Ordinal severity ramp: one hue, monotone light→dark, light end clears 2:1.
# More-is-worse, so colour is redundant with the ordering and the labels.
SEV_COLS <- c(Low = "#dd9090", Medium = "#cf6767", High = "#bf3b3b", Critical = "#8f1f1f")

theme_poster <- function(base_size = 13) {
  theme_minimal(base_size = base_size) +
    theme(
      text = element_text(colour = INK),
      axis.text = element_text(colour = MUTED),
      axis.title = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = GRID, linewidth = 0.3),
      strip.text = element_text(colour = INK, face = "bold", size = rel(1.05)),
      legend.position = "top",
      legend.title = element_blank(),
      legend.margin = margin(0, 0, 0, 0),
      plot.margin = margin(4, 8, 4, 4)
    )
}

# --- 1. ZarrArray vs HDF5 -----------------------------------------------------
# Source: hpages benchmark gist (1.3M Brain Cell dataset, 27,998 x 50,000).
#
# Free y per panel, NOT a shared log axis: writes run 29-784 s while reads run
# 0.4-5 s, and on a log axis geom_col anchors its bars at 1, which renders every
# sub-second read upside down. The comparison the reader needs is HDF5 vs Zarr
# *within* a panel, and every bar is value-labelled, so a free scale is safe.

zarr <- read_csv("data/zarr-benchmark.csv", show_col_types = FALSE) |>
  mutate(
    operation = factor(operation, levels = c("Write", "Block read", "Scattered read")),
    format = factor(format, levels = c("HDF5", "Zarr"))
  )

p_zarr <- ggplot(zarr, aes(chunks, seconds, fill = format)) +
  geom_col(position = position_dodge(width = 0.75), width = 0.66) +
  geom_text(
    aes(label = ifelse(seconds < 10, sprintf("%.1f s", seconds), sprintf("%.0f s", seconds))),
    position = position_dodge(width = 0.75),
    vjust = -0.4, size = 3.4, colour = INK
  ) +
  facet_wrap(~operation, nrow = 1, scales = "free_y") +
  scale_fill_manual(values = FMT_COLS) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.22))) +
  labs(y = NULL) +
  theme_poster() +
  theme(
    panel.grid.major.x = element_blank(),
    axis.text.y = element_blank(),
    panel.grid.major.y = element_blank()
  )

ggsave("images/fig-zarr-benchmark.svg", p_zarr, width = 8, height = 3.2)

# --- 2. Security audit --------------------------------------------------------
# Source: BiocSecurityAudit security_severity_matrix.csv (222 packages audited).

# Two panels side by side: severity as vertical columns (four short labels), and
# category as horizontal bars (long labels need the horizontal run). Composed
# into one SVG so the poster places them as a single figure.

sev <- read_csv("data/security-severity.csv", show_col_types = FALSE) |>
  mutate(severity = factor(severity, levels = c("Critical", "High", "Medium", "Low")))

p_sev <- ggplot(sev, aes(severity, findings, fill = severity)) +
  geom_col(width = 0.7) +
  geom_text(aes(label = findings), vjust = -0.4, size = 4.4, colour = INK, fontface = "bold") +
  scale_fill_manual(values = SEV_COLS, guide = "none") +
  scale_y_continuous(expand = expansion(mult = c(0, 0.16))) +
  labs(subtitle = "683 findings by severity") +
  theme_poster() +
  theme(
    axis.text.y = element_blank(),
    axis.text.x = element_text(colour = INK, size = rel(1.05)),
    panel.grid.major = element_blank(),
    plot.subtitle = element_text(colour = INK, face = "bold", size = rel(1.05))
  )

# Only the security-specific classes. The audit's three largest buckets (OTHER,
# INPUT_VALIDATION, ERROR_HANDLING) are code-quality findings, not exploitable
# vulnerabilities; leading with them would overstate the security story.
cat_df <- read_csv("data/security-category.csv", show_col_types = FALSE) |>
  slice_max(occurrences, n = 8) |>
  mutate(category = fct_reorder(category, occurrences))

p_cat <- ggplot(cat_df, aes(occurrences, category)) +
  geom_col(fill = "#bf3b3b", width = 0.7) +
  geom_text(aes(label = occurrences), hjust = -0.28, size = 3.9, colour = INK) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.2))) +
  labs(subtitle = "Security-specific classes") +
  theme_poster() +
  theme(
    axis.text.x = element_blank(),
    axis.text.y = element_text(colour = INK, size = rel(1.02)),
    panel.grid.major = element_blank(),
    plot.subtitle = element_text(colour = INK, face = "bold", size = rel(1.05))
  )

p_audit <- p_sev + p_cat + patchwork::plot_layout(widths = c(1, 1.45))
ggsave("images/fig-security-audit.svg", p_audit, width = 8, height = 3.0)

message("Wrote images/fig-zarr-benchmark.svg, fig-security-audit.svg")
