# ConcreteWise: BART versus Random Forest for Concrete Strength

## Abstract
Write this after running the analysis. Summarize the objective, data, methods, numerical findings and conclusion.

## 1. Introduction
Explain why predicting concrete compressive strength matters and why uncertainty intervals are useful.

## 2. Data
Describe the UCI dataset (1,030 observations, eight predictors, strength in MPa) and cite Yeh (1998).

## 3. Methods
### 3.1 Exploratory analysis
Insert the saved descriptive summary, correlation matrix and figures.
### 3.2 Train/test split
An 80/20 split with seed 123. The high-strength threshold is the training-set 75th percentile to avoid test-outcome leakage.
### 3.3 Random Forest
Explain bootstrap aggregation and random predictor selection.
### 3.4 Quantile Random Forest
Explain conditional quantiles used for lower and upper prediction limits.
### 3.5 Bayesian Additive Regression Trees
Explain the sum-of-trees model and posterior sampling. Distinguish uncertainty in the fitted mean from predictive uncertainty; the script adds residual noise using posterior sigma draws.
### 3.6 Metrics
Define RMSE, MAE, R-squared, empirical coverage and mean interval width.

## 4. Results
Insert model_metrics.csv and interval_metrics_by_group.csv. Do not claim nominal 95% intervals are calibrated unless empirical coverage supports it.

## 5. Discussion
Compare accuracy, coverage and width. Discuss high-strength subgroup results and potential under-coverage.

## 6. Limitations
One dataset and one random split; results may vary with split and tuning. This is an educational project, not engineering certification.

## 7. Conclusion
Write conclusions based only on generated results.

## Reference
Yeh, I-C. (1998). Modeling of strength of high-performance concrete using artificial neural networks. *Cement and Concrete Research*, 28(12), 1797–1808.
