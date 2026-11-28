root <- getwd()
if(!file.exists(file.path(root,"R","record_lab_validation.R")))
  root <- normalizePath(file.path(root,"../.."),mustWork=TRUE)
source(file.path(root,"R","record_lab_validation.R"))
test_that("lab validation records link actual strength to the saved prediction", {
  z <- list(created="2026-11-28 10:00:00",target=35,
    inputs=c(Cement=350,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
      Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28),
    prediction=list(prediction=38,lower=31,upper=45))
  row <- build_lab_validation_record(z,"MIX-01","Plant A",40,28,"cube test")
  expect_equal(row$PredictedMPa,38)
  expect_equal(row$ActualMPa,40)
  expect_true(row$ActualWithinInterval)
  expect_equal(row$Age,28)
})
test_that("invalid laboratory results are rejected", {
  z <- list(created="now",target=35,inputs=c(Age=28),
    prediction=list(prediction=38,lower=31,upper=45))
  expect_error(build_lab_validation_record(z,"","Plant A",40,28),"identifier")
  expect_error(build_lab_validation_record(z,"MIX-01","Plant A",-1,28),"non-negative")
  expect_error(build_lab_validation_record(z,"MIX-01","Plant A",40,0),"Testing age")
})
