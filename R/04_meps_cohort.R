# ===== MEPS cohort: build the cohort and save the attrition table =====
library(DBI); library(duckdb)
source("R/02_run_sql.R")

con <- dbConnect(duckdb(), "data/processed/rwe.duckdb")   # not read-only: this step creates tables
run_sql(con, "sql/01_meps_cohort.sql")

# Save attrition table
dir.create("results/tables", recursive = TRUE, showWarnings = FALSE)
readr::write_csv(dbGetQuery(con, "SELECT * FROM meps_attrition ORDER BY step"),
                 "results/tables/table1_attrition_meps.csv")
dbDisconnect(con, shutdown = TRUE)