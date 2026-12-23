# ===== Helper: run a .sql file and print each result =====

run_sql <- function(con, path) {
  # Read the file and remove -- comments
  sql   <- gsub("--[^\n]*", "", readr::read_file(path))
  # Split into separate queries at each ;
  stmts <- trimws(strsplit(sql, ";")[[1]])
  # Run each query: print results for SELECT, just run anything else
  for (s in stmts[nzchar(stmts)]) {
    if (grepl("^(SELECT|WITH)", s, ignore.case = TRUE)) print(DBI::dbGetQuery(con, s))
    else DBI::dbExecute(con, s)
  }
  invisible(TRUE)
}