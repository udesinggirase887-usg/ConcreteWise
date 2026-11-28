# Exploratory analysis
source("R/00_setup.R")
if (!file.exists("data/concrete_strength.csv")) stop("Run 01_download_data.R first.")
d <- read.csv("data/concrete_strength.csv")
summary <- data.frame(Variable=names(d),
 Mean=sapply(d, mean), SD=sapply(d, sd), Min=sapply(d, min),
 Median=sapply(d, median), Max=sapply(d, max))
write.csv(summary, "outputs/tables/eda_summary.csv", row.names=FALSE)
write.csv(cor(d), "outputs/tables/correlation_matrix.csv")
p1 <- ggplot2::ggplot(d, ggplot2::aes(Strength)) +
 ggplot2::geom_histogram(bins=30, colour="white") +
 ggplot2::labs(title="Concrete strength distribution", x="Strength (MPa)", y="Frequency") +
 ggplot2::theme_minimal()
ggplot2::ggsave("outputs/figures/strength_distribution.png", p1, width=8, height=5)
p2 <- ggplot2::ggplot(d, ggplot2::aes(Age, Strength)) +
 ggplot2::geom_point(alpha=.55) + ggplot2::geom_smooth(method="loess") +
 ggplot2::labs(title="Strength versus curing age", x="Age (days)", y="Strength (MPa)") +
 ggplot2::theme_minimal()
ggplot2::ggsave("outputs/figures/strength_vs_age.png", p2, width=8, height=5)
cat("EDA outputs saved.\n")
