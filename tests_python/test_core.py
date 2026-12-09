import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np

from concretewise_core import conformal_expansion, predictive_interval, screening_category


def test_predictive_interval_ordering():
    draws = np.array([[1.0, 10.0], [2.0, 20.0], [3.0, 30.0], [4.0, 40.0]])
    point, lower, upper = predictive_interval(draws, level=0.95)
    assert np.all(lower <= point)
    assert np.all(point <= upper)


def test_conformal_expansion_nonnegative():
    q = conformal_expansion(
        np.array([1.0, 2.0, 3.0, 4.0]),
        np.array([5.0, 6.0, 7.0, 8.0]),
        np.array([0.0, 4.0, 9.0, 6.0]),
        level=0.75,
    )
    assert q >= 0


def test_screening_categories():
    assert screening_category(30, 40, 30)[0] == "Lower-bound screen met"
    assert screening_category(25, 35, 30)[0] == "Borderline / uncertain"
    assert screening_category(10, 20, 30)[0] == "Target not supported"



def test_predictive_interval_rejects_invalid_level():
    import pytest
    with pytest.raises(ValueError):
        predictive_interval(np.array([1.0, 2.0]), level=1.0)


def test_predictive_interval_rejects_nonfinite_draws():
    import pytest
    with pytest.raises(ValueError):
        predictive_interval(np.array([1.0, np.nan]))


def test_conformal_rejects_mismatched_calibration_arrays():
    import pytest
    with pytest.raises(ValueError):
        conformal_expansion(np.array([1.0, 2.0]), np.array([3.0]), np.array([2.0, 3.0]))


def test_conformal_rejects_inverted_bounds():
    import pytest
    with pytest.raises(ValueError):
        conformal_expansion(np.array([4.0]), np.array([3.0]), np.array([3.5]))



def _domain_metadata():
    from concretewise_core import FEATURES
    center = np.zeros(len(FEATURES))
    return {
        "ranges": {name: [0.0, 2000.0] for name in FEATURES},
        "joint_center": center.tolist(),
        "joint_scale": np.ones(len(FEATURES)).tolist(),
        "training_scaled": [center.tolist()],
        "joint_cutoff": 100.0,
    }


def test_validate_mix_rejects_non_numeric_inputs():
    import pytest
    from concretewise_core import FEATURES, validate_mix
    values = {name: 1.0 for name in FEATURES}
    values["Cement"] = "not-a-number"
    assert "must be numeric" in validate_mix(values, _domain_metadata())[0]


def test_validate_mix_reports_missing_inputs():
    from concretewise_core import FEATURES, validate_mix
    values = {name: 1.0 for name in FEATURES[:-1]}
    assert "Missing input" in validate_mix(values, _domain_metadata())[0]


def test_validate_mix_rejects_invalid_domain_metadata():
    import pytest
    from concretewise_core import FEATURES, validate_mix
    values = {name: 1.0 for name in FEATURES}
    metadata = _domain_metadata()
    metadata["training_scaled"] = []
    with pytest.raises(ValueError, match="training-domain"):
        validate_mix(values, metadata)
