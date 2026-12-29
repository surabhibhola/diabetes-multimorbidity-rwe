# ===== Figures: Part 1 MEPS study (Figures 1 to 3) and Part 2 synthetic claims demonstration (Figures 4 and 5) =====
library(DBI); library(duckdb); library(readr); library(dplyr); library(tidyr); library(ggplot2); library(scales)

# Shared labels, colors and theme (blue = MEPS real-world data, orange = synthetic claims)
grp0 <- "Diabetes Without Heart Disease or Stroke"
grp1 <- "Diabetes With Heart Disease or Stroke"
col_meps  <- "#0072B2"
col_synth <- "#E69F00"
fig_theme <- theme_minimal(base_size = 12) +
  theme(plot.title.position = "plot", plot.caption.position = "plot",
        plot.title = element_text(size = 12, face = "bold"),
        plot.caption = element_text(hjust = 0, size = 8.5, lineheight = 1.1),
        axis.title = element_text(size = 10.5), panel.grid.major.x = element_blank())
dir.create("results/figures", recursive = TRUE, showWarnings = FALSE)

# Flow diagram builder: main boxes down the left, exclusion boxes to the right, final groups at the bottom
flow_diagram <- function(att, box_labels, excl_reasons, groups, bottom = NULL, fill_col) {
  att <- att |> arrange(step) |> mutate(excluded = lag(n) - n) |>
    filter(step == 1 | excluded > 0)                       # criteria that excluded no one are noted in the caption
  bw <- 3.2; bh <- 0.75; gap <- 1.5
  main <- att |> mutate(x = 0, y = -(row_number() - 1) * gap,
                        lab = paste0(box_labels[as.character(step)], "\n(n = ", comma(n), ")"))
  excl <- main |> filter(step > 1) |>
    mutate(x = 3.9, y = y + gap / 2,
           lab = paste0("Excluded (n = ", comma(excluded), "):\n", excl_reasons[as.character(step)]))
  y_grp <- min(main$y) - gap * 1.2
  grp <- tibble(x = c(-1.9, 1.9), y = y_grp,
                lab = paste0(c(grp0, grp1), "\n(n = ", comma(groups), ")"))
  boxes <- bind_rows(main |> mutate(type = "main"), excl |> mutate(type = "excl"), grp |> mutate(type = "main"))
  arrows <- bind_rows(
    tibble(x = 0, xend = 0, y = head(main$y, -1) - bh / 2, yend = tail(main$y, -1) + bh / 2),    # main flow
    tibble(x = 0, xend = 3.9 - bw / 2, y = excl$y, yend = excl$y),                              # to exclusions
    tibble(x = 0, xend = 0, y = min(main$y) - bh / 2, yend = y_grp + bh / 2 + 0.3),           # to the split
    tibble(x = c(-1.9, 1.9), xend = c(-1.9, 1.9), y = y_grp + bh / 2 + 0.3, yend = y_grp + bh / 2))
  split_line <- tibble(x = -1.9, xend = 1.9, y = y_grp + bh / 2 + 0.3, yend = y_grp + bh / 2 + 0.3)
  if (!is.null(bottom)) {                                   # optional row under each group (MEPS analytic sample)
    y_bot <- y_grp - gap
    boxes  <- bind_rows(boxes, tibble(x = c(-1.9, 1.9), y = y_bot, lab = bottom, type = "main"))
    arrows <- bind_rows(arrows, tibble(x = c(-1.9, 1.9), xend = c(-1.9, 1.9), y = y_grp - bh / 2, yend = y_bot + bh / 2))
  }
  ggplot() +
    geom_tile(data = boxes, aes(x, y, width = bw, height = bh, fill = type), colour = "grey30", linewidth = 0.4) +
    geom_text(data = boxes, aes(x, y, label = lab), size = 3, lineheight = 0.95) +
    geom_segment(data = arrows, aes(x = x, xend = xend, y = y, yend = yend),
                 arrow = arrow(length = unit(0.12, "cm"), type = "closed"), linewidth = 0.4) +
    geom_segment(data = split_line, aes(x = x, xend = xend, y = y, yend = yend), linewidth = 0.4) +
    scale_fill_manual(values = c(main = alpha(fill_col, 0.12), excl = "grey95"), guide = "none") +
    coord_cartesian(xlim = c(-3.6, 5.6), clip = "off") +
    theme_void(base_size = 12) +
    theme(plot.title.position = "plot", plot.caption.position = "plot",
          plot.title = element_text(size = 12, face = "bold", margin = margin(b = 10)),
          plot.caption = element_text(hjust = 0, size = 8.5, lineheight = 1.1, margin = margin(t = 10)),
          plot.margin = margin(10, 10, 10, 10))
}

