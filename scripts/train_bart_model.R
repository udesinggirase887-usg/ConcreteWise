# Fit the research BART model and independently calibrate its predictive interval.
# The final test split is not used for model fitting or calibration selection.
source("R/validate_inputs.R")
if(!requireNamespace("BART",quietly=TRUE)) install.packages("BART")
if(!requireNamespace("readxl",quietly=TRUE)) install.packages("readxl")
dir.create("models",showWarnings=FALSE)
dir.create("data/raw",recursive=TRUE,showWarnings=FALSE)
dir.create("outputs/tables",recursive=TRUE,showWarnings=FALSE)

url <- "https://archive.ics.uci.edu/static/public/165/concrete+compressive+strength.zip"
zipfile <- "data/raw/concrete_data.zip"
if(!file.exists(zipfile)) utils::download.file(url,zipfile,mode="wb")
members <- utils::unzip(zipfile,list=TRUE)$Name
xls <- members[grepl("\\.xls$",members,ignore.case=TRUE)][1]
if(is.na(xls)) stop("UCI Excel file not found in downloaded archive.")
utils::unzip(zipfile,files=xls,exdir="data/raw",overwrite=TRUE)
raw <- as.data.frame(readxl::read_excel(file.path("data/raw",xls),col_names=TRUE))
if(ncol(raw)!=9L) stop("Expected eight predictors and one response in the UCI file.")
names(raw) <- c(concrete_predictors,"Strength")
raw[] <- lapply(raw,as.numeric)
if(anyNA(raw) || any(!is.finite(as.matrix(raw))))
  stop("Dataset contains missing or non-finite values.")
n_original <- nrow(raw)
dat <- raw[!duplicated(raw),,drop=FALSE]
n_removed <- n_original-nrow(dat)
write.csv(dat,"data/concrete_strength_clean.csv",row.names=FALSE)

# Fixed 60/20/20 split: training / calibration / untouched final test.
set.seed(2026)
idx <- sample(seq_len(nrow(dat)))
n_train <- floor(.60*nrow(dat))
n_cal <- floor(.20*nrow(dat))
train <- dat[idx[seq_len(n_train)],,drop=FALSE]
cal <- dat[idx[n_train+seq_len(n_cal)],,drop=FALSE]
test <- dat[idx[(n_train+n_cal+1L):length(idx)],,drop=FALSE]
x_train <- as.matrix(train[,concrete_predictors,drop=FALSE])
x_cal <- as.matrix(cal[,concrete_predictors,drop=FALSE])
x_test <- as.matrix(test[,concrete_predictors,drop=FALSE])
storage.mode(x_train) <- storage.mode(x_cal) <- storage.mode(x_test) <- "double"

set.seed(2026)
fit <- BART::wbart(x.train=x_train,y.train=train$Strength,
  ntree=200,nskip=5000,ndpost=2000,nkeeptreedraws=2000,printevery=250)

posterior_predict <- function(newx) {
  f <- as.matrix(stats::predict(fit,newdata=newx,mu=fit$mu))
  s <- as.numeric(fit$sigma)
  if(nrow(f)!=length(s) && ncol(f)==length(s)) f <- t(f)
  if(nrow(f)!=length(s)) stop("Unexpected BART posterior draw dimensions.")
  noise <- matrix(stats::rnorm(length(f),mean=0,sd=rep(s,ncol(f))),
    nrow=nrow(f),ncol=ncol(f))
  f+noise
}
set.seed(2027)
cal_draws <- posterior_predict(x_cal)
test_draws <- posterior_predict(x_test)
interval_from_draws <- function(draws) {
  cbind(lower=apply(draws,2,stats::quantile,.025,names=FALSE),
    upper=apply(draws,2,stats::quantile,.975,names=FALSE),
    point=apply(draws,2,stats::median))
}
cal_int <- interval_from_draws(cal_draws)
scores <- pmax(cal_int[,"lower"]-cal$Strength,
  cal$Strength-cal_int[,"upper"],0)
