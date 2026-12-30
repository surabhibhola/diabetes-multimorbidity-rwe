# ===== MEPS models: one-part GLM cost model, adjusted use models and sensitivity analyses =====
library(DBI); library(duckdb); library(dplyr); library(readr); library(survey)
library(ggplot2); library(scales); library(gt)
options(survey.lonely.psu = "adjust")
set.seed(20261227)   # fixed seed so the bootstrap CIs are reproducible

# Load and label MEPS (same labels as 08_meps_descriptives.R)
grp_levels <- c("0 conditions", "1+ conditions")
grp_labels <- c("Diabetes Without Heart Disease or Stroke", "Diabetes With Heart Disease or Stroke")
con  <- dbConnect(duckdb(), "data/processed/rwe.duckdb", read_only = TRUE)
meps <- dbGetQuery(con, "SELECT * FROM meps_analytic")
dbDisconnect(con, shutdown = TRUE)

meps <- meps |>
  filter(LONGWT > 0) |>
  mutate(
    group      = factor(comparison_group, levels = grp_levels, labels = grp_labels),
    group3     = factor(multimorbidity_group),
    sex        = factor(sex),
    race_eth_grp = factor(race_eth_grp, levels = c("Non-Hispanic White", "Hispanic", "Non-Hispanic Black",
                                                   "Non-Hispanic Asian, Other Or Multiple")),
    region_lbl = factor(region_lbl, levels = c("Northeast", "Midwest", "South", "West")),
    income     = factor(income_cat, 1:5, c("Poor", "Near Poor", "Low Income", "Middle Income", "High Income")),
    insurance  = factor(insurance_cat, 1:3, c("Any Private", "Public Only", "Uninsured")),
    # Uninsured combined with Public Only for the use models (no uninsured hospital stays)
    insurance2 = factor(if_else(insurance == "Any Private", "Any Private", "Public Only Or Uninsured")),
    any_spend  = as.integer(followup_expenditure > 0),
    # Analytic sample: cohort members with no missing covariates (complete case, SAP amendment)
    analytic   = coalesce(in_cohort, FALSE) & !is.na(hypertension_flag) & !is.na(high_cholesterol_flag),
    sub65      = analytic & coalesce(medicare_65plus == 1, FALSE))
an <- filter(meps, analytic)

# Feasibility: analytic sample size and cells that could cause separation
print(c(cohort = sum(coalesce(meps$in_cohort, FALSE)), analytic = nrow(an), age65_medicare = sum(meps$sub65)))
print(table(an$group, an$any_spend))                 # spenders vs $0 by group
print(table(an$insurance, an$any_spend))             # $0 spenders by insurance
print(table(an$insurance2, an$any_hospitalization))  # hospital stays by insurance

# Covariates (same set in every model; insurance2 in the use models)
covs      <- "age + sex + race_eth_grp + region_lbl + income + insurance + hypertension_flag + high_cholesterol_flag"
covs_use  <- sub("insurance", "insurance2", covs)
covs_65   <- covs_use
grp_term  <- paste0("group", grp_labels[2])

# Strata with a single PSU cannot be resampled, so each is collapsed into the nearest stratum for the bootstrap only
psu_n <- meps |> distinct(VARSTR, VARPSU) |> count(VARSTR, name = "n_psu")
print(filter(psu_n, n_psu < 2))
ok_str   <- psu_n$VARSTR[psu_n$n_psu >= 2]
merge_to <- setNames(psu_n$VARSTR, psu_n$VARSTR)
for (s in psu_n$VARSTR[psu_n$n_psu < 2]) merge_to[as.character(s)] <- ok_str[which.min(abs(ok_str - s))]
meps <- meps |> mutate(str_boot = unname(merge_to[as.character(VARSTR)]), psu_boot = paste(VARSTR, VARPSU))

# Survey designs: Taylor series for single models, bootstrap replicates for recycled predictions
des      <- svydesign(ids = ~VARPSU, strata = ~VARSTR, weights = ~LONGWT, nest = TRUE, data = meps)
dan      <- subset(des, analytic)
des_boot <- svydesign(ids = ~psu_boot, strata = ~str_boot, weights = ~LONGWT, nest = TRUE, data = meps)
rep_all  <- as.svrepdesign(des_boot, type = "subbootstrap", replicates = 500)
rep_an  <- subset(rep_all, analytic)
rep_65  <- subset(rep_all, sub65)

