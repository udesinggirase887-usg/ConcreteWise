# Deployment notes

## Local run (recommended first)
1. Install R (4.3 or newer) and RStudio.
2. From the repository root run `source("R/00_setup.R")`.
3. Run `source("scripts/train_bart_model.R")`. The full research configuration uses 200 trees, 5,000 burn-in sweeps and 2,000 retained posterior draws; training can take time.
4. Confirm that `models/bart_concrete_model.rds` exists and inspect the generated metrics under `outputs/tables/`.
5. Run `shiny::runApp("app")`.

## shinyapps.io demonstration
1. Create and verify the trained model locally before deployment.
2. Install `rsconnect` from CRAN.
3. Configure the account token locally with `rsconnect::setAccountInfo()`; never commit the token or account secret.
4. Include the trained model artifact in the deployment bundle only after reviewing its size and licensing. The repository ignores local model artifacts by default.
5. From the repository root, deploy with `rsconnect::deployApp("app")` after copying required R helpers and the model artifact into the app bundle or configuring the app's root directory appropriately. Test the deployed URL with a non-sensitive sample input.

A deployment is not complete until the hosted application is opened and tested. No hosted deployment is configured by this repository yet.

## Runtime and data notes
- The app expects the working directory to be the repository root.
- Model training and deployment are separate operations.
- The UCI source data are downloaded by the training script; no private dataset or credential is required.
- The app stores prediction history locally in `data/prediction_history.csv`. Review retention and access controls before any shared/public deployment.