conformal_prob <- min(1,ceiling((nrow(cal)+1)*.95)/nrow(cal))
calibration_q <- unname(stats::quantile(scores,probs=conformal_prob,type=1))

test_int <- interval_from_draws(test_draws)
test_lo <- test_int[,"lower"]-calibration_q
test_hi <- test_int[,"upper"]+calibration_q
y <- test$Strength
pred <- test_int[,"point"]
rmse <- sqrt(mean((y-pred)^2))
mae <- mean(abs(y-pred))
r2 <- 1-sum((y-pred)^2)/sum((y-mean(y))^2)
covered <- y>=test_lo & y<=test_hi
interval_score <- function(lo,hi,y,alpha=.05)
  (hi-lo)+(2/alpha)*(lo-y)*(y<lo)+(2/alpha)*(y-hi)*(y>hi)
groups <- cut(pred,breaks=c(-Inf,25,40,Inf),right=FALSE,
  labels=c("Below 25 MPa","25 to below 40 MPa","40 MPa and above"))
by_group <- do.call(rbind,lapply(split(seq_along(y),groups),function(ii)
  data.frame(Group=as.character(groups[ii[1]]),N=length(ii),
    Coverage=mean(covered[ii]),MeanWidth=mean(test_hi[ii]-test_lo[ii]))))
metrics <- data.frame(N_original=n_original,
  N_exact_duplicates_removed=n_removed,N_unique=nrow(dat),
  N_train=nrow(train),N_calibration=nrow(cal),N_test=nrow(test),
  RMSE=rmse,MAE=mae,R_squared=r2,Coverage_95=mean(covered),
  Mean_interval_width=mean(test_hi-test_lo),
  Mean_interval_score=mean(interval_score(test_lo,test_hi,y)))
write.csv(metrics,"outputs/tables/model_metrics.csv",row.names=FALSE)
write.csv(by_group,"outputs/tables/model_coverage_by_strength.csv",row.names=FALSE)
write.csv(data.frame(Actual=y,Predicted=pred,Lower95=test_lo,
  Upper95=test_hi,Covered=covered,PredictedGroup=groups),
  "outputs/tables/model_test_predictions.csv",row.names=FALSE)

imp <- data.frame(Variable=names(fit$varcount.mean),
  InclusionCount=as.numeric(fit$varcount.mean))
imp$RelativeInclusion <- imp$InclusionCount/sum(imp$InclusionCount)
write.csv(imp,"outputs/tables/bart_variable_inclusion.csv",row.names=FALSE)
domain <- list(
  min=vapply(dat[,concrete_predictors,drop=FALSE],min,numeric(1)),
  max=vapply(dat[,concrete_predictors,drop=FALSE],max,numeric(1)))
train_center <- colMeans(x_train)
train_scale <- apply(x_train,2,stats::sd)
train_scale[train_scale==0] <- 1
train_scaled <- scale(x_train,center=train_center,scale=train_scale)
nn_dist <- as.matrix(stats::dist(train_scaled))
diag(nn_dist) <- Inf
joint_cutoff <- unname(stats::quantile(apply(nn_dist,1,min),.99))
joint_domain <- list(center=train_center,scale=train_scale,
  training_scaled=train_scaled,cutoff=joint_cutoff)
metadata <- list(model="BART (BART::wbart)",ntree=200,nskip=5000,ndpost=2000,
  calibration_method="Independent split-conformal interval expansion",
  nominal_level=.95,trained_at=as.character(Sys.time()),
  n_original=n_original,n_duplicates_removed=n_removed,n_unique=nrow(dat),
  n_train=nrow(train),n_calibration=nrow(cal),n_test=nrow(test),
  test_metrics=metrics,coverage_by_strength=by_group)
artifact <- list(fit=fit,domain=domain,joint_domain=joint_domain,predictor_names=concrete_predictors,
  calibration_q=calibration_q,metadata=metadata,importance=imp)
saveRDS(artifact,"models/bart_concrete_model.rds")
cat("Saved models/bart_concrete_model.rds\n")
print(metrics)
print(by_group)
