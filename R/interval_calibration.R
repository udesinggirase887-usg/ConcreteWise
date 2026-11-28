# Predictive interval summaries and split-conformal expansion.
predictive_interval_from_draws <- function(draws, level=0.95) {
  draws <- as.matrix(draws)
  if(!is.numeric(draws) || nrow(draws)<2L || ncol(draws)<1L ||
     any(!is.finite(draws)))
    stop("Posterior predictive draws must be a finite numeric matrix.")
  if(length(level)!=1L || !is.finite(level) || level<=0 || level>=1)
    stop("Interval level must be between 0 and 1.")
  alpha <- 1-level
  lower <- apply(draws,2,stats::quantile,probs=alpha/2,names=FALSE)
  upper <- apply(draws,2,stats::quantile,probs=1-alpha/2,names=FALSE)
  point <- apply(draws,2,stats::median)
  cbind(lower=as.numeric(lower),upper=as.numeric(upper),point=as.numeric(point))
}
split_conformal_expansion <- function(lower, upper, observed, level=0.95) {
  if(length(lower)==0L || length(lower)!=length(upper) ||
     length(lower)!=length(observed) ||
     any(!is.finite(c(lower,upper,observed))) || any(lower>upper))
    stop("Calibration intervals and observed values must be finite and aligned.")
  if(length(level)!=1L || !is.finite(level) || level<=0 || level>=1)
    stop("Calibration level must be between 0 and 1.")
  n <- length(observed)
  scores <- pmax(lower-observed,observed-upper,0)
  probability <- min(1,ceiling((n+1)*level)/n)
  unname(stats::quantile(scores,probs=probability,type=1))
}
expand_predictive_interval <- function(lower, upper, offset) {
  if(length(offset)!=1L || !is.finite(offset) || offset<0 ||
     any(!is.finite(c(lower,upper))) || any(lower>upper))
    stop("Invalid interval bounds or conformal expansion.")
  list(lower=lower-offset,upper=upper+offset)
}
