# ConcreteWise — AI Concrete Strength Prediction & Safety Assistant

ConcreteWise is a research prototype that turns a Bayesian Additive Regression Trees (BART) model into a simple concrete-mix screening application. A user enters eight mix variables, chooses a target strength, and receives a posterior-predictive estimate, a 95% predictive interval, a preliminary screening category and a PDF summary.

> **Important:** This is not structural engineering approval, concrete acceptance, IS-code compliance or certification. It is not validated for construction-site use. Laboratory testing and qualified engineering judgement remain essential.

## What is in this repository

- **Shiny application** in `app/`: Home, Mix Calculator, Prediction Results, Model Explanation, Research and Validation, Prediction History, Lab Validation and About.
- **Input and decision modules** in `R/`: validation, model loading, posterior prediction, screening logic and PDF report generation.
- **Training pipeline** in `scripts/train_bart_model.R`: downloads the UCI data, removes exact duplicate rows, creates independent training/calibration/test partitions, trains BART and calibrates predictive intervals.
- **Tests** in `tests/testthat/` and a GitHub Actions workflow in `.github/workflows/`.
- **Deployment notes** in `deployment/README.md`.

## Dataset

Source: UCI Concrete Compressive Strength dataset, originally described by Yeh (1998). The source dataset contains 1,030 observations and eight inputs:

1. Cement (kg/m³)
2. Blast furnace slag (kg/m³)
3. Fly ash (kg/m³)
4. Water (kg/m³)
5. Superplasticizer (kg/m³)
6. Coarse aggregate (kg/m³)
7. Fine aggregate (kg/m³)
8. Age (days)

Response: compressive strength (MPa).

The training script counts exact duplicate rows and removes them programmatically. It also stores observed univariate ranges and a nearest-neighbour reference distribution to warn about extrapolation and unusual ingredient combinations. It writes the observed original, duplicate and unique counts to the evaluation output; it does not assume a count without checking the downloaded file.

Reference: Yeh, I-C. (1998). Modeling of strength of high-performance concrete using artificial neural networks. *Cement and Concrete Research*, 28(12), 1797–1808. [UCI dataset](https://archive.ics.uci.edu/dataset/165/concrete+compressive+strength).

## Statistical methodology

The primary model is standard continuous-outcome BART using `BART::wbart`:

- 200 regression trees
- 5,000 MCMC burn-in sweeps
- 2,000 retained posterior draws

For a new mix, the app obtains posterior draws of the regression function from the fitted tree ensemble and adds residual noise using the corresponding posterior draws of sigma. Quantiles of these simulated future-observation draws form the base predictive interval. This is distinct from a credible interval for the conditional mean function.

### Independent split-conformal interval adjustment

The dataset is split once with a fixed seed into 60% model training, 20% calibration and 20% final test data. The calibration set is used to calculate a conformal expansion score for the BART predictive interval. The final test set is not used to fit BART or select the calibration adjustment.

The final test output reports RMSE, MAE, R², empirical 95% coverage, mean interval width, interval score and coverage by predicted-strength groups. Conformal calibration targets marginal coverage under exchangeability; it does **not** guarantee 95% coverage in every subgroup or in future construction settings.

DART and heteroscedastic BART are not silently substituted for the research model. They remain candidate research extensions and must be compared using an independent evaluation before adoption. The current application does not claim that these alternatives have been fitted or validated.

## Preliminary screening logic

- **Lower bound at or above target:** preliminary model-based screening condition met.
- **Interval overlaps target:** borderline / uncertain; laboratory testing required.
- **Upper bound below target:** target not supported by this model prediction; review the mix with a qualified engineer and test in a laboratory.

These are screening descriptions only. The app never automatically approves a batch or recommends a specific ingredient adjustment.

## Run locally

Requirements: R 4.3+ and an internet connection for first-time package and dataset downloads.

From the repository root in RStudio:

```r
source("R/00_setup.R")
source("scripts/train_bart_model.R")
shiny::runApp("app")
```

The full BART configuration can take time to train. It creates:

- `models/bart_concrete_model.rds` — fitted BART object, predictor domain, conformal adjustment and metadata.
- `outputs/tables/model_metrics.csv` — held-out test performance.
- `outputs/tables/model_coverage_by_strength.csv` — held-out coverage by predicted-strength group.
- `outputs/tables/model_test_predictions.csv` — test predictions and intervals.
- `outputs/tables/bart_variable_inclusion.csv` — BART tree-variable inclusion summaries.
- `data/concrete_strength_clean.csv` — cleaned dataset.

Local model/data artefacts, prediction history and laboratory comparison records are ignored by Git. Review any artifact and its size before deliberately adding it to a deployment bundle.

## Train the BART model from GitHub (optional)\n\nThe repository also includes a manual GitHub Actions workflow. Open **Actions → Train BART model → Run workflow**, confirm the training run, and wait for it to finish. It uploads the fitted model and held-out evaluation CSVs as a temporary workflow artifact. Download that artifact and place `bart_concrete_model.rds` in `models/` before running the app locally. The artifact expires after 14 days. The workflow has not been started automatically.\n\n## Testing\n
Run unit tests from the repository root:

```r
install.packages("testthat")
testthat::test_dir("tests/testthat")
```

GitHub Actions runs the same unit tests on pushes and pull requests. Tests cover input validation, univariate and joint-domain warnings, a small fitted BART prediction, predictive-interval and conformal calculations, screening categories, laboratory comparison records, PDF generation and Shiny UI/server loading. They do not replace a full production-configuration training run or a live hosted-app test.

## Prediction interval explained

A point prediction is one central estimate. A predictive interval communicates uncertainty about a future observation. For example, a hypothetical estimate of 40 MPa with a predictive interval of 33–47 MPa does not guarantee that a particular batch will achieve 40 MPa or fall within that range.

The original research poster's approximate performance figures are not hard-coded into the app. Only metrics calculated by the current training pipeline on its held-out test data are displayed.

## Current limitations and future work

- No locally produced concrete mixes have been used for validation.
- Historical UCI test coverage may be below the nominal 95%, particularly for stronger predicted mixes.
- Split-conformal adjustment targets marginal coverage; subgroup undercoverage remains possible.
- DART and heteroscedastic variance modelling need separate experiments and honest test evaluation.
- The application has not been certified, deployed publicly or validated for production use. The Lab Validation page records mix/batch ID, material source, all entered mix quantities, testing age and actual strength alongside the saved prediction; records remain local and do not retrain the model. Lab Validation records predicted-versus-actual results locally but does not feed them into model training or recalibration.
- Prediction history is stored locally in a CSV file; production hosting needs an explicit data-retention and access-control policy.

## Deployment

See [deployment/README.md](deployment/README.md). The repository includes deployment guidance only; no public deployment has been completed.

## License

MIT. See [LICENSE](LICENSE).
