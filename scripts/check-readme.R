# Fail if the README's quickstart is not exactly examples/point_forecast.R, or
# its no-key snippet not exactly examples/quickstart.R, so the README can never
# rot (CI runs the examples).
#
#   Rscript scripts/check-readme.R

script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
root <- normalizePath(file.path(dirname(script), ".."))
readme <- readLines(file.path(root, "README.md"), warn = FALSE)

# The first ```r block after the heading line `heading`.
block <- function(heading) {
  start <- which(readme == heading)
  if (length(start) != 1L) {
    return(NULL)
  }
  fence <- which(readme == "```r")
  fence <- fence[fence > start][[1]]
  close <- which(readme == "```")
  close <- close[close > fence][[1]]
  readme[seq(fence + 1L, close - 1L)]
}

check <- function(heading, example) {
  snippet <- block(heading)
  code <- readLines(file.path(root, "examples", example), warn = FALSE)
  if (!identical(snippet, code)) {
    cat("README block under \"", heading, "\" and examples/", example, " differ\n", sep = "")
    quit(status = 1)
  }
}

check("## Quickstart", "point_forecast.R")
check("### No key: named locations", "quickstart.R")
cat("README quickstart matches examples/point_forecast.R and examples/quickstart.R\n")