# One-part GLM with recycled predictions: log link, quasi-Poisson variance, all adults including $0 spenders
one_part <- function(w, data, covs) {
  keep <- w > 0
  d <- data[keep, ]; wk <- w[keep]
  m <- glm(as.formula(paste("followup_expenditure ~ group +", covs)), data = d, weights = wk,
           family = quasipoisson(link = "log"), control = glm.control(maxit = 100))
  d0 <- d; d0$group <- factor(grp_labels[1], levels = grp_labels)
  d1 <- d; d1$group <- factor(grp_labels[2], levels = grp_labels)
  e0 <- weighted.mean(predict(m, d0, type = "response"), wk)
  e1 <- weighted.mean(predict(m, d1, type = "response"), wk)
  c(mean_without = e0, mean_with = e1, difference = e1 - e0, log_ratio = log(e1 / e0))
}

# Primary result: adjusted means, difference and ratio with bootstrap 95% CIs (ratio CI on the log scale)
op_ci <- function(design, covs) {
  r <- withReplicates(design, function(w, data) one_part(w, data, covs))
  est <- as.numeric(coef(r)); se <- as.numeric(SE(r))
  out <- tibble(measure = c("mean_without", "mean_with", "difference", "ratio"),
                estimate = est, lo = est - 1.96 * se, hi = est + 1.96 * se)
  out[4, 2:4] <- exp(out[4, 2:4])
  out
}
tp    <- op_ci(rep_an, covs)
tp65  <- op_ci(rep_65, covs_65)
print(tp); print(tp65)

# Convergence check: the one-part model should converge in every bootstrap replicate
W   <- weights(rep_an, "analysis"); dat <- rep_an$variables
op_conv <- sapply(seq_len(ncol(W)), function(j) {
  w <- W[, j]; keep <- w > 0
  glm(as.formula(paste("followup_expenditure ~ group +", covs)), data = dat[keep, ], weights = w[keep],
      family = quasipoisson(link = "log"), control = glm.control(maxit = 100))$converged
})
print(c(replicates = length(op_conv), not_converged = sum(!op_conv)))

# Adjusted use models: any hospitalization (OR), discharges and ER visits (rate ratios)
grp_est <- function(m) { out <- exp(c(coef(m)[grp_term], confint(m)[grp_term, ])); names(out) <- c("estimate", "lo", "hi"); out }
m_hosp <- svyglm(as.formula(paste("any_hospitalization ~ group +", covs_use)), design = dan, family = quasibinomial())
m_dis  <- svyglm(as.formula(paste("hospital_discharge_count ~ group +", covs_use)), design = dan, family = quasipoisson())
m_er   <- svyglm(as.formula(paste("er_visits ~ group +", covs_use)), design = dan, family = quasipoisson())
use <- rbind(hosp = grp_est(m_hosp), discharges = grp_est(m_dis), er = grp_est(m_er))
print(round(use, 2))

# Sensitivity analyses for spending: linear, linear without top 1%, Gamma among spenders, 3-group exposure
f_lin  <- as.formula(paste("followup_expenditure ~ group +", covs))
m_lin  <- svyglm(f_lin, design = dan)
top1   <- quantile(an$followup_expenditure, 0.99)
m_trim <- svyglm(f_lin, design = subset(dan, followup_expenditure <= top1))
m_gam  <- svyglm(f_lin, design = subset(dan, followup_expenditure > 0), family = Gamma(link = "log"))
m_3grp <- svyglm(as.formula(paste("followup_expenditure ~ group3 +", covs)), design = dan)
lin_row <- function(m, term) c(estimate = unname(coef(m)[term]), lo = confint(m)[term, 1], hi = confint(m)[term, 2])
sens <- rbind(
  linear      = lin_row(m_lin, grp_term),
  linear_trim = lin_row(m_trim, grp_term),
  gamma_ratio = exp(lin_row(m_gam, grp_term)),
  one_domain  = lin_row(m_3grp, "group3Group 1: one selected domain"),
  two_domains = lin_row(m_3grp, "group3Group 2: both selected domains"))
print(round(sens, 2))

