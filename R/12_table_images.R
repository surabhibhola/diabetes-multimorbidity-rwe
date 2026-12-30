# Table images for GitHub
# GitHub shows HTML files as code, so each gt table is also saved as a PNG that the report and README can display. Each image is a screenshot of the
# HTML table taken in a headless Chrome session (webshot2), so it matches the HTML table exactly.

library(webshot2)

tables <- c(
  "results/tables/table1_baseline_meps.html",
  "results/tables/table2_adjusted_outcomes_meps.html",
  "results/tables/table_s1_sensitivity_meps.html"
)

stopifnot(all(file.exists(tables)))

for (f in tables) {
  out <- sub("\\.html$", ".png", f)
  webshot(f, out, selector = "table", zoom = 2, vwidth = 1100)
  message("Saved ", out)
}

# Check that every image was written
pngs <- sub("\\.html$", ".png", tables)
print(data.frame(file = pngs, exists = file.exists(pngs), kb = round(file.size(pngs) / 1024)))