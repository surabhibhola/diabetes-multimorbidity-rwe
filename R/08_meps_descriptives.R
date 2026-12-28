# ===== MEPS descriptives: survey design, Table 1 and outcomes by group =====
library(DBI); library(duckdb); library(dplyr); library(readr)
library(survey); library(gtsummary)
options(survey.lonely.psu = "adjust")

# Load the analytic table (read-only: nothing changes in the database)
con  <- dbConnect(duckdb(), "data/processed/rwe.duckdb", read_only = TRUE)
meps <- dbGetQuery(con, "SELECT * FROM meps_analytic")
dbDisconnect(con, shutdown = TRUE)

# Label variables (POVCATY1 and INSCOVY1 codes from the MEPS codebook)
print(sum(meps$LONGWT <= 0))   # zero-weight rows, logged before dropping
meps <- meps |>
  filter(LONGWT > 0) |>
  mutate(
    # Group labels used in outcome tables and figures
    group     = factor(comparison_group, levels = c("0 conditions", "1+ conditions"),
                       labels = c("Diabetes Without Heart Disease Or Stroke",
                                  "Diabetes With Heart Disease And/Or Stroke")),
    # Group labels in journal style for Table 1
    group_t1  = factor(comparison_group, levels = c("0 conditions", "1+ conditions"),
                       labels = c("Diabetes Without Heart Disease or Stroke",
                                  "Diabetes With Heart Disease or Stroke")),
    group3    = factor(multimorbidity_group),
    sex       = factor(sex),
    income    = factor(income_cat, 1:5,
                       c("Poor (<100% FPL)", "Near Poor (100% to 124% FPL)", "Low Income (125% to 199% FPL)",
                         "Middle Income (200% to 399% FPL)", "High Income (\u2265400% FPL)")),
    insurance = factor(insurance_cat, 1:3, c("Any Private", "Public Only", "Uninsured")),
    # Race and ethnicity, largest group first
    race_eth_grp = factor(race_eth_grp,
                          levels = c("Non-Hispanic White", "Hispanic", "Non-Hispanic Black",
                                     "Non-Hispanic Asian, Other Or Multiple"),
                          labels = c("Non-Hispanic White", "Hispanic", "Non-Hispanic Black",
                                     "Non-Hispanic Asian, Other, or Multiple Races")),
    # Census regions in standard order
    region_lbl   = factor(region_lbl, levels = c("Northeast", "Midwest", "South", "West")))

# Feasibility: counts, missing values, spending spread
coh <- filter(meps, in_cohort)
print(count(coh, group))
print(sapply(coh[c("age", "sex", "income", "insurance", "race_eth_grp", "region_lbl",
                   "hypertension_flag", "high_cholesterol_flag")],
             \(x) round(100 * mean(is.na(x)), 1)))
print(quantile(coh$followup_expenditure, c(0, .25, .5, .75, .9, .99, 1)))

# Survey design on all respondents, then the cohort as a subset
des <- svydesign(ids = ~VARPSU, strata = ~VARSTR, weights = ~LONGWT, nest = TRUE, data = meps)
dco <- subset(des, in_cohort)

