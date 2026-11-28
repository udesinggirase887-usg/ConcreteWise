root <- getwd()
if(!file.exists(file.path(root,"R","validate_inputs.R")))
  root <- normalizePath(file.path(root,"../.."),mustWork=TRUE)
source(file.path(root,"R","generate_report.R"))
test_that("PDF report generation writes a PDF file", {
  f <- tempfile(fileext=".pdf")
  inputs <- c(Cement=350,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28)
  prediction <- list(prediction=38,lower=31,upper=45,width=14,
    calibration_method="split conformal")
  assessment <- list(label="Borderline mix",
    message="The predicted range overlaps the target.",colour="warning")
  info <- list(model="BART",ntree=200,nskip=5000,ndpost=2000,
    calibration_method="Independent split-conformal interval expansion")
  generate_prediction_pdf(f,inputs,35,prediction,assessment,info)
  expect_true(file.exists(f))
  expect_gt(file.info(f)$size,0)
  unlink(f)
})
