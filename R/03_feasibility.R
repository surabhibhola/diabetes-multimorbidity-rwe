# ===== Feasibility check: run the inspect queries =====
library(DBI); library(duckdb)
source("R/02_run_sql.R")

con <- dbConnect(duckdb(), "data/processed/rwe.duckdb", read_only = TRUE)
run_sql(con, "sql/00_inspect.sql")
dbDisconnect(con, shutdown = TRUE)