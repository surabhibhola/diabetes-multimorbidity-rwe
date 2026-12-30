# Health Care Expenditures and Use Associated With Heart Disease or Stroke Among US Adults With Diabetes: A Cohort Study Using MEPS 2023 to 2024

*With a Medicare claims programming demonstration using synthetic CMS data*

Surabhi Bhola, BDS, MPH

## Summary

Among US adults with diabetes, those who also had heart disease or stroke in 2023 had higher health care expenditures and use in 2024. The adjusted difference in mean 2024 expenditures was $6,853 (95% CI −$1,189 to $14,894; ratio 1.36, 0.97 to 1.92), consistent in direction across sensitivity models but imprecise. Emergency department visits were about twice as frequent (rate ratio 2.03, 1.31 to 3.17).

![Table 2. Adjusted 2024 expenditures and use](results/tables/table2_adjusted_outcomes_meps.png)

![Figure 3. Adjusted estimates](results/figures/fig3_forest_adjusted_meps.png)

The full write-up is in [docs/report.md](docs/report.md).

## What the Project Covers

**Part 1. Real-world evidence study (MEPS 2023 to 2024, real data)**
- Statistical analysis plan written before outcomes were examined, with a documented amendment ([docs/protocol_SAP.md](docs/protocol_SAP.md))
- Longitudinal cohort built in DuckDB SQL from the MEPS Panel 28 Longitudinal File (HC-257), with an attrition table and flow diagram
- Baseline characteristics table with absolute standardized mean differences
- Survey-weighted analysis in R (survey package): one-part GLM with recycled predictions and 500 survey bootstrap replicates for expenditures; logistic and quasi-Poisson models for use
- Sensitivity analyses (linear, trimmed, Gamma, 3-group exposure) and a Medicare-age subgroup

**Part 2. Medicare claims programming demonstration (synthetic data)**
- Claims pipeline in DuckDB SQL on the CMS DE-SynPUF Sample 1: continuous Parts A and B fee-for-service enrollment, inpatient claim typing, multi-segment claim collapse, stays, admissions per 100 beneficiaries and payments
- Independent double programming in SAS from the raw files: PROC COMPARE showed all 9 validation metrics identical

**Part 3. Survey vs claims data:** a written comparison of what each source can and cannot answer (no numeric comparison).

## About the Synthetic Data

DE-SynPUF files are synthetic. They keep the structure of Medicare claims but not real relationships between variables, so Part 2 shows programming methods only. Its numbers are not findings and are not compared with the MEPS results.

## Repository Structure

| Folder | Contents |
|---|---|
| R/ | Numbered R scripts, one per step, and R/run_all.R |
| sql/ | Numbered SQL scripts for cohort building and claims processing |
| sas/ | SAS validation program, log and output |
| docs/ | Report, statistical analysis plan, ICD-10-CM code list and source file checksums |
| results/tables/ | Tables (HTML, with PNG copies for viewing on GitHub) and intermediate results (CSV) |
| results/figures/ | Figures (PNG) |

## How to Rerun

1. In R, from the project folder, run `renv::restore()` to install the package versions used.
2. Run `source("R/run_all.R")`. R/01_import.R downloads the public MEPS and DE-SynPUF files into data/raw, records their checksums in docs/source_checksums.csv, and every later step runs in order.
3. The SAS validation (sas/validate_medicare.sas) runs separately in SAS. It reads the DE-SynPUF CSV files directly.
4. R/12_table_images.R saves the PNG copies of the tables and needs Google Chrome installed.

Raw data are not stored in this repository because of their size; R/01_import.R downloads them from AHRQ and CMS.

## Tools

R 4.4.1 (survey, duckdb, ggplot2, gt, gtsummary), DuckDB SQL, SAS (PROC COMPARE), renv and Git.
