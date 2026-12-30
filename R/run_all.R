# Run the full analysis in order
# Each script runs in its own fresh R session (Rscript), so no step depends on
# objects left over from an earlier step. R/02_run_sql.R is a helper that the
# SQL steps load themselves, so it is not run on its own.
# The SAS validation (sas/validate_medicare.sas) runs separately in SAS.

steps <- c(
  "R/01_import.R",            # download raw files, checksums, load DuckDB
  "R/03_feasibility.R",       # inspect raw tables (sql/00)
  "R/04_meps_cohort.R",       # MEPS cohort and attrition (sql/01)
  "R/05_medicare_cohort.R",   # synthetic Medicare cohort and attrition (sql/02)
  "R/06_claims_check.R",      # claim typing and segment checks (sql/03)
  "R/07_claims_outcomes.R",   # claims stays and outcomes (sql/04)
  "R/08_meps_descriptives.R", # Table 1 and unadjusted outcomes
  "R/09_meps_models.R",       # adjusted models, Table 2, Table S1, Figure S1
  "R/10_sql_metrics.R",       # SQL metrics for SAS validation
  "R/11_figures.R",           # Figures 1 to 5
  "R/12_table_images.R"       # PNG copies of Tables 1, 2 and S1 for GitHub
)

stopifnot(all(file.exists(steps)))

for (f in steps) {
  message("Running ", f)
  t0 <- Sys.time()
  status <- system2("Rscript", f)
  if (status != 0) stop(f, " failed (exit status ", status, ")")
  message("Finished ", f, " in ", round(difftime(Sys.time(), t0, units = "mins"), 1), " min")
}

message("All steps finished")