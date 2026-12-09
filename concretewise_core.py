"""Core statistical workflow for ConcreteWise (Python / PyMC-BART)."""
from __future__ import annotations

import json
import math
import zipfile
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd
from scipy.spatial.distance import cdist
from sklearn.model_selection import train_test_split

FEATURES = [
    "Cement", "BlastFurnaceSlag", "FlyAsh", "Water",
    "Superplasticizer", "CoarseAggregate", "FineAggregate", "Age",
]
TARGET = "Strength"
UCI_URL = "https://archive.ics.uci.edu/static/public/165/concrete+compressive+strength.zip"
MODEL_DIR = Path("models")


def download_concrete_data(cache_dir: str | Path = "data/raw") -> pd.DataFrame:
    """Download and validate the original UCI XLS dataset."""
    cache = Path(cache_dir)
    cache.mkdir(parents=True, exist_ok=True)
    xls_path = cache / "Concrete_Data.xls"
    if not xls_path.exists():
        import requests
        response = requests.get(UCI_URL, timeout=90)
        response.raise_for_status()
        archive_path = cache / "concrete_strength.zip"
        archive_path.write_bytes(response.content)
        with zipfile.ZipFile(archive_path) as zf:
            members = [n for n in zf.namelist() if n.lower().endswith(".xls")]
            if not members:
                raise RuntimeError("The UCI archive did not contain an XLS dataset.")
            xls_path.write_bytes(zf.read(members[0]))
    frame = pd.read_excel(xls_path, engine="xlrd")
    if frame.shape[1] != 9:
        raise ValueError(f"Expected 9 columns in the UCI dataset; found {frame.shape[1]}.")
    frame.columns = FEATURES + [TARGET]
    frame = frame.apply(pd.to_numeric, errors="coerce")
    if frame.isna().any().any() or not np.isfinite(frame.to_numpy()).all():
        raise ValueError("The source dataset contains missing or non-finite values.")
    return frame.drop_duplicates().reset_index(drop=True)


