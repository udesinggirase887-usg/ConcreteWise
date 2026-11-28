root <- getwd()
if(!file.exists(file.path(root,"R","validate_inputs.R")))
  root <- normalizePath(file.path(root,"../.."),mustWork=TRUE)
source(file.path(root,"R","validate_inputs.R"))
test_that("valid concrete inputs pass validation", {
  x <- list(Cement=350,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28)
  z <- validate_mix_inputs(x)
  expect_equal(length(z$values),8)
  expect_length(z$warnings,0)
})
test_that("negative quantities are rejected", {
  x <- list(Cement=-1,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28)
  expect_error(validate_mix_inputs(x),"Negative quantities")
})
test_that("missing and non-numeric values are rejected", {
  x <- list(Cement=NA,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28)
  expect_error(validate_mix_inputs(x),"valid number")
})
test_that("unsupported age is rejected", {
  x <- list(Cement=350,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=366)
  expect_error(validate_mix_inputs(x),"Age must be")
})
test_that("out of training range produces a warning, not silent clipping", {
  x <- list(Cement=350,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28)
  domain <- list(min=setNames(rep(0,8),concrete_predictors),
    max=setNames(rep(100,8),concrete_predictors))
  z <- validate_mix_inputs(x,domain)
  expect_true(length(z$warnings)>0)
  expect_equal(z$values[["Cement"]],350)
})

test_that("unusual combinations are flagged against the joint training domain", {
  source(file.path(root,"R","validate_inputs.R"))
  x <- c(Cement=350,BlastFurnaceSlag=0,FlyAsh=0,Water=180,
    Superplasticizer=5,CoarseAggregate=1000,FineAggregate=750,Age=28)
  jd <- list(center=rep(0,8),scale=rep(1,8),
    training_scaled=matrix(0,nrow=10,ncol=8),cutoff=1)
  expect_length(joint_domain_warning(x,jd),1)
})
