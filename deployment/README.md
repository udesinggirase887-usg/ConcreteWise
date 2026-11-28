# Deployment notes

## Run locally first
1. Install R 4.3+ and RStudio.
2. From the repository root run `source("R/00_setup.R")`.
3. Run `source("scripts/train_bart_model.R")`. The full research configuration uses 200 trees, 5,000 burn-in sweeps and 2,000 retained posterior draws; training can take time.
4. Confirm that `models/bart_concrete_model.rds` exists. Review `outputs/tables/model_metrics.csv` and `outputs/tables/model_coverage_by_strength.csv`.
5. Start the app with `shiny::runApp("app")`.

## Prepare a self-contained shinyapps.io bundle
The app reads helper functions and the trained model from the application root. The repository keeps fitted models out of Git, so prepare a local deployment bundle after training:

```r
dir.create("app/R", recursive=TRUE, showWarnings=FALSE)
file.copy("R", "app", recursive=TRUE)
dir.create("app/models", recursive=TRUE, showWarnings=FALSE)
file.copy("models/bart_concrete_model.rds", "app/models", overwrite=TRUE)
```

Then install `rsconnect`, configure your account token locally with `rsconnect::setAccountInfo()` (never commit the token), and deploy:

```r
rsconnect::deployApp("app")
```

Open the hosted URL and test it with non-sensitive sample inputs. This repository contains deployment instructions only; no hosted deployment is currently configured or completed.

## Production cautions
- Review the model artifact size and the hosting provider's memory/time limits before deployment.
- The app stores prediction history and laboratory comparisons as local CSV files. Ephemeral hosting filesystems may not persist these records; use an appropriately secured database and retention policy before real users rely on history.
- Do not expose mix/batch records publicly. Configure access control before collecting real project data.
- A hosted demonstration is not construction-site validation or engineering certification.
