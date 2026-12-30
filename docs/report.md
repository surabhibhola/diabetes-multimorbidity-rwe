# Health Care Expenditures and Use Associated With Heart Disease or Stroke Among US Adults With Diabetes: A Cohort Study Using MEPS 2023 to 2024

*With a Medicare claims programming demonstration using synthetic CMS data*

Surabhi Bhola, BDS, MPH

## Summary

**Objective.** To estimate health care expenditures and use in 2024 associated with heart disease or stroke reported in 2023 among US adults with diabetes.

**Data.** Medical Expenditure Panel Survey (MEPS) Panel 28 Longitudinal File, a nationally representative survey of the US civilian noninstitutionalized population. Conditions and covariates were measured in 2023; outcomes in 2024.

**Methods.** Cohort study of 995 adults with diabetes in a longitudinal panel survey, representing an estimated 29.9 million US civilian noninstitutionalized adults. The primary outcome, 2024 total health care expenditures, was modeled with a one-part generalized linear model (log link, quasi-Poisson variance) using recycled predictions, with 95% confidence intervals (CIs) from 500 survey bootstrap replicates.

**Main result.** Adults with diabetes and heart disease or stroke had an adjusted mean of $25,850 in 2024 expenditures, compared with $18,997 for those without, a difference of $6,853 (95% CI −$1,189 to $14,894) and a ratio of 1.36 (0.97 to 1.92). They had about twice the rate of emergency department visits (rate ratio 2.03, 1.31 to 3.17).

**Interpretation.** The direction and size of the expenditure difference were consistent across the primary and sensitivity models (adjusted differences $6,853 to $7,521; ratios 1.36 to 1.38), but the estimate is imprecise: the 95% CI for the primary analysis includes no difference.

**Main limitation.** Conditions are self-reported, and residual confounding cannot be ruled out in an observational design.

The project also includes a claims programming demonstration on synthetic Medicare data (Part 2). Its numbers are not findings and are not compared with the MEPS results.

## 1. Background

Diabetes is among the most costly chronic conditions in the United States (Parker et al., 2024), and cardiovascular disease is its leading cause of illness and death. This analysis provides current estimates, using 2023 to 2024 data, of the annual health care use and expenditures associated with heart disease or stroke among adults with diabetes. It is not intended as a new finding; it updates a well-documented relationship with recent nationally representative data and current health economics methods.

## 2. Methods

### 2.1 Design and Data Source

Cohort study using existing longitudinal panel data from the MEPS Panel 28 Longitudinal File (Agency for Healthcare Research and Quality). Panel members are interviewed in 5 rounds over 2 years. Baseline characteristics were taken from 2023 and outcomes from 2024. The statistical analysis plan (docs/protocol_SAP.md) was written before any outcome was examined, and all later changes are documented in Amendment 1 of that plan.

### 2.2 Study Population

Respondents were included if they were aged 18 or older at the end of 2023, reported a diabetes diagnosis in 2023, and responded in all 5 interview rounds (Figure 1). Of 8,872 Panel 28 respondents, 995 met all criteria. No respondents were excluded for invalid condition answers, missing expenditures or nonpositive weights.

![Figure 1. MEPS cohort flow](../results/figures/fig1_flow_meps.png)

Three respondents (all in the group without heart disease or stroke) were missing hypertension (n = 1) or high cholesterol (n = 2) and were excluded from adjusted models (complete-case analysis, n = 992). Unadjusted estimates use the full cohort (n = 995).

### 2.3 Exposure

Adults with diabetes were classified as having heart disease or stroke if, in 2023, they reported ever being told they had coronary heart disease, angina, myocardial infarction or stroke. Each person was counted once regardless of how many of these conditions they reported. The comparison group, adults with diabetes without heart disease or stroke, may still have other chronic conditions.

### 2.4 Outcomes

- **Primary:** total health care expenditures in 2024, from all sources of payment.
- **Secondary:** any hospitalization, number of hospital discharges and number of emergency department visits in 2024. Out-of-pocket expenditures are reported descriptively only.

### 2.5 Covariates

Models adjusted for 2023 age, sex, race and ethnicity, census region, family income (as a percentage of the federal poverty level), health insurance, hypertension and high cholesterol. Each covariate plausibly affects both the chance of having heart disease or stroke and health care expenditures, and each differed between groups (absolute standardized mean difference [SMD] 0.15 to 0.75). Non-Hispanic Asian and other or multiple races were combined (n = 104) because of small cells. Baseline 2023 expenditures were not adjusted for, because they may partly reflect the exposure itself.

### 2.6 Statistical Analysis

