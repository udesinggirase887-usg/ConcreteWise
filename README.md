# ConcreteWise — Bayesian Concrete Strength Prediction & Safety Assistant

ConcreteWise is an academic research prototype for uncertainty-aware prediction of concrete compressive strength. This repository is **Python-only**: the application is built with Streamlit and the modelling workflow uses genuine Bayesian Additive Regression Trees (BART) through PyMC-BART. No R or Shiny code is part of this repository.

> **Safety boundary:** ConcreteWise is a preliminary research screening assistant. It is not structural design software, IS-code compliance checking, concrete acceptance, certification, or a guarantee of achieved strength. Laboratory testing and qualified civil/structural engineering judgement remain essential.

## Application

- Entry point: `streamlit_app.py`
- Core modelling and validation: `concretewise_core.py`
- Python dependencies: `requirements.txt`
- Automated tests: `tests_python/`

Run locally:

```bash
python -m pip install -r requirements.txt
streamlit run streamlit_app.py
```

A public hosted URL has **not** been created yet. Deployment requires the repository owner's authorization in a hosting account.

## Features currently present in the dashboard

- Eight concrete mix inputs: cement, blast-furnace slag, fly ash, water, superplasticizer, coarse aggregate, fine aggregate and age
- Target-strength presets from 20 to 50 MPa
- Input validation against observed training ranges and unusual joint combinations
- Posterior predictive estimate and 95% interval
- Preliminary target-screening categories
- BART variable-inclusion chart when the diagnostic artifact is available
- Downloadable PDF prediction summary
- Explicit model-training action; no automatic expensive training on app startup
- Model and held-out evaluation status page

## Dataset and model

Dataset: [UCI Concrete Compressive Strength](https://archive.ics.uci.edu/dataset/165/concrete+compressive+strength), originally described by Yeh (1998). The response is compressive strength in MPa and the eight predictors are mix ingredients and concrete age.

The configured PyMC-BART training workflow uses:
- 200 regression trees
- 5,000 tuning iterations
- 2,000 posterior draws
- Two chains and one CPU core
- 60% training / 20% calibration / 20% final-test partition
- Independent split-conformal expansion of predictive intervals

Posterior predictive draws combine BART function draws with posterior residual-scale noise. The calibration partition is used only for conformal interval expansion; the final test partition is held out until final evaluation. RMSE, MAE, R², empirical coverage and mean interval width are calculated from the test partition, not hard-coded.

Training may take substantial time and CPU/RAM. It is not automatically started when the dashboard opens. Predictions remain unavailable until genuine model artifacts have been trained and saved.

## Model artifacts

Training writes artifacts under `models/`:
- `pymc_bart_posterior.nc`
- `training_data.csv`
- `model_metadata.json`
- `variable_importance.csv` when supported by the installed PyMC-BART diagnostic
- `test_predictions.csv`

Raw data and fitted model artifacts are excluded from Git. Manage them as deployment artifacts rather than committing them blindly.

## Tests

Run:

```bash
pytest -q tests_python
```

GitHub Actions runs the lightweight Python core tests on pushes and pull requests. These tests cover predictive interval ordering, conformal expansion and screening categories. They do not replace a full BART training run, convergence diagnostics, or live hosted-app validation.

## Limitations and research integrity

- No local concrete laboratory or construction-site dataset has yet been used for validation.
- Split-conformal calibration targets marginal coverage under exchangeability; it does not guarantee coverage for every strength subgroup or future construction environment.
- BART does not extrapolate reliably outside its training domain. The app warns about out-of-range inputs and unusual joint combinations; it does not silently clip values.
- DART and heteroscedastic BART are future research extensions, not implemented features.
- The app is not certified and must not approve a concrete batch or replace standard specimen testing.

## Repository structure

```text
streamlit_app.py          # Streamlit dashboard
concretewise_core.py      # PyMC-BART training, prediction and calibration
requirements.txt          # Python dependencies
tests_python/             # Python tests
.github/workflows/        # Python CI
deployment/               # Streamlit deployment guide
```

## Reference

Yeh, I-C. (1998). Modeling of strength of high-performance concrete using artificial neural networks. *Cement and Concrete Research*, 28(12), 1797–1808. Dataset hosted by the UCI Machine Learning Repository.

## License

MIT. See [LICENSE](LICENSE).
