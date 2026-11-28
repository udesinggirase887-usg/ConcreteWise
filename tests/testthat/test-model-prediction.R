root <- getwd()
if(!file.exists(file.path(root,"R","validate_inputs.R")))
  root <- normalizePath(file.path(root,"../.."),mustWork=TRUE)
source(file.path(root,"R","validate_inputs.R"))
source(file.path(root,"R","interval_calibration.R"))
source(file.path(root,"R","load_model.R"))
source(file.path(root,"R","predict_strength.R"))
test_that("model loading and predictions use a fitted BART object", {
  skip_if_not_installed("BART")
  set.seed(91)
  x <- matrix(stats::runif(40*8),nrow=40)
  colnames(x) <- concrete_predictors
  y <- 25+10*x[,1]+stats::rnorm(40)
  set.seed(91)
  fit <- BART::wbart(x.train=x,y.train=y,ntree=5,nskip=10,
    ndpost=20,nkeeptreedraws=20,printevery=0)
  center <- colMeans(x)
  scale_x <- apply(x,2,stats::sd)
  scaled <- scale(x,center=center,scale=scale_x)
  model <- list(fit=fit,
    domain=list(min=apply(x,2,min),max=apply(x,2,max)),
    predictor_names=concrete_predictors,calibration_q=0,
    metadata=list(calibration_method="unit-test interval"),
    importance=data.frame(Variable=concrete_predictors,RelativeInclusion=rep(1/8,8)),
    joint_domain=list(center=center,scale=scale_x,
      training_scaled=scaled,cutoff=100))
  f <- tempfile(fileext=".rds")
  saveRDS(model,f)
  loaded <- load_concrete_model(f)
  expect_false(is.null(loaded))
  values <- as.list(x[1,])
  prediction <- predict_concrete_strength(loaded,values)
  expect_true(is.finite(prediction$prediction))
  expect_true(prediction$lower<=prediction$prediction)
  expect_true(prediction$prediction<=prediction$upper)
  expect_gt(prediction$width,0)
  expect_length(prediction$draws,20)
  unlink(f)
})
test_that("missing model artifacts do not load", {
  expect_null(load_concrete_model(tempfile(fileext=".rds")))
})