All estimates account for the MEPS complex survey design (strata, primary sampling units and longitudinal weights). The design was built on all respondents, with the study cohort analyzed as a domain, so that standard errors are not understated.

**Expenditures.** Because expenditures are right-skewed and only 37 adults (3.7%) had none, the primary model was a one-part generalized linear model with a log link and quasi-Poisson variance, fitted to all adults including those with $0. Adjusted means were estimated with recycled predictions: every adult's expenditures were predicted first as if they had heart disease or stroke and then as if they did not, and the weighted averages were compared. CIs came from 500 survey bootstrap replicates; the CI for the ratio was calculated on the log scale. A two-part model was considered during the methods review but was not used, because its first part failed to converge in 457 of 500 bootstrap replicates (only 2 zero spenders in the exposed group). The one-part model converged in all 500 replicates. This choice, and the reason for it, are documented in SAP Amendment 1.

**Use outcomes.** Any hospitalization was modeled with survey-weighted logistic regression (odds ratio) and counts with quasi-Poisson regression (rate ratios). Uninsured adults were combined with those with public insurance only in these models because no uninsured adult was hospitalized.

**Sensitivity analyses.** Linear regression on all adults; linear regression excluding the top 1% of spenders (above $146,051); Gamma regression among adults with any expenditures; and a 3-group exposure (one of the two conditions only, and both, each compared with neither).

**Subgroup.** Adults aged 65 or older with Medicare in both years (n = 507).

Analyses used DuckDB SQL for cohort building and R 4.4.1 (survey package) for estimation.

## 3. Results

### 3.1 Cohort

The cohort included 723 adults with diabetes without heart disease or stroke and 272 with it, representing about 22.6 million and 7.3 million US adults. Those with heart disease or stroke were older (mean age 68 vs 59 years), more often male (59% vs 49%), more often had public insurance only (61% vs 41%) and more often had hypertension (89% vs 69%) and high cholesterol (85% vs 66%) (Table 1). Their 2023 expenditures were already higher ($32,064 vs $13,639). All covariates had absolute SMDs above 0.1. Only 4 adults with heart disease or stroke were uninsured, so estimates for that cell are unreliable.

![Table 1. Baseline characteristics](../results/tables/table1_baseline_meps.png)

### 3.2 Unadjusted Outcomes

Unadjusted mean 2024 expenditures were $28,707 (95% CI $22,704 to $34,710) for adults with heart disease or stroke and $18,274 ($15,470 to $21,078) for those without (Figure 2). Medians were $17,254 and $8,025, reflecting a strongly skewed distribution (maximum $847,517). Any hospitalization was 22.3% vs 12.2%, mean hospital discharges 0.40 vs 0.19 and mean emergency department visits 0.68 vs 0.29 (all survey-weighted and unadjusted).

![Figure 2. Unadjusted 2024 expenditures](../results/figures/fig2_meps_spending.png)

### 3.3 Adjusted Expenditures

After adjustment, mean 2024 expenditures were $25,850 ($19,333 to $32,366) with heart disease or stroke and $18,997 ($15,947 to $22,048) without. The adjusted difference was $6,853 (−$1,189 to $14,894) and the ratio of means 1.36 (0.97 to 1.92) (Table 2, Figure 3). Adjustment reduced the difference from $10,433 unadjusted.

![Table 2. Adjusted 2024 expenditures and use](../results/tables/table2_adjusted_outcomes_meps.png)

![Figure 3. Adjusted estimates](../results/figures/fig3_forest_adjusted_meps.png)

### 3.4 Adjusted Use

Adults with heart disease or stroke had higher adjusted rates of emergency department visits (rate ratio 2.03, 1.31 to 3.17) and hospital discharges (1.69, 1.01 to 2.83). The odds of any hospitalization were also higher, but the 95% CI included 1 (odds ratio 1.61, 0.95 to 2.75).

### 3.5 Sensitivity and Subgroup Analyses

All expenditure models pointed the same way (Table S1). The linear model gave $7,521 (−$882 to $15,925). Excluding the top 1% of spenders gave $6,987 ($1,943 to $12,031), suggesting that the wide primary CI is driven by a small number of very high spenders. The Gamma model among adults with any expenditures gave a ratio of 1.38 (1.01 to 1.89). Linear model residuals were strongly right-skewed and some predictions were below $0 (Figure S1), which is why the linear model is a sensitivity analysis only. Adults with both heart disease and stroke (n = 55) had the largest difference ($19,390, −$9,671 to $48,452), but the estimate is very imprecise.

![Table S1. Sensitivity analyses](../results/tables/table_s1_sensitivity_meps.png)

