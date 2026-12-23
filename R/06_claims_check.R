# ===== Claims check: run the claims inspection queries =====
library(DBI); library(duckdb)
source("R/02_run_sql.R")

con <- dbConnect(duckdb(), "data/processed/rwe.duckdb")   # not read-only: this step creates ip_typed
run_sql(con, "sql/03_claims_check.sql")
dbDisconnect(con, shutdown = TRUE)