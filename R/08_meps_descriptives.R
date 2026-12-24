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
    # Group labels: everyone has diabetes, groups differ by heart disease or stroke
    group     = factor(comparison_group, levels = c("0 conditions", "1+ conditions"),
                       labels = c("Diabetes Without Heart Disease Or Stroke",
                                  "Diabetes With Heart Disease And/Or Stroke")),
    group3    = factor(multimorbidity_group),
    sex       = factor(sex),
    income    = factor(income_cat, 1:5, c("Poor", "Near Poor", "Low Income", "Middle Income", "High Income")),
    insurance = factor(insurance_cat, 1:3, c("Any Private", "Public Only", "Uninsured")))

# Feasibility: counts, missing values, spending spread
coh <- filter(meps, in_cohort)
print(count(coh, group))
print(sapply(coh[c("age", "sex", "income", "insurance")], \(x) round(100 * mean(is.na(x)), 1)))
print(quantile(coh$followup_expenditure, c(0, .25, .5, .75, .9, .99, 1)))

# Survey design on all respondents, then the cohort as a subset
des <- svydesign(ids = ~VARPSU, strata = ~VARSTR, weights = ~LONGWT, nest = TRUE, data = meps)
dco <- subset(des, in_cohort)

# Table 1: clear labels, real counts with weighted percentages and means
t1 <- tbl_svysummary(dco, by = group,
                     include = c(age, sex, income, insurance, medicare_baseline, baseline_expenditure),
                     label = list(age                  ~ "Age, Years",
                                  sex                  ~ "Sex",
                                  income               ~ "Family Income (% Of Federal Poverty Line)",
                                  insurance            ~ "Health Insurance, 2023",
                                  medicare_baseline    ~ "Had Medicare In 2023",
                                  baseline_expenditure ~ "Total Health Spending In 2023, $"),
                     statistic = list(all_categorical() ~ "{n_unweighted} ({p}%)",
                                      all_continuous()  ~ "{mean} ({sd})"),
                     digits = list(baseline_expenditure ~ 0)) |>
  add_overall(col_label = "**All Adults With Diabetes**  \nn = {N_unweighted}") |>
  modify_header(label ~ "**Characteristic**",
                all_stat_cols(stat_0 = FALSE) ~ "**{level}**  \nn = {n_unweighted}") |>
  modify_caption("**Table 1. Characteristics Of US Adults With Diabetes In 2023, By Heart Disease Or Stroke (MEPS Panel 28)**")

# Table 1 notes and save
t1_gt <- as_gt(t1) |>
  gt::tab_source_note("All 995 people in this table have diabetes. Groups differ only by whether they also reported heart disease (coronary heart disease, angina or heart attack) and/or stroke. People in either group may have other conditions, such as high blood pressure.") |>
  gt::tab_source_note("n = number of people interviewed. Percentages, means and SDs use MEPS survey weights, so they represent about 29.9 million US adults with diabetes.") |>
  gt::tab_source_note("Values are n (weighted %) for categories and mean (SD) for age and spending.")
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