![Figure S1. Linear model residuals](../results/figures/figS1_residuals_linear_model.png)

Among adults aged 65 or older with Medicare (n = 507), the adjusted difference was $9,465 (−$699 to $19,630) and the ratio 1.48 (1.01 to 2.17). The dollar CI just includes zero while the ratio CI just excludes 1; both are borderline and are measured on different scales.

## 4. Part 2: Claims Programming Demonstration (Synthetic Data)

To show claims-based methods, the same design was applied to the CMS 2008 to 2010 Data Entrepreneurs' Synthetic Public Use File (DE-SynPUF), Sample 1. These data are synthetic: they keep the structure of Medicare claims but not real relationships between variables. **No result in this section is a finding, and none is compared with MEPS.**

The pipeline selected beneficiaries aged 65 or older with diabetes and continuous Parts A and B fee-for-service enrollment without HMO months in 2008 and 2009 (n = 23,915; Figure 4). Baseline conditions came from 2008 Chronic Conditions Data Warehouse flags. Inpatient claims were typed, multi-segment claims were collapsed to one stay (68 second segments), overlapping stays were logged, and 2009 admissions and payments were counted with all eligible beneficiaries in the denominator (Figure 5). A diagnosis-code demonstration showed that only 46% of beneficiaries flagged with diabetes and hospitalized in 2008 had a diabetes code on an inpatient claim, illustrating why chronic conditions are not identified from inpatient claims alone.

![Figure 4. Synthetic claims cohort flow](../results/figures/fig4_flow_claims_synthetic.png)

![Figure 5. Synthetic claims demonstration](../results/figures/fig5_claims_synthetic_demo.png)

The full pipeline was independently reprogrammed in SAS from the raw files. PROC COMPARE showed all 9 validation metrics identical (eligible beneficiaries, cohort and group sizes, unique claims, admissions, total and mean payments).

A real-data version would use ICD-10-CM codes (docs/icd10_codes.csv) and would add outpatient, carrier and Part D claims.

## 5. Survey vs Claims Data: Key Differences

| | MEPS (survey) | Medicare claims |
|---|---|---|
| Who is covered | US civilian noninstitutionalized population, all ages and payers | Medicare beneficiaries; fee-for-service only unless Medicare Advantage encounter data are added |
| How conditions are identified | Self-report ("ever told by a doctor") | Billing diagnosis codes, often requiring repeated claims |
| What expenditures mean | All payers combined, including out-of-pocket | Amounts Medicare paid; out-of-pocket only partly visible |
| Strengths | National estimates, all payers, sociodemographic detail | Large samples, exact dates, service-level detail, longitudinal follow-up |
| Weaknesses | Recall error, small samples for subgroups | Little sociodemographic detail (no income), and codes reflect billing rather than confirmed diagnoses |

Survey data suit questions about national burden across payers and populations; claims data suit questions about service patterns, timing and large subgroups within one payer. The two sources should not be compared numerically unless the populations, years and definitions are aligned.

## 6. Limitations

- Heart disease, stroke, diabetes, hypertension and high cholesterol are self-reported ever-diagnosed conditions; type 1 and type 2 diabetes are not separated.
- Conditions were measured in 2023 and outcomes in 2024, but the timing of onset is unknown, so the order of hypertension, high cholesterol and heart disease or stroke cannot be confirmed.
- As in any observational study, unmeasured confounding (for example, disease duration and severity, or kidney disease) may remain.
- The exposed group is small (n = 272; n = 55 with both conditions), so CIs are wide.
- MEPS excludes institutionalized adults (for example, nursing home residents), who likely have higher costs, and panel nonresponse may introduce bias despite weighting.
- Analysis decisions changed after initial results were seen; all changes and their reasons are documented in SAP Amendment 1.
- The claims component uses synthetic data and illustrates methods only.

## 7. Conclusion

Among US adults with diabetes, heart disease or stroke was associated with about $6,900 higher annual health care expenditures, consistent across models but imprecise, and with about twice the rate of emergency department visits.

## Reproducibility

All code is in this repository, with one numbered script per step. R/run_all.R reruns the full analysis in order. Package versions are locked with renv.

Raw data are not included because of their size. R/01_import.R downloads the MEPS Panel 28 Longitudinal File (HC-257) from AHRQ and the DE-SynPUF Sample 1 files from CMS, and docs/source_checksums.csv lists the exact files used so a rerun can confirm they match.

## Reference

Parker ED, Lin J, Mahoney T, et al. Economic Costs of Diabetes in the U.S. in 2022. Diabetes Care. 2024;47(1):26-43.