# Save all model estimates in one file
dir.create("results/tables", recursive = TRUE, showWarnings = FALSE)
write_csv(bind_rows(
  mutate(tp,   analysis = "One-part GLM, all adults"),
  mutate(tp65, analysis = "One-part GLM, age 65+ with Medicare"),
  as_tibble(use,  rownames = "measure") |> mutate(analysis = "Adjusted use models (OR or rate ratio)"),
  as_tibble(sens, rownames = "measure") |> mutate(analysis = "Sensitivity analyses")),
  "results/tables/model_results_meps.csv")

# Number formats for the tables
# Negative numbers use a true minus sign, as in journal tables
fd  <- function(x) sub("^-", "\u2212", format(round(x), big.mark = ",", trim = TRUE))
fdc <- function(v) paste0(fd(v[1]), " (", fd(v[2]), " to ", fd(v[3]), ")")
frc <- function(v) sprintf("%.2f (%.2f to %.2f)", v[1], v[2], v[3])
g   <- function(d, m) unlist(d[d$measure == m, c("estimate", "lo", "hi")])
n_an <- nrow(an); n_coh <- sum(coalesce(meps$in_cohort, FALSE)); n_65 <- sum(meps$sub65)

# Table 2: adjusted 2024 expenditures and use
t3 <- tibble(
  outcome = c(rep("Total Health Care Expenditures, $", 4), "Hospital Use",  "Hospital Use",
              "Emergency Department Use", paste0("Subgroup: Age 65 Years or Older With Medicare (n = ", n_65, ")")),
  measure = c("Adjusted Mean, Without Heart Disease or Stroke", "Adjusted Mean, With Heart Disease or Stroke",
              "Adjusted Difference", "Ratio of Adjusted Means", "Any Hospitalization, Odds Ratio",
              "Hospital Discharges, Rate Ratio", "Emergency Department Visits, Rate Ratio",
              "Adjusted Difference in Total Expenditures, $"),
  estimate = c(fdc(g(tp, "mean_without")), fdc(g(tp, "mean_with")),
               fdc(g(tp, "difference")),   frc(g(tp, "ratio")),
               frc(use["hosp", ]), frc(use["discharges", ]),
               frc(use["er", ]), fdc(g(tp65, "difference"))))
t3_gt <- gt(t3, groupname_col = "outcome") |>
  cols_label(measure = md("**Measure**"), estimate = md("**Estimate (95% CI)**")) |>
  tab_style(cell_text(indent = px(16)), cells_body(columns = measure)) |>
  tab_header(title = md("**Table 2. Adjusted 2024 Health Care Expenditures and Use Among US Adults With Diabetes, by Heart Disease or Stroke, MEPS**")) |>
  tab_source_note(paste0("Analytic sample: ", n_an, " of ", n_coh, " adults with diabetes; ", n_coh - n_an,
                         " were excluded for a missing hypertension or cholesterol answer. Estimates are survey-weighted to represent US adults with diabetes.")) |>
  tab_source_note("Expenditures were estimated with a one-part generalized linear model (log link, quasi-Poisson variance) fitted to all adults, including those with no expenditures. Adjusted means are recycled predictions averaged over the analytic sample. 95% CIs for expenditures use 500 survey bootstrap replicates, with the ratio CI calculated on the log scale; strata with a single primary sampling unit were collapsed with the nearest stratum for the bootstrap.") |>
  tab_source_note("Any hospitalization was modeled with survey-weighted logistic regression, and discharges and emergency department visits with survey-weighted quasi-Poisson regression.") |>
  tab_source_note("All models adjust for age, sex, race and ethnicity, census region, family income, health insurance, hypertension and high cholesterol. Uninsured and public-only coverage are combined in the use models and the subgroup model because of few or no events among uninsured adults.") |>
  tab_source_note("Reference group: adults with diabetes without heart disease or stroke. Heart disease includes coronary heart disease, angina and heart attack. All conditions are self-reported.") |>
  tab_source_note("Abbreviations: CI, confidence interval; MEPS, Medical Expenditure Panel Survey.") |>
  tab_source_note("Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024.")
gtsave(t3_gt, "results/tables/table2_adjusted_outcomes_meps.html")
print(t3_gt)

