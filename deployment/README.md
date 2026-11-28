# Streamlit deployment guide

ConcreteWise is a Python-only Streamlit application.

## Deploy with Streamlit Community Cloud

1. Open [Streamlit Community Cloud](https://share.streamlit.io/).
2. Sign in using the GitHub account that can access this repository.
3. Choose **Create app** and select `udesinggirase887-usg/ConcreteWise`.
4. Select the `main` branch and set the main file path to `streamlit_app.py`.
5. Deploy using Python 3.11 as specified by `runtime.txt`.
6. Review the build logs. Resolve dependency or memory errors before sharing the app URL.

## Model artifact requirement

The repository intentionally does not contain a fitted BART posterior. The dashboard can start without it, but prediction is disabled until a genuine model has been trained and the required files are made available in the app's `models/` directory:

- `pymc_bart_posterior.nc`
- `training_data.csv`
- `model_metadata.json`

Training is computationally intensive (200 trees, 5,000 tuning iterations, 2,000 posterior draws, two chains). Train and validate the model in an environment with sufficient CPU/RAM, then manage the resulting artifacts securely. Do not commit large model files or private project data to Git by default.

## Before sharing a public app

- Confirm that model artifacts load successfully.
- Run the full Python test suite.
- Verify predictions using known, non-sensitive sample mixes.
- Check app memory and startup time on the chosen hosting tier.
- Do not collect confidential mix designs or batch records without access control, secure storage and a retention policy.

A hosted demonstration is not construction-site validation, structural certification, IS-code compliance, or batch acceptance.
