# Train Random Forest, Quantile RF and BART
source("R/00_setup.R")
if (!file.exists("data/concrete_strength.csv")) stop("Run 01_download_data.R first.")
d <- read.csv("data/concrete_strength.csv")
set.seed(123)
id <- sample(seq_len(nrow(d)), floor(.8*nrow(d)))
tr <- d[id,]; te <- d[-id,]
xtr <- tr[setdiff(names(tr),"Strength")]
xte <- te[setdiff(names(te),"Strength")]
ytr <- tr$Strength; yte <- te$Strength
threshold <- as.numeric(quantile(ytr,.75))
group <- ifelse(yte >= threshold, "High strength", "Other")
rmse <- function(a,p) sqrt(mean((a-p)^2))
mae <- function(a,p) mean(abs(a-p))
r2 <- function(a,p) 1-sum((a-p)^2)/sum((a-mean(a))^2)

set.seed(123)
rf <- ranger::ranger(Strength~., data=tr, num.trees=500,
                     importance="permutation", seed=123)
rf_pred <- predict(rf, data=te)$predictions

set.seed(123)
qrf <- ranger::ranger(Strength~., data=tr, num.trees=500,
                      quantreg=TRUE, keep.inbag=TRUE, seed=123)
q <- predict(qrf, data=te, type="quantiles",
             quantiles=c(.025,.975))$predictions
qlo <- as.numeric(q[,1]); qhi <- as.numeric(q[,2])

# Scale predictors using training-set statistics only.
mu <- sapply(xtr, mean); sig <- sapply(xtr, sd); sig[sig==0] <- 1
xtr_s <- scale(xtr, center=mu, scale=sig)
xte_s <- scale(xte, center=mu, scale=sig)
set.seed(123)
bart <- BART::wbart(x.train=as.matrix(xtr_s), y.train=ytr,
                    x.test=as.matrix(xte_s), ntree=50,
                    ndpost=1000, nskip=500, printevery=0)
mean_draws <- bart$yhat.test
if (is.null(dim(mean_draws))) mean_draws <- matrix(mean_draws, nrow=1)
sigma_draws <- as.numeric(bart$sigma)
if (length(sigma_draws)==1) sigma_draws <- rep(sigma_draws,nrow(mean_draws))
if (length(sigma_draws)!=nrow(mean_draws)) stop("Unexpected BART sigma draw dimensions.")
set.seed(123)
pred_draws <- mean_draws
for (i in seq_len(nrow(pred_draws)))
 pred_draws[i,] <- pred_draws[i,] + rnorm(ncol(pred_draws),0,sigma_draws[i])
bart_pred <- colMeans(mean_draws)
blo <- apply(pred_draws,2,quantile,.025)
bhi <- apply(pred_draws,2,quantile,.975)

point <- data.frame(Model=c("Random Forest","BART"),
 RMSE=c(rmse(yte,rf_pred),rmse(yte,bart_pred)),
 MAE=c(mae(yte,rf_pred),mae(yte,bart_pred)),
 R_squared=c(r2(yte,rf_pred),r2(yte,bart_pred)))
interval <- data.frame(Model=c("Quantile Random Forest","BART"),
 Coverage_95=c(mean(yte>=qlo & yte<=qhi),mean(yte>=blo & yte<=bhi)),
 Mean_Width=c(mean(qhi-qlo),mean(bhi-blo)))
metrics <- merge(point,interval,by="Model",all=TRUE)
metrics$High_strength_threshold_MPa <- threshold
write.csv(metrics,"outputs/tables/model_metrics.csv",row.names=FALSE)
pred <- data.frame(Actual=yte,Group=group,RF_Point=rf_pred,
 QRF_Lower_95=qlo,QRF_Upper_95=qhi,BART_Point=bart_pred,
 BART_Lower_95=blo,BART_Upper_95=bhi)
write.csv(pred,"outputs/tables/test_predictions.csv",row.names=FALSE)
write.csv(data.frame(Variable=names(rf$variable.importance),
 Importance=as.numeric(rf$variable.importance)),
 "outputs/tables/rf_variable_importance.csv",row.names=FALSE)
cat("Models fitted. High-strength threshold:",round(threshold,2),"MPa\n")
