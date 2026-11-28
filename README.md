# ConcreteWise — Bayesian Concrete Strength Prediction & Safety Assistant

ConcreteWise is an academic research prototype for uncertainty-aware prediction of concrete compressive strength. The primary user interface is now a **Python + Streamlit dashboard**, backed by a genuine **PyMC-BART** model. The earlier R/Shiny implementation is retained in the repository as a research/legacy reference; it is no longer the primary application.

> **Safety boundary:** ConcreteWise is a preliminary research screening assistant. It is not structural design software, IS-code compliance checking, concrete acceptance, certification, or a guarantee of achieved strength. Laboratory testing and qualified civil/structural engineering judgement remain essential.

## Open the application

The Streamlit application entry point is `streamlit_app.py`. The repository is prepared for Streamlit Community Cloud deployment, but **a public hosted URL has not yet been created** because deployment requires authorization in the repository owner's Streamlit Cloud account.

To run locally, install the packages in `requirements.txt` and launch:

```bash
streamlit run streamlit_app.py
```

The app includes:
- Eight concrete mix inputs (kg/m³) and age (days)
- Target-strength presets (20–50 MPa)
- Input-range and unusual-combination warnings
- Posterior predictive point estimate and 90/95/99% interval display
- Preliminary target-screening categories
- BART variable-inclusion display when the diagnostic is available
- Downloadable PDF prediction summary
- Model status and held-out evaluation page

## Model and data

Dataset: [UCI Concrete Compressive Strength](https://archive.ics.uci.edu/dataset/165/concrete+compressive+strength), originally described by Yeh (1998). It contains eight predictors: cement, blast-furnace slag, fly ash, water, superplasticizer, coarse aggregate, fine aggregate and age. The response is compressive strength in MPa.

The Python implementation uses PyMC-BART:
- 200 regression trees
- 5,000 tuning/burn-in iterations
- 2,000 posterior draws
- Two chains, one CPU core (to limit concurrent memory pressure)
- 60% training / 20% calibration / 20% final-test partition
- Independent split-conformal expansion of the predictive interval

The posterior predictive interval includes residual-scale uncertainty: posterior draws of the BART regression function are combined with draws of the residual standard deviation. This is a predictive interval for a future observation, not merely a credible interval for the conditional mean.

The calibration partition is used only to calculate the interval expansion. The final test partition is kept separate until final evaluation. RMSE, MAE, R², empirical coverage and mean interval width are calculated from that test partition and saved as artifacts. No performance values are pre-filled or invented.

## Training the model

The dashboard does not automatically launch a large BART training job when it opens. If no trained artifacts are present, the **Model & validation** page explains this and provides a deliberate training action. Full training may take substantial time and CPU/RAM. The model is not considered ready for predictions until training and artifact saving complete successfully.

Training creates local artifacts under `models/`:
- `pymc_bart_posterior.nc`
- `training_data.csv`
- `model_metadata.json`
- `variable_importance.csv` (when the PyMC-BART diagnostic is available)
- `test_predictions.csv`

These fitted artifacts and source data are excluded from Git by default. They must be managed as deployment artifacts rather than committed blindly.

## Python stack

- Python 3.11
- Streamlit
- PyMC and PyMC-BART
- ArviZ, NumPy, pandas, SciPy, scikit-learn
- ReportLab for PDF output
- pytest for lightweight automated tests

Install dependencies with:

```bash
python -m pip install -r requirements.txt
```

## Tests

Run the lightweight core tests with:

```bash
pytest -q tests_python
```

GitHub Actions runs these tests on pushes and pull requests. The automated tests cover interval calculations, conformal expansion and screening categories. They do not replace a full BART training run, numerical convergence review, or live hosted-app validation.

## Research limitations

- No local concrete laboratory or construction-site dataset has been used for validation.
- Split-conformal calibration targets marginal coverage under exchangeability; it does not guarantee coverage for every strength subgroup or future construction environment.
- BART does not extrapolate reliably outside the training domain. The app warns about out-of-range inputs and unusual joint combinations; it does not silently clip values.
- DART and heteroscedastic BART remain possible future research extensions and are not claimed to be implemented.
- The app is not certified and must not be used to approve a concrete batch or replace standard specimen testing.

## Repository structure

```text
streamlit_app.py          # Primary Python dashboard
concretewise_core.py      # PyMC-BART training, prediction, calibration and validation
requirements.txt          # Python dependencies
tests_python/             # Python tests
.github/workflows/        # GitHub Actions checks
R/, app/, scripts/        # Earlier R/Shiny research implementation retained for reference
```

## Reference

Yeh, I-C. (1998). Modeling of strength of high-performance concrete using artificial neural networks. *Cement and Concrete Research*, 28(12), 1797–1808. Dataset hosted by the UCI Machine Learning Repository.

## License

MIT. See [LICENSE](LICENSE).
