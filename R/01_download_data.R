# Download UCI Concrete Compressive Strength data
source("R/00_setup.R")
url <- "https://archive.ics.uci.edu/static/public/165/concrete+compressive+strength.zip"
zipfile <- "data/raw/concrete_data.zip"
if (!file.exists(zipfile)) download.file(url, zipfile, mode = "wb")
members <- unzip(zipfile, list = TRUE)$Name
xls <- members[grepl("\\.xls$", members, ignore.case = TRUE)][1]
if (is.na(xls)) stop("Excel dataset not found in UCI ZIP.")
unzip(zipfile, files = xls, exdir = "data/raw", overwrite = TRUE)
dat <- readxl::read_excel(file.path("data/raw", xls), col_names = FALSE)
if (ncol(dat) != 9) stop("Expected 9 columns; check source file.")
names(dat) <- c("Cement","BlastFurnaceSlag","FlyAsh","Water","Superplasticizer",
                "CoarseAggregate","FineAggregate","Age","Strength")
dat <- as.data.frame(dat)
dat[] <- lapply(dat, as.numeric)
if (anyNA(dat)) stop("Missing/non-numeric values found.")
write.csv(dat, "data/concrete_strength.csv", row.names = FALSE)
cat("Downloaded", nrow(dat), "observations.\n")
