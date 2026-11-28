# Project setup and dependency checks
set.seed(123)
packages <- c("readxl","ggplot2","ranger","BART","shiny","bslib","plotly","testthat")
missing <- packages[!vapply(packages,requireNamespace,logical(1),quietly=TRUE)]
if(length(missing)) install.packages(missing,repos="https://cloud.r-project.org")
folders <- c("data/raw","data/processed","outputs/figures","outputs/tables","models")
invisible(lapply(folders,dir.create,recursive=TRUE,showWarnings=FALSE))
cat("ConcreteWise setup complete. Working directory:",getwd(),"\\n")