# Table S1: sensitivity analyses for the spending difference
ts1 <- tibble(
  analysis = c("One-Part GLM (Primary Analysis)", "Linear Regression, All Adults",
               "Linear Regression, Excluding Top 1% of Spenders", "Gamma Regression, Adults With Any Expenditure",
               "Linear Regression, One of the Two Conditions vs Neither", "Linear Regression, Both Conditions vs Neither"),
  measure  = c("Adjusted Difference, $", "Adjusted Difference, $", "Adjusted Difference, $", "Ratio of Means",
               "Adjusted Difference, $", "Adjusted Difference, $"),
  estimate = c(fdc(g(tp, "difference")), fdc(sens["linear", ]),
               fdc(sens["linear_trim", ]), frc(sens["gamma_ratio", ]),
               fdc(sens["one_domain", ]), fdc(sens["two_domains", ])))
ts1_gt <- gt(ts1) |>
  cols_label(analysis = md("**Analysis**"), measure = md("**Measure**"), estimate = md("**Estimate (95% CI)**")) |>
  tab_header(title = md("**Table S1. Sensitivity Analyses for the Difference in 2024 Total Health Care Expenditures, MEPS**")) |>
  tab_source_note(paste0("All analyses use the same analytic sample (n = ", n_an, ") and covariates as the primary one-part model. Linear and gamma models use survey-weighted Taylor series CIs.")) |>
  tab_source_note(paste0("A two-part model was considered but not reported: only ", sum(an$followup_expenditure == 0),
                         " adults had no expenditures (", sum(an$followup_expenditure == 0 & an$group == grp_labels[2]),
                         " with heart disease or stroke), and its first part failed to converge in most bootstrap replicates. The gamma model among adults with any expenditure corresponds to its second part.")) |>
  tab_source_note(paste0("The top 1% of spenders had 2024 expenditures above $", fd(top1), ". The two conditions are heart disease and stroke; few adults had both (n = ",
                         sum(an$group3 == "Group 2: both selected domains"), "), so that estimate is imprecise.")) |>
  tab_source_note("Reference group: adults with diabetes without heart disease or stroke.") |>
  tab_source_note("Abbreviations: CI, confidence interval; MEPS, Medical Expenditure Panel Survey.") |>
  tab_source_note("Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024.")
gtsave(ts1_gt, "results/tables/table_s1_sensitivity_meps.html")
print(ts1_gt)

# Figure S1: residuals from the linear sensitivity model
resid_df <- data.frame(predicted = fitted(m_lin), residual = resid(m_lin))
p_resid <- ggplot(resid_df, aes(x = predicted, y = residual)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey40") +
  geom_vline(xintercept = 0, linetype = "dotted", colour = "grey60") +
  geom_point(alpha = 0.4, colour = "#0072B2") +
  scale_x_continuous(labels = label_dollar()) +
  scale_y_continuous(labels = label_dollar()) +
  labs(title = "Figure S1. Residuals From the Linear Regression Model of 2024 Total Health Care Expenditures",
       x = "Predicted Expenditures per Person, 2024",
       y = "Residual, Actual Minus Predicted",
       caption = paste0("Each point is one adult with diabetes in the analytic sample (n = ", n_an, "). Points far above zero spent much more ",
                        "than the model predicted.\nPredicted values left of the dotted line are below $0, and the residuals are strongly ",
                        "right-skewed; for these reasons the linear model is a\nsensitivity analysis only (Table S1). The primary analysis uses a ",
                        "one-part generalized linear model with a log link.\n",
                        "Abbreviations: MEPS, Medical Expenditure Panel Survey.\n",
                        "Source: Agency for Healthcare Research and Quality, MEPS Panel 28 Longitudinal File, 2023 to 2024.")) +
  theme_minimal(base_size = 12) +
  theme(plot.title.position = "plot", plot.caption.position = "plot",
        plot.title = element_text(size = 12, face = "bold"),
        plot.caption = element_text(hjust = 0, size = 8.5, lineheight = 1.1),
        axis.title = element_text(size = 10.5), panel.grid.minor = element_blank())
dir.create("results/figures", recursive = TRUE, showWarnings = FALSE)
ggsave("results/figures/figS1_residuals_linear_model.png", p_resid, width = 10, height = 6, dpi = 300, bg = "white")
print(p_resid)