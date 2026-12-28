<!-- Protocol and statistical analysis plan: written before the cohort code -->
# Protocol and SAP: Diabetes multimorbidity and hospital use

## Background

## Research question
Among adults with diabetes, how does having ischemic heart disease or cerebrovascular disease relate to hospital use and spending?

## Data sources
- MEPS HC-257 (2023-24 panel, real survey data)
- CMS DE-SynPUF Sample 1 (2008-10, synthetic Medicare claims)

## Study design
Retrospective cohort in each data source.

## Population and eligibility

## Exposure
Number of selected conditions: 0 vs 1 or more (primary). 0 / 1 / 2 shown descriptively, since only 55 MEPS adults had both (feasibility check, Dec 23).

## Outcomes
Any hospitalization; admissions per 100; average length of stay; mean inpatient payment as a ratio to Group 0.

## Statistical methods

## Limitations
## Amendment 1 (27 December 2026)

This amendment was made after the initial analysis, following an internal methods review. All earlier code and results remain in the Git history.

### 1. Analytic Sample
Adults with a missing answer for hypertension (n = 1) or high cholesterol (n = 2) are excluded from all models (complete-case analysis). The analytic sample is 992 of 995 cohort members: 720 without and 272 with heart disease or stroke. Eligibility rules and the cohort groups (723 and 272) are unchanged.

### 2. Additional Confounders
All models now adjust for race and ethnicity, census region, hypertension (HIBPDXY1) and high cholesterol (CHOLDXY1), in addition to age, sex, family income and health insurance. All are measured in 2023, before the 2024 outcomes. Each differs between groups (absolute SMD 0.15 to 0.51) and plausibly affects health care spending. Non-Hispanic Asian and other or multiple races are combined (n = 104) because of small cell sizes; this was decided before any model including race and ethnicity was fitted. Baseline (2023) expenditures are not adjusted for, because they may partly reflect the exposure itself.

### 3. Primary Cost Model
The primary model for 2024 total health care expenditures is changed from linear regression to a generalized linear model with log link and quasi-Poisson variance, fitted to all adults including those with no expenditures. Adjusted mean expenditures for each group are estimated by recycled predictions averaged over the analytic sample. The adjusted difference and ratio of means are the primary estimates. 95% CIs come from 500 Rao-Wu survey bootstrap replicates; the ratio CI is calculated on the log scale. One stratum (VARSTR 2053) had a single primary sampling unit and was collapsed with the nearest stratum for the bootstrap only.

### 4. Two-Part Model Considered and Not Reported
A two-part model (logistic model for any expenditure, gamma log-link model for expenditures among spenders) was planned as the primary model. Only 37 adults had no 2024 expenditures (2 in the exposed group). The first part failed to converge in 457 of 500 bootstrap replicates, so its CIs were not reliable, and the one-part model was used instead. The gamma model among spenders, which equals the second part, is kept as a sensitivity analysis.

### 5. Sensitivity Analyses
Linear regression in all adults (the original primary model), linear regression excluding the top 1% of spenders, gamma regression among adults with any expenditure, and a 3-level exposure (neither, one, or both of heart disease and stroke), all with the full covariate set.

### 6. Health Care Use Outcomes
Adjusted models are added for any hospitalization (survey-weighted logistic regression, odds ratio), hospital discharges and emergency department visits (survey-weighted quasi-Poisson regression, rate ratios). Uninsured and public-only coverage are combined in all three models: no uninsured adult was hospitalized, and the same coding is used across use outcomes for consistency.

### 7. Subgroup Analysis
The primary cost model is repeated in adults aged 65 years or older with Medicare (n = 507), combining uninsured and public-only coverage.

### 8. Removed Analysis
The numeric comparison of MEPS adults aged 65 or older with Medicare against synthetic CMS claims (DE-SynPUF) is removed. The two sources cover different years (2024 vs 2009), and DE-SynPUF is synthetic, so a numeric comparison is not valid. The claims data are used only to demonstrate claims programming, and differences between survey and claims data are described in words.

### 9. Reporting
Table 1 reports weighted absolute SMDs, with values above 0.1 read as meaningful imbalance. Results are reported as estimates with 95% CIs, without labeling them statistically significant or not.

### 10. Timing and Transparency
These changes were made after the initial linear model results (adjusted difference of $8,476 with 4 covariates) had been seen. Changes 2, 3, 6 and 8 respond to design concerns raised in review: missing confounders, a linear model for skewed costs, unadjusted use outcomes and an invalid cross-source comparison. The choice of a one-part over a two-part model (change 4) was made after the two-part results (adjusted difference of $7,504) had been seen, and was driven by the convergence failure, not by the size of the estimate. The two-part and one-part estimates were similar ($7,504 and $6,853).