# Table 1: baseline characteristics with absolute weighted SMDs
t1 <- tbl_svysummary(dco, by = group_t1,
                     include = c(age, sex, race_eth_grp, region_lbl, income, insurance,
                                 medicare_baseline, hypertension_flag, high_cholesterol_flag,
                                 baseline_expenditure),
                     type = list(baseline_expenditure ~ "continuous2"),
                     label = list(age                   ~ "Age, Mean (SD), Years",
                                  sex                   ~ "Sex",
                                  race_eth_grp          ~ "Race and Ethnicity",
                                  region_lbl            ~ "Census Region",
                                  income                ~ "Family Income",
                                  insurance             ~ "Health Insurance",
                                  medicare_baseline     ~ "Medicare Coverage",
                                  hypertension_flag     ~ "Hypertension",
                                  high_cholesterol_flag ~ "High Cholesterol",
                                  baseline_expenditure  ~ "Total Health Care Expenditures, $"),
                     statistic = list(all_categorical() ~ "{n_unweighted} ({p}%)",
                                      age ~ "{mean} ({sd})",
                                      baseline_expenditure ~ c("{mean} ({sd})", "{median} ({p25}, {p75})")),
                     digits = list(baseline_expenditure ~ 0),
                     missing_text = "Unknown",
                     missing_stat = "{N_miss_unweighted}") |>
  add_difference(test = everything() ~ "smd") |>
  modify_table_body(~ mutate(.x, estimate = abs(estimate))) |>
  modify_column_hide(any_of(c("conf.low", "p.value"))) |>
  modify_header(estimate ~ "**SMD**") |>
  add_overall(col_label = "**All Adults With Diabetes**  \nn = {N_unweighted}") |>
  modify_header(label ~ "**Characteristic**",
                all_stat_cols(stat_0 = FALSE) ~ "**{level}**  \nn = {n_unweighted}") |>
  remove_footnote_header(columns = everything()) |>
  remove_abbreviation("CI = Confidence Interval") |>
  modify_caption("**Table 1. Baseline Characteristics of US Adults With Diabetes, by Heart Disease or Stroke, MEPS 2023**")

# Table 1 notes and save
t1_gt <- as_gt(t1) |>
  gt::tab_source_note("Counts are unweighted. Percentages, means, medians and SDs are survey-weighted and represent approximately 29.9 million US adults with diabetes.") |>
  gt::tab_source_note("Heart disease includes coronary heart disease, angina and heart attack. All conditions are self-reported (ever told by a doctor or other health professional).") |>
  gt::tab_source_note("SMD values are absolute; values above 0.1 indicate meaningful imbalance between groups.") |>
  gt::tab_source_note("Asian, other and multiple races are combined because of small sample sizes. Unknown rows show the number of people with no valid answer. Percentages based on very small counts, such as uninsured adults with heart disease or stroke (n = 4), are imprecise.") |>
  gt::tab_source_note("Abbreviations: FPL, federal poverty line; MEPS, Medical Expenditure Panel Survey; Q1 and Q3, first and third quartiles; SD, standard deviation; SMD, standardized mean difference.") |>
  gt::tab_source_note("Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024.")
dir.create("results/tables", recursive = TRUE, showWarnings = FALSE)
gt::gtsave(t1_gt, "results/tables/table2_baseline_meps.html")
print(t1_gt)

# Outcomes by group with 95% CIs
est <- function(var, label, design = dco) {
  r  <- svyby(as.formula(paste0("~", var)), ~group, design, svymean, na.rm = TRUE)
  ci <- confint(r)
  tibble(outcome = label, group = as.character(r$group),
         estimate = round(coef(r), 3), lo = round(ci[, 1], 3), hi = round(ci[, 2], 3))
}
table3 <- bind_rows(
  est("followup_expenditure",     "Mean Total Spending, 2024 ($)"),
  est("out_of_pocket_payment",    "Mean Out-Of-Pocket Spending, 2024 ($)"),
  est("medicare_payment",         "Mean Medicare Payment, 2024, Medicare-Covered ($)",
      subset(dco, medicare_coverage == 1)),
  est("any_hospitalization",      "Any Hospitalization, 2024 (Proportion)"),
  est("hospital_discharge_count", "Mean Hospital Discharges, 2024"),
  est("er_visits",                "Mean ER Visits, 2024"))
write_csv(table3, "results/tables/table3_outcomes_meps.csv")
# Print outcomes without scientific notation
print(as.data.frame(table3))

# Median spending by group
print(svyby(~followup_expenditure, ~group, dco, svyquantile,
            quantiles = 0.5, ci = TRUE, keep.var = TRUE))