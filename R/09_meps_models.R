# ===== MEPS models: adjusted cost and hospitalization models, sensitivity, comparison with Medicare =====
library(DBI); library(duckdb); library(dplyr); library(readr); library(survey)
library(ggplot2); library(scales)
options(survey.lonely.psu = "adjust")

# Load and label MEPS (same labels as 08_meps_descriptives.R)
grp_levels <- c("0 conditions", "1+ conditions")
grp_labels <- c("Diabetes Without Heart Disease Or Stroke", "Diabetes With Heart Disease And/Or Stroke")
con  <- dbConnect(duckdb(), "data/processed/rwe.duckdb", read_only = TRUE)
meps <- dbGetQuery(con, "SELECT * FROM meps_analytic")
mcr  <- dbGetQuery(con, "SELECT * FROM mcr_analytic")
dbDisconnect(con, shutdown = TRUE)

meps <- meps |>
  filter(LONGWT > 0) |>
  mutate(
    group     = factor(comparison_group, levels = grp_levels, labels = grp_labels),
    group3    = factor(multimorbidity_group),
    sex       = factor(sex),
    income    = factor(income_cat, 1:5, c("Poor", "Near Poor", "Low Income", "Middle Income", "High Income")),
    insurance = factor(insurance_cat, 1:3, c("Any Private", "Public Only", "Uninsured")),
    # Uninsured combined with Public Only for the hospitalization model (too few uninsured stays)
    insurance2 = factor(if_else(insurance == "Any Private", "Any Private", "Public Only Or Uninsured")))
coh <- filter(meps, in_cohort)

# Survey design on all respondents, then the cohort as a subset
des <- svydesign(ids = ~VARPSU, strata = ~VARSTR, weights = ~LONGWT, nest = TRUE, data = meps)
dco <- subset(des, in_cohort)

# Model 1: adjusted linear model for 2024 spending (group coefficient = adjusted $ difference)
f_cost <- followup_expenditure ~ group + age + sex + income + insurance
m_cost <- svyglm(f_cost, design = dco)
cost_res <- cbind(estimate = coef(m_cost), confint(m_cost))
print(round(cost_res, 0))

# Residual check plot: readable labels, dollar axes, saved for the report
resid_df <- data.frame(predicted = fitted(m_cost), residual = resid(m_cost))
p_resid <- ggplot(resid_df, aes(x = predicted, y = residual)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey40") +
  geom_point(alpha = 0.4, colour = "#2C6E91") +
  scale_x_continuous(labels = label_dollar()) +
  scale_y_continuous(labels = label_dollar()) +
  labs(title = "Model Check: How Far Actual 2024 Spending Was From Predicted Spending",
       subtitle = "Each Dot Is One Adult With Diabetes (n = 995). Dots On The Dashed Line Were Predicted Exactly.",
       x = "Predicted Total Health Spending In 2024 (From The Adjusted Model)",
       y = "Actual Minus Predicted Spending",
       caption = "Dots far above the line are people who spent much more than predicted. A few very high spenders are normal for\nhealth costs, so the result was rechecked without the top 1% of spenders and with a Gamma model (both agreed).") +
  theme_minimal(base_size = 12) +
  theme(plot.title = element_text(face = "bold"), plot.caption = element_text(hjust = 0))
dir.create("results/figures", recursive = TRUE, showWarnings = FALSE)
ggsave("results/figures/residuals_cost_model.png", p_resid, width = 9, height = 6, dpi = 300)
print(p_resid)

# Robustness check A: refit without the top 1% of spenders
top1   <- quantile(coh$followup_expenditure, 0.99)
m_trim <- svyglm(f_cost, design = subset(dco, followup_expenditure <= top1))
print(round(cbind(estimate = coef(m_trim), confint(m_trim)), 0))

# Robustness check B: Gamma model for skewed costs (ratio of means, spenders only)
m_gamma <- svyglm(f_cost, design = subset(dco, followup_expenditure > 0), family = Gamma(link = "log"))
print(round(exp(cbind(ratio = coef(m_gamma), confint(m_gamma))), 2))

# Model 2: logistic model for any hospitalization in 2024 (odds ratios)
print(table(coh$group, coh$any_hospitalization))       # events per group
print(table(coh$insurance, coh$any_hospitalization))   # empty cells cause separation
m_hosp   <- svyglm(any_hospitalization ~ group + age + sex + income + insurance2,
                   design = dco, family = quasibinomial())
hosp_res <- exp(cbind(OR = coef(m_hosp), confint(m_hosp)))
print(round(hosp_res, 2))

# Sensitivity analysis: 3-group exposure instead of 0 vs 1+
m_sens <- svyglm(followup_expenditure ~ group3 + age + sex + income + insurance, design = dco)
print(round(cbind(estimate = coef(m_sens), confint(m_sens)), 0))

# Save model results
dir.create("results/tables", recursive = TRUE, showWarnings = FALSE)
write_csv(bind_rows(
  as_tibble(cost_res, rownames = "term") |> mutate(model = "Linear, 2024 Spending ($)"),
  as_tibble(hosp_res, rownames = "term") |> mutate(model = "Logistic, Any Hospitalization (OR)")),
  "results/tables/model_results_meps.csv")

# MEPS 65+ with Medicare: same measures as the claims KPIs
d65    <- subset(dco, medicare_65plus == 1)
hosp65 <- svyby(~any_hospitalization, ~group, d65, svymean)
adm65  <- svyby(~hospital_discharge_count, ~group, d65, svymean)
los65  <- svyby(~inpatient_nights, ~group, d65, svyratio, denominator = ~hospital_discharge_count)
pay65  <- svyby(~medicare_inpatient_payment, ~group, d65, svymean)
meps_k <- tibble(
  source = "MEPS 2024, Adults 65+ With Medicare (Survey-Weighted)",
  group  = as.character(hosp65$group),
  n_unweighted = as.vector(table(filter(coh, medicare_65plus == 1)$group)),
  hospitalization_rate_pct = round(100 * coef(hosp65), 1),
  hosp_rate_lo = round(100 * confint(hosp65)[, 1], 1),
  hosp_rate_hi = round(100 * confint(hosp65)[, 2], 1),
  admissions_per_100      = round(100 * coef(adm65), 1),
  avg_length_of_stay_days = round(coef(los65), 1),
  payment_ratio_vs_group0 = round(coef(pay65) / coef(pay65)[1], 2))

# Medicare claims: same measures, same group labels
mcr_k <- mcr |>
  mutate(group = factor(comparison_group, levels = grp_levels, labels = grp_labels)) |>
  group_by(group) |>
  summarise(n_unweighted = n(),
            hospitalization_rate_pct = round(100 * mean(any_hospitalization), 1),
            admissions_per_100      = round(100 * mean(followup_admissions), 1),
            avg_length_of_stay_days = round(sum(total_inpatient_days) / sum(followup_admissions), 1),
            mean_payment = mean(total_inpatient_payment)) |>
  mutate(payment_ratio_vs_group0 = round(mean_payment / first(mean_payment), 2),
         source = "DE-SynPUF 2009, Beneficiaries 65+ (Synthetic Claims)",
         group = as.character(group)) |>
  select(-mean_payment)

# Comparison table: payments as ratios only, never dollars
comparison <- bind_rows(meps_k, mcr_k)
write_csv(comparison, "results/tables/table5_meps65_vs_medicare.csv")
print(as.data.frame(comparison))