# Figure 1 inputs: MEPS attrition plus group sizes for the cohort and the analytic sample
att_meps <- read_csv("results/tables/table1_attrition_meps.csv", show_col_types = FALSE)
con  <- dbConnect(duckdb(), "data/processed/rwe.duckdb", read_only = TRUE)
meps <- dbGetQuery(con, "SELECT comparison_group, in_cohort, hypertension_flag, high_cholesterol_flag FROM meps_analytic")
dbDisconnect(con, shutdown = TRUE)
meps_n <- meps |>
  filter(coalesce(in_cohort, FALSE)) |>
  mutate(analytic = !is.na(hypertension_flag) & !is.na(high_cholesterol_flag)) |>
  group_by(comparison_group) |>
  summarise(cohort = n(), analytic = sum(analytic),
            miss_htn = sum(is.na(hypertension_flag)), miss_chol = sum(is.na(high_cholesterol_flag)), .groups = "drop") |>
  arrange(match(comparison_group, c("0 conditions", "1+ conditions")))
print(meps_n)
stopifnot(sum(meps_n$cohort) == min(att_meps$n))           # groups add up to the final cohort

# Figure 1: MEPS cohort selection
boxes_meps   <- c("1" = "MEPS Panel 28 respondents", "2" = "Aged 18 or older at end of 2023",
                  "3" = "Reported a diabetes diagnosis in 2023", "4" = "Responded in all 5 interview rounds")
reasons_meps <- c("2" = "Younger than 18 at end of 2023", "3" = "No diabetes diagnosis reported in 2023",
                  "4" = "Did not respond in all 5 interview rounds")
excl_txt <- with(meps_n, if_else(cohort == analytic, "No exclusions",
                                 paste0("Excluded: missing hypertension (n = ", miss_htn, ")\nor high cholesterol (n = ", miss_chol, ")")))
bottom_meps <- paste0("Included in adjusted models (n = ", comma(meps_n$analytic), ")\n", excl_txt)
f1 <- flow_diagram(att_meps, boxes_meps, reasons_meps, meps_n$cohort, bottom_meps, col_meps) +
  labs(title = "Figure 1. Selection of the Study Cohort, MEPS Panel 28, 2023 to 2024",
       caption = paste0("Eligibility was assessed in 2023 (baseline); outcomes were measured in 2024 (follow-up). ",
                        "No respondents were excluded for invalid condition answers,\nmissing expenditures or nonpositive weights. ",
                        "Adjusted models use complete cases (n = ", comma(sum(meps_n$analytic)), "); unadjusted estimates use the full cohort (n = ",
                        comma(sum(meps_n$cohort)), ").\nHeart disease: self-reported coronary heart disease, angina or myocardial infarction. ",
                        "Stroke: self-reported.\n",
                        "Abbreviations: MEPS, Medical Expenditure Panel Survey.\n",
                        "Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024."))
ggsave("results/figures/fig1_flow_meps.png", f1, width = 9, height = 8, dpi = 300, bg = "white")

# Figure 2: unadjusted mean 2024 expenditures by group, survey-weighted with 95% CIs
t3 <- read_csv("results/tables/table3_outcomes_meps.csv", show_col_types = FALSE) |>
  filter(outcome == "Mean Total Spending, 2024 ($)") |>
  mutate(group = if_else(grepl("Without", group), grp0, grp1),
         group = factor(group, levels = c(grp0, grp1)))
