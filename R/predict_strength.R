predict_concrete_strength <- function(model, values, level = 0.95) {
  if (is.null(model)) stop("Prediction engine is not configured. Train and save the BART model first.")
  if (!requireNamespace("BART", quietly=TRUE)) stop("Install the BART package before predicting.")
  x <- as.data.frame(as.list(values[model$predictor_names]))
  xmat <- as.matrix(x)
  storage.mode(xmat) <- "double"
  # predict.wbart returns posterior draws for f(x); sigma draws add future-observation noise.
  f_draws <- predict(model$fit, newdata=xmat, mu=model$fit$mu)
  f_draws <- as.matrix(f_draws)
  sigma_draws <- as.numeric(model$fit$sigma)
  if (nrow(f_draws) != length(sigma_draws) && ncol(f_draws) == length(sigma_draws))
    f_draws <- t(f_draws)
  if (nrow(f_draws) != length(sigma_draws))
    stop("BART posterior draw dimensions do not match residual-scale draws.")
  set.seed(NULL)
  y_draws <- as.numeric(f_draws[,1]) + stats::rnorm(nrow(f_draws),0,sigma_draws)
  alpha <- (1-level)/2
  raw_lower <- unname(stats::quantile(y_draws,alpha,names=FALSE))
  raw_upper <- unname(stats::quantile(y_draws,1-alpha,names=FALSE))
  # Split-conformal calibration offset is estimated on a separate calibration set.
  q <- model$calibration_q
  lower <- raw_lower - q
  upper <- raw_upper + q
  list(prediction=stats::median(y_draws), lower=lower, upper=upper,
       width=upper-lower, level=level, raw_lower=raw_lower,
       raw_upper=raw_upper, draws=y_draws,
       calibration_q=q, calibration_method=model$metadata$calibration_method)
}
