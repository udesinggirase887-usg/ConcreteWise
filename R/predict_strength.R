predict_concrete_strength <- function(model, values, level = 0.95) {
  if(is.null(model)) stop("Prediction engine is not configured. Train and save the BART model first.")
  if(!requireNamespace("BART",quietly=TRUE)) stop("Install the BART package before predicting.")
  x <- as.data.frame(as.list(values[model$predictor_names]))
  xmat <- as.matrix(x)
  storage.mode(xmat) <- "double"
  # predict.wbart returns posterior draws for f(x); mu restores the training response offset.
  f_draws <- as.matrix(predict(model$fit,newdata=xmat,mu=model$fit$mu))
  sigma_draws <- as.numeric(model$fit$sigma)
  if(nrow(f_draws)!=length(sigma_draws) && ncol(f_draws)==length(sigma_draws))
    f_draws <- t(f_draws)
  if(nrow(f_draws)!=length(sigma_draws))
    stop("BART posterior draw dimensions do not match residual-scale draws.")
  y_draws <- as.numeric(f_draws[,1])+stats::rnorm(nrow(f_draws),0,sigma_draws)
  raw <- predictive_interval_from_draws(matrix(y_draws,ncol=1),level)
  raw_lower <- raw[1,"lower"]
  raw_upper <- raw[1,"upper"]
  adjusted <- expand_predictive_interval(raw_lower,raw_upper,model$calibration_q)
  lower <- adjusted$lower
  upper <- adjusted$upper
  point <- raw[1,"point"]
  if(!(lower<=point && point<=upper))
    stop("Predictive interval integrity check failed.")
  list(prediction=point,lower=lower,upper=upper,width=upper-lower,
    level=level,raw_lower=raw_lower,raw_upper=raw_upper,draws=y_draws,
    calibration_q=model$calibration_q,calibration_method=model$metadata$calibration_method)
}
