# Evaluate interval coverage and width by test subgroup
source("R/00_setup.R")
f <- "outputs/tables/test_predictions.csv"
if (!file.exists(f)) stop("Run 03_train_evaluate.R first.")
d <- read.csv(f)
groups <- split(d,d$Group)
out <- do.call(rbind,lapply(names(groups),function(g) {
 z <- groups[[g]]
 data.frame(Model=c("Quantile Random Forest","BART"),Group=g,N=nrow(z),
 Coverage_95=c(mean(z$Actual>=z$QRF_Lower_95 & z$Actual<=z$QRF_Upper_95),
               mean(z$Actual>=z$BART_Lower_95 & z$Actual<=z$BART_Upper_95)),
 Mean_Width=c(mean(z$QRF_Upper_95-z$QRF_Lower_95),
              mean(z$BART_Upper_95-z$BART_Lower_95)))
}))
write.csv(out,"outputs/tables/interval_metrics_by_group.csv",row.names=FALSE)
long <- rbind(
 data.frame(Actual=d$Actual,Model="Quantile RF",Lower=d$QRF_Lower_95,Upper=d$QRF_Upper_95),
 data.frame(Actual=d$Actual,Model="BART",Lower=d$BART_Lower_95,Upper=d$BART_Upper_95))
long$Covered <- long$Actual>=long$Lower & long$Actual<=long$Upper
p <- ggplot2::ggplot(long,ggplot2::aes(Actual,(Lower+Upper)/2,colour=Covered)) +
 ggplot2::geom_errorbar(ggplot2::aes(ymin=Lower,ymax=Upper),alpha=.35) +
 ggplot2::geom_point(alpha=.6) +
 ggplot2::geom_abline(slope=1,intercept=0,linetype="dashed") +
 ggplot2::facet_wrap(~Model) +
 ggplot2::labs(title="95% prediction interval diagnostics",
 x="Observed strength (MPa)",y="Interval midpoint (MPa)") +
 ggplot2::theme_minimal()
ggplot2::ggsave("outputs/figures/prediction_interval_diagnostics.png",p,width=10,height=6)
cat("Subgroup interval analysis complete.\n")