def predictive_interval(draws: np.ndarray, level: float = 0.95) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Return median and equal-tailed predictive bounds along axis 0."""
    if not 0 < level < 1:
        raise ValueError("Prediction interval level must be strictly between 0 and 1.")
    arr = np.asarray(draws, dtype=float)
    if arr.size == 0 or not np.isfinite(arr).all():
        raise ValueError("Predictive draws must be non-empty and finite.")
    if arr.ndim == 1:
        arr = arr[:, None]
    alpha = 1.0 - level
    return np.median(arr, axis=0), np.quantile(arr, alpha / 2, axis=0), np.quantile(arr, 1 - alpha / 2, axis=0)


def conformal_expansion(lower: np.ndarray, upper: np.ndarray, actual: np.ndarray, level: float = 0.95) -> float:
    """Finite-sample split-conformal interval expansion using calibration data only."""
    if not 0 < level < 1:
        raise ValueError("Conformal level must be strictly between 0 and 1.")
    lower, upper, actual = (np.asarray(v, dtype=float) for v in (lower, upper, actual))
    if lower.shape != upper.shape or lower.shape != actual.shape or lower.size == 0:
        raise ValueError("Calibration lower, upper and actual arrays must have the same non-empty shape.")
    if not (np.isfinite(lower).all() and np.isfinite(upper).all() and np.isfinite(actual).all()):
        raise ValueError("Calibration values must all be finite.")
    if np.any(lower > upper):
        raise ValueError("Calibration lower bounds cannot exceed upper bounds.")
    scores = np.sort(np.maximum.reduce([lower - actual, actual - upper, np.zeros_like(actual)]))
    rank = min(len(scores), int(math.ceil((len(scores) + 1) * level)))
    return float(scores[rank - 1])


def screening_category(lower: float, upper: float, target: float) -> tuple[str, str]:
    if lower >= target:
        return "Lower-bound screen met", "The full predictive interval is at or above the selected target. This is a preliminary model screen only."
    if upper >= target:
        return "Borderline / uncertain", "The predictive interval overlaps the selected target. Laboratory testing and engineering review are required."
    return "Target not supported", "The upper predictive bound is below the selected target. Review the mix and verify with laboratory testing."


def validate_mix(values: dict[str, float], metadata: dict[str, Any]) -> list[str]:
    """Validate numeric inputs and flag marginal or joint-domain extrapolation."""
    missing = [name for name in FEATURES if name not in values or values[name] is None]
    if missing:
        return [f"Missing input: {', '.join(missing)}."]
    try:
        x = np.array([float(values[name]) for name in FEATURES], dtype=float)
    except (TypeError, ValueError):
        return ["All eight mix inputs must be numeric values."]
    if not np.isfinite(x).all():
        return ["All inputs must be finite numbers."]
    issues: list[str] = []
    if np.any(x < 0):
        issues.append("Negative ingredient quantities or age are not allowed.")
    if not 1 <= x[-1] <= 365:
        issues.append("Age must be between 1 and 365 days.")
    if issues:
        return issues
    try:
        ranges = metadata["ranges"]
        outside = [name for name, value in zip(FEATURES, x) if value < ranges[name][0] or value > ranges[name][1]]
        center = np.asarray(metadata["joint_center"], dtype=float)
        scale = np.asarray(metadata["joint_scale"], dtype=float)
        training_z = np.asarray(metadata["training_scaled"], dtype=float)
        cutoff = float(metadata["joint_cutoff"])
    except (KeyError, TypeError, ValueError) as exc:
        raise ValueError("Model domain metadata is incomplete or invalid.") from exc
    if center.shape != (len(FEATURES),) or scale.shape != (len(FEATURES),):
        raise ValueError("Model domain metadata has an invalid feature dimension.")
    if training_z.ndim != 2 or training_z.shape[1] != len(FEATURES) or training_z.shape[0] == 0:
        raise ValueError("Model training-domain reference is empty or has an invalid shape.")
    if not np.isfinite(center).all() or not np.isfinite(scale).all() or not np.isfinite(training_z).all() or not np.isfinite(cutoff):
        raise ValueError("Model domain metadata contains non-finite values.")
    if outside:
        issues.append("Outside the observed UCI training range: " + ", ".join(outside) + ". No extrapolation is performed.")
    z = (x - center) / np.where(scale == 0, 1, scale)
    nearest = float(cdist(z[None, :], training_z).min())
    if nearest > cutoff:
        issues.append("This combination is unusual relative to the training mixes (joint-domain warning).")
    return issues


def _build_model(x_train: np.ndarray, y_train: np.ndarray, trees: int = 200):
    import pymc as pm
    import pymc_bart as pmb
    with pm.Model() as model:
        x_data = pm.Data("X", np.asarray(x_train, dtype=float))
        mu = pmb.BART("mu", X=x_data, Y=np.asarray(y_train, dtype=float), m=trees)
        sigma = pm.HalfNormal("sigma", sigma=10.0)
        pm.Normal("y_obs", mu=mu, sigma=sigma, observed=np.asarray(y_train, dtype=float), shape=mu.shape)
    return model, x_data


def _function_draws(model, x_data, idata, x_new: np.ndarray, seed: int = 2027) -> np.ndarray:
    """Draw f(x) from the fitted BART posterior at new covariates."""
    import pymc as pm
    with model:
        x_data.set_value(np.asarray(x_new, dtype=float))
        pred = pm.sample_posterior_predictive(idata, var_names=["mu"], predictions=True, random_seed=seed, progressbar=False)
    group = pred.predictions if hasattr(pred, "predictions") else pred
    values = np.asarray(group["mu"].values)
    return values.reshape(-1, values.shape[-1])


def posterior_predictive_draws(model, x_data, idata, x_new: np.ndarray, seed: int = 2027) -> np.ndarray:
    """Future-observation draws = BART function draws + posterior sigma noise."""
    f_draws = _function_draws(model, x_data, idata, x_new, seed)
    sigma = np.asarray(idata.posterior["sigma"].values).reshape(-1)
    if len(sigma) != f_draws.shape[0]:
        raise RuntimeError("Posterior sigma and BART function draws are not aligned.")
    return f_draws + np.random.default_rng(seed).normal(0.0, sigma[:, None], size=f_draws.shape)


def train_and_save(output_dir: str | Path = MODEL_DIR, trees: int = 200, tune: int = 5000, draws: int = 2000, chains: int = 2) -> dict[str, Any]:
    """Train BART, conformal-calibrate on a separate split, and evaluate untouched test data."""
    import pymc as pm
    import pymc_bart as pmb
    out = Path(output_dir)
    out.mkdir(parents=True, exist_ok=True)
    data = download_concrete_data()
    x, y = data[FEATURES].to_numpy(dtype=float), data[TARGET].to_numpy(dtype=float)
    x_train, x_hold, y_train, y_hold = train_test_split(x, y, test_size=0.40, random_state=2026)
    x_cal, x_test, y_cal, y_test = train_test_split(x_hold, y_hold, test_size=0.50, random_state=2027)
    model, x_data = _build_model(x_train, y_train, trees=trees)
    with model:
        idata = pm.sample(draws=draws, tune=tune, chains=chains, cores=1, random_seed=2026, target_accept=0.90, progressbar=True, compute_convergence_checks=True)
    cal_draws = posterior_predictive_draws(model, x_data, idata, x_cal, seed=2028)
    _, cal_lo, cal_hi = predictive_interval(cal_draws)
    q = conformal_expansion(cal_lo, cal_hi, y_cal, level=0.95)
    test_draws = posterior_predictive_draws(model, x_data, idata, x_test, seed=2029)
    point, test_lo, test_hi = predictive_interval(test_draws)
    test_lo, test_hi = test_lo - q, test_hi + q
    covered = (y_test >= test_lo) & (y_test <= test_hi)
    denom = float(np.sum((y_test - np.mean(y_test)) ** 2))
    metrics = {
        "n_total": int(len(data)), "n_train": int(len(y_train)), "n_calibration": int(len(y_cal)), "n_test": int(len(y_test)),
        "rmse_mpa": float(np.sqrt(np.mean((y_test - point) ** 2))),
        "mae_mpa": float(np.mean(np.abs(y_test - point))),
        "r2": float(1 - np.sum((y_test - point) ** 2) / denom) if denom else None,
        "coverage_95": float(np.mean(covered)), "mean_interval_width_mpa": float(np.mean(test_hi - test_lo)),
        "calibration_expansion_mpa": float(q), "trees": int(trees), "tune": int(tune), "draws": int(draws),
        "calibration_method": "Independent split-conformal expansion", "test_split_untouched_until_final_evaluation": True,
    }
    pd.DataFrame({"actual_mpa": y_test, "predicted_mpa": point, "lower_95_mpa": test_lo, "upper_95_mpa": test_hi, "covered": covered}).to_csv(out / "test_predictions.csv", index=False)
    try:
        vi, vi_labels = pmb.get_variable_inclusion(idata, x_train, model=model, labels=FEATURES)
        pd.DataFrame({"feature": list(vi_labels), "relative_inclusion": np.asarray(vi).reshape(-1)}).to_csv(out / "variable_importance.csv", index=False)
    except Exception:
        pass
    idata.to_netcdf(out / "pymc_bart_posterior.nc")
    train_frame = pd.DataFrame(x_train, columns=FEATURES)
    train_frame[TARGET] = y_train
    train_frame.to_csv(out / "training_data.csv", index=False)
    center, scale = x_train.mean(axis=0), x_train.std(axis=0, ddof=1)
    scale[scale == 0] = 1.0
    z_train = (x_train - center) / scale
    nn = cdist(z_train, z_train)
    np.fill_diagonal(nn, np.inf)
    cutoff = float(np.quantile(nn.min(axis=1), 0.99))
    metadata = {
        "metrics": metrics, "conformal_q": q,
        "ranges": {name: [float(data[name].min()), float(data[name].max())] for name in FEATURES},
        "joint_center": center.tolist(), "joint_scale": scale.tolist(), "training_scaled": z_train.tolist(), "joint_cutoff": cutoff,
        "feature_names": FEATURES, "target_name": TARGET, "dataset": "UCI Concrete Compressive Strength (Yeh, 1998)",
    }
    (out / "model_metadata.json").write_text(json.dumps(metadata, indent=2), encoding="utf-8")
    return metadata


def load_artifacts(model_dir: str | Path = MODEL_DIR):
    path = Path(model_dir)
    required = [path / "pymc_bart_posterior.nc", path / "training_data.csv", path / "model_metadata.json"]
    if not all(p.exists() for p in required):
        return None
    train = pd.read_csv(required[1])
    metadata = json.loads(required[2].read_text(encoding="utf-8"))
    import arviz as az
    idata = az.from_netcdf(required[0])
    model, x_data = _build_model(train[FEATURES].to_numpy(), train[TARGET].to_numpy(), trees=int(metadata["metrics"]["trees"]))
    return {"model": model, "x_data": x_data, "idata": idata, "metadata": metadata}


def predict_mix(artifacts: dict[str, Any], values: dict[str, float], level: float = 0.95) -> dict[str, Any]:
    if not 0 < level < 1:
        raise ValueError("Prediction interval level must be strictly between 0 and 1.")
    try:
        target = float(values.get("target_strength"))
    except (TypeError, ValueError):
        raise ValueError("Target strength must be a finite positive MPa value.") from None
    if not np.isfinite(target) or target <= 0:
        raise ValueError("Target strength must be a finite positive MPa value.")
    issues = validate_mix(values, artifacts["metadata"])
    hard_errors = [msg for msg in issues if "joint-domain warning" not in msg]
    if hard_errors:
        raise ValueError(" ".join(hard_errors))
    x_new = np.array([[float(values[name]) for name in FEATURES]], dtype=float)
    draws = posterior_predictive_draws(artifacts["model"], artifacts["x_data"], artifacts["idata"], x_new, seed=int(np.random.SeedSequence().generate_state(1)[0]))[:, 0]
    point, lower, upper = predictive_interval(draws, level=level)
    q = float(artifacts["metadata"]["conformal_q"])
    lower, upper = float(lower[0] - q), float(upper[0] + q)
    estimate = float(point[0])
    category, explanation = screening_category(lower, upper, target)
    return {"prediction": estimate, "lower": lower, "upper": upper, "width": upper - lower, "draws": draws, "category": category, "explanation": explanation, "issues": issues, "level": level}
