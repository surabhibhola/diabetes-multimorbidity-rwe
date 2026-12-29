# ===== Data import: load raw MEPS and CMS files into DuckDB =====
library(DBI); library(duckdb); library(haven); library(dplyr)
options(timeout = 900)

src <- c(
  meps   = "https://meps.ahrq.gov/mepsweb/data_files/pufs/h257/h257dta.zip",
  bene08 = "https://www.cms.gov/research-statistics-data-and-systems/downloadable-public-use-files/synpufs/downloads/de1_0_2008_beneficiary_summary_file_sample_1.zip",
  bene09 = "https://www.cms.gov/research-statistics-data-and-systems/downloadable-public-use-files/synpufs/downloads/de1_0_2009_beneficiary_summary_file_sample_1.zip",
  ip     = "https://www.cms.gov/research-statistics-data-and-systems/downloadable-public-use-files/synpufs/downloads/de1_0_2008_to_2010_inpatient_claims_sample_1.zip")

for (nm in names(src)) {
  z <- file.path("data/raw", basename(src[[nm]]))
  if (!file.exists(z)) download.file(src[[nm]], z, mode = "wb")
  unzip(z, exdir = "data/raw")
}
list.files("data/raw")
write.csv(data.frame(file = list.files("data/raw", full.names = TRUE),
                     md5  = tools::md5sum(list.files("data/raw", full.names = TRUE))),
          "docs/source_checksums.csv", row.names = FALSE)

con <- dbConnect(duckdb(), "data/processed/rwe.duckdb")

meps <- read_dta(list.files("data/raw", pattern = "h257.*\\.dta$", full.names = TRUE)) |>
  zap_labels() |> rename_with(toupper)
dbWriteTable(con, "meps_raw", meps, overwrite = TRUE)

csvs <- list.files("data/raw", pattern = "\\.csv$", full.names = TRUE, ignore.case = TRUE)
load_csv <- function(table, pattern) {
  f <- grep(pattern, csvs, value = TRUE, ignore.case = TRUE)
  stopifnot(length(f) == 1)
  dbExecute(con, sprintf("CREATE OR REPLACE TABLE %s AS SELECT * FROM read_csv('%s', all_varchar = true)", table, f))
}
load_csv("bene08_raw", "2008_Beneficiary")
load_csv("bene09_raw", "2009_Beneficiary")
load_csv("ip_raw", "Inpatient")

print(sapply(c("meps_raw", "bene08_raw", "bene09_raw", "ip_raw"),
             \(t) dbGetQuery(con, paste("SELECT COUNT(*) AS n FROM", t))$n))
dbDisconnect(con, shutdown = TRUE)