f2 <- ggplot(t3, aes(group, estimate, ymin = lo, ymax = hi)) +
  geom_pointrange(colour = col_meps, size = 0.7, linewidth = 0.8) +
  geom_text(aes(label = dollar(estimate, accuracy = 1)), nudge_x = 0.18, hjust = 0, size = 3.5) +
  scale_x_discrete(labels = label_wrap(25)) +
  scale_y_continuous(labels = dollar, limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
  labs(x = NULL, y = "Mean Expenditures per Person, 2024 (95% CI)",
       title = "Figure 2. Unadjusted Mean Total Health Care Expenditures in 2024 by Heart Disease or Stroke Status",
       caption = paste0("Survey-weighted, unadjusted means with 95% CIs (n = ", comma(sum(meps_n$cohort)),
                        "). Expenditures include all sources of payment.\nAdjusted estimates are shown in Figure 3. ",
                        "Heart disease: self-reported coronary heart disease, angina or myocardial infarction. Stroke: self-reported.\n",
                        "Abbreviations: CI, confidence interval; MEPS, Medical Expenditure Panel Survey.\n",
                        "Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024.")) +
  fig_theme
ggsave("results/figures/fig2_meps_spending.png", f2, width = 10, height = 5.5, dpi = 300, bg = "white")

# Figure 3: forest plot of adjusted results (ratios on a log scale)
mr <- read_csv("results/tables/model_results_meps.csv", show_col_types = FALSE)
pick <- function(a, m) mr |> filter(analysis == a, measure == m) |> select(estimate, lo, hi)
fp <- bind_rows(
  pick("One-part GLM, all adults", "ratio") |> mutate(section = "Total Health Care Expenditures", label = "All adults, ratio of adjusted means"),
  pick("One-part GLM, age 65+ with Medicare", "ratio") |> mutate(section = "Total Health Care Expenditures", label = "Age 65+ with Medicare, ratio of adjusted means"),
  pick("Adjusted use models (OR or rate ratio)", "hosp") |> mutate(section = "Health Care Use", label = "Any hospitalization, odds ratio"),
  pick("Adjusted use models (OR or rate ratio)", "discharges") |> mutate(section = "Health Care Use", label = "Hospital discharges, rate ratio"),
  pick("Adjusted use models (OR or rate ratio)", "er") |> mutate(section = "Health Care Use", label = "Emergency room visits, rate ratio"))
stopifnot(nrow(fp) == 5)
fp <- fp |>
  mutate(ci = sprintf("%.2f (%.2f to %.2f)", estimate, lo, hi), header = FALSE)
heads <- tibble(section = c("Total Health Care Expenditures", "Health Care Use"), header = TRUE)
fp <- bind_rows(heads[1, ], filter(fp, section == heads$section[1]), heads[2, ], filter(fp, section == heads$section[2])) |>
  mutate(label = if_else(header, section, paste0("   ", label)),
         row = factor(row_number(), levels = rev(row_number())))
x_txt <- 7
f3 <- ggplot(fp, aes(estimate, row)) +
  geom_vline(xintercept = 1, linetype = "dashed", colour = "grey50") +
  geom_errorbar(aes(xmin = lo, xmax = hi), orientation = "y", width = 0.2, colour = col_meps, linewidth = 0.6, na.rm = TRUE) +
  geom_point(shape = 15, size = 3, colour = col_meps, na.rm = TRUE) +
  geom_text(aes(x = x_txt, label = ci), hjust = 0, size = 3.3, na.rm = TRUE) +
  geom_text(aes(x = 0.035, label = label, fontface = if_else(header, "bold", "plain")), hjust = 0, size = 3.4) +
  annotate("text", x = x_txt, y = Inf, label = "Estimate (95% CI)", hjust = 0, vjust = -0.5, size = 3.3, fontface = "bold") +
  scale_x_log10(breaks = c(0.5, 1, 2, 4)) +
  coord_cartesian(xlim = c(0.035, 16), clip = "off") +
  labs(x = "Ratio (95% CI), Log Scale", y = NULL,
       title = "Figure 3. Adjusted Associations of Heart Disease or Stroke With Health Care Expenditures and Use in 2024",
       subtitle = paste0("Adults with diabetes, with vs without heart disease or stroke (reference); values above 1 indicate higher ",
                         "expenditures or use"),
       caption = paste0("All estimates are survey-weighted and adjusted for 2023 age, sex, race and ethnicity, census region, family income, ",
                        "health insurance, hypertension\nand high cholesterol (n = ", comma(sum(meps_n$analytic)),
                        "; age 65+ with Medicare, n = 507). Expenditure ratios are from a one-part generalized linear model (log link,\n",
                        "quasi-Poisson variance) with recycled predictions and 95% CIs from 500 survey bootstrap replicates. ",
                        "Use outcomes are from logistic (hospitalization)\nand quasi-Poisson (counts) models. Uninsured is combined ",
                        "with public only in the use models and the age 65+ subgroup.\nAdjusted dollar differences are reported in Table 3.\n",
                        "Abbreviations: CI, confidence interval; MEPS, Medical Expenditure Panel Survey.\n",
                        "Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024.")) +
  fig_theme +
  theme(panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(),
        axis.text.y = element_blank(),
        axis.title.x = element_text(size = 10.5, hjust = 0.62),
        plot.subtitle = element_text(size = 9.5, colour = "grey30", margin = margin(b = 14)),
        plot.margin = margin(15, 10, 10, 10))
ggsave("results/figures/fig3_forest_adjusted_meps.png", f3, width = 10, height = 5.5, dpi = 300, bg = "white")

# Figure 4: synthetic Medicare cohort selection (Part 2, programming demonstration)
att_mcr <- read_csv("results/tables/table1_attrition_medicare.csv", show_col_types = FALSE)
kpi     <- read_csv("results/tables/table4_medicare_kpis.csv", show_col_types = FALSE)
mcr_n   <- kpi |> filter(sort_order == 1) |>
  arrange(match(group_label, c("0 conditions", "1+ conditions"))) |> pull(eligible_beneficiaries)
stopifnot(sum(mcr_n) == min(att_mcr$n))
boxes_mcr   <- c("1" = "DE-SynPUF Sample 1 beneficiaries, 2008", "2" = "Alive on Jan 1, 2009",
                 "3" = "Aged 65 or older on Jan 1, 2009", "4" = "Continuous Parts A and B, no HMO, in 2008",
                 "5" = "Continuous Parts A and B, no HMO, in 2009", "6" = "Diabetes CCW flag in 2008")
reasons_mcr <- c("2" = "Died before Jan 1, 2009", "3" = "Younger than 65 on Jan 1, 2009",
                 "4" = "Not enrolled in Parts A and B for all 12 months,\nor any HMO months, in 2008",
                 "5" = "Not enrolled in Parts A and B for all 12 months,\nor any HMO months, in 2009",
                 "6" = "No diabetes CCW flag in 2008")
f4 <- flow_diagram(att_mcr, boxes_mcr, reasons_mcr, mcr_n, NULL, col_synth) +
  labs(title = "Figure 4. Selection of the Synthetic Claims Cohort, CMS DE-SynPUF Sample 1, 2008 to 2009",
       caption = paste0("Synthetic data for programming demonstration only; counts do not reflect real Medicare beneficiaries. ",
                        "Baseline conditions from 2008 CCW chronic\ncondition flags (diabetes; ischemic heart disease; stroke or TIA). ",
                        "Follow-up year 2009; beneficiaries who died during 2009 do not meet the 2009 enrollment rule.\n",
                        "Abbreviations: CCW, Chronic Conditions Data Warehouse; CMS, Centers for Medicare & Medicaid Services; ",
                        "DE-SynPUF, Data Entrepreneurs'\nSynthetic Public Use File; HMO, health maintenance organization; TIA, transient ischemic attack.\n",
                        "Source: CMS DE-SynPUF Sample 1, 2008 and 2009 Beneficiary Summary Files."))
ggsave("results/figures/fig4_flow_claims_synthetic.png", f4, width = 9, height = 9, dpi = 300, bg = "white")

# Figure 5: synthetic Medicare 2009 inpatient use and payments (Part 2, programming demonstration)
k <- kpi |> filter(sort_order == 1) |>
  mutate(group = factor(if_else(group_label == "0 conditions", grp0, grp1), levels = c(grp0, grp1))) |>
  select(group, admissions_per_100, payment_per_beneficiary) |>
  pivot_longer(-group, names_to = "kpi", values_to = "value") |>
  mutate(label = if_else(kpi == "payment_per_beneficiary", dollar(value, accuracy = 1), number(value, accuracy = 0.1)),
         kpi = factor(recode(kpi, admissions_per_100 = "Inpatient Admissions per 100 Beneficiaries",
                             payment_per_beneficiary = "Inpatient Payments per Beneficiary, $"),
                      levels = c("Inpatient Admissions per 100 Beneficiaries", "Inpatient Payments per Beneficiary, $")))
f5 <- ggplot(k, aes(group, value)) +
  geom_col(fill = col_synth, width = 0.6) +
  geom_text(aes(label = label), vjust = -0.4, size = 3.5) +
  facet_wrap(~kpi, scales = "free_y") +
  scale_x_discrete(labels = label_wrap(25)) +
  scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.15))) +
  labs(x = NULL, y = NULL,
       title = "Figure 5. Inpatient Use and Payments in 2009 by Baseline Heart Disease or Stroke, Synthetic Claims Demonstration",
       caption = paste0("Synthetic data for programming demonstration only; values do not reflect real Medicare use or payments and are ",
                        "not compared with the MEPS results.\nBeneficiaries aged 65+ with diabetes and continuous fee-for-service ",
                        "enrollment in 2008 and 2009 (n = ", comma(sum(mcr_n)), "). Baseline heart disease or stroke from 2008\n",
                        "CCW flags (ischemic heart disease; stroke or TIA). Admissions counted after collapsing claim segments; ",
                        "denominators include beneficiaries\nwith no admissions. Payments are Medicare inpatient claim payments in nominal 2009 dollars.\n",
                        "Abbreviations: CCW, Chronic Conditions Data Warehouse; CMS, Centers for Medicare & Medicaid Services; ",
                        "DE-SynPUF, Data Entrepreneurs'\nSynthetic Public Use File; TIA, transient ischemic attack.\n",
                        "Source: CMS DE-SynPUF Sample 1, 2008 and 2009 Beneficiary Summary and Inpatient Claims Files.")) +
  fig_theme
ggsave("results/figures/fig5_claims_synthetic_demo.png", f5, width = 10, height = 5.8, dpi = 300, bg = "white")

# Check: all five figures saved
print(file.info(list.files("results/figures", pattern = "^fig", full.names = TRUE))[, "size", drop = FALSE])   