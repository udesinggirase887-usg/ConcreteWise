# Project setup
set.seed(123)
packages <- c("readxl", "ggplot2", "ranger", "BART")
missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")
folders <- c("data/raw", "outputs/figures", "outputs/tables")
invisible(lapply(folders, dir.create, recursive = TRUE, showWarnings = FALSE))
cat("ConcreteWise setup complete. Working directory:", getwd(), "\n")
