# ===== SAS validation prep: save 9 SQL metrics for PROC COMPARE =====
library(DBI); library(duckdb)

con <- dbConnect(duckdb(), "data/processed/rwe.duckdb", read_only = TRUE)
sql_metrics <- dbGetQuery(con, "
  SELECT 'eligible_beneficiaries' AS metric, COUNT(*)::DOUBLE AS value FROM mcr_flags
    WHERE f_alive_index AND f_age65 AND f_ffs_2008 AND f_ffs_2009
  UNION ALL SELECT 'diabetes_cohort', COUNT(*) FROM mcr_cohort
  UNION ALL SELECT 'group_0', COUNT(*) FILTER (WHERE additional_condition_count = 0) FROM mcr_cohort
  UNION ALL SELECT 'group_1', COUNT(*) FILTER (WHERE additional_condition_count = 1) FROM mcr_cohort
  UNION ALL SELECT 'group_2', COUNT(*) FILTER (WHERE additional_condition_count = 2) FROM mcr_cohort
  UNION ALL SELECT 'unique_claims_all', COUNT(DISTINCT claim_id) FROM ip_typed
  UNION ALL SELECT 'followup_admissions_cohort', SUM(followup_admissions) FROM mcr_analytic
  UNION ALL SELECT 'total_inpatient_payment_cohort', SUM(total_inpatient_payment) FROM mcr_analytic
  UNION ALL SELECT 'mean_payment_per_beneficiary', AVG(total_inpatient_payment) FROM mcr_analytic")
dbDisconnect(con, shutdown = TRUE)

# Save for upload to SAS OnDemand
readr::write_csv(sql_metrics, "results/tables/sql_metrics.csv")
print(sql_metrics)