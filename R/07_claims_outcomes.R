# ===== Claims outcomes: build stays and KPIs, save the tables =====
library(DBI); library(duckdb)
source("R/02_run_sql.R")

con <- dbConnect(duckdb(), "data/processed/rwe.duckdb")   # not read-only: this step creates tables
run_sql(con, "sql/04_claims_outcomes.sql")

# Save KPI table and ICD-9 demo
dir.create("results/tables", recursive = TRUE, showWarnings = FALSE)
readr::write_csv(dbGetQuery(con, "SELECT * FROM mcr_kpis ORDER BY sort_order, group_label"),
                 "results/tables/kpis_medicare_synthetic.csv")
readr::write_csv(dbGetQuery(con, "SELECT * FROM icd9_demo"),
                 "results/tables/icd9_demo.csv")
dbDisconnect(con, shutdown = TRUE)