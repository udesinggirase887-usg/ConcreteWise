from __future__ import annotations

import io
import json
from datetime import datetime
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import streamlit as st
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas

from concretewise_core import FEATURES, load_artifacts, predict_mix, train_and_save

st.set_page_config(page_title="ConcreteWise | BART Safety Assistant", page_icon="🏗️", layout="wide")

st.markdown("""
<style>
@import url('https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Manrope:wght@500;600;700;800&display=swap');
html, body, [class*="css"] { font-family: 'DM Sans', sans-serif; }
[data-testid="stAppViewContainer"] { background: #f5f7fb; }
[data-testid="stHeader"] { background: rgba(245,247,251,.88); }
.hero { padding: 1.5rem 1.8rem; border-radius: 22px; background: linear-gradient(120deg,#102b46,#1d5b72); color: white; margin-bottom: 1rem; }
.hero h1 { font-family: Manrope,sans-serif; font-size: 2.35rem; margin: 0; color: white; }
.hero p { color: #d7e8f0; margin: .45rem 0 0; }
.metric-card { background: white; border: 1px solid #e3e9f0; border-radius: 16px; padding: 1rem 1.1rem; }
.metric-label { color: #657487; font-size: .82rem; }
.metric-value { color: #122b43; font-size: 1.65rem; font-weight: 800; }
.small-muted { color: #68798a; font-size: .88rem; }
.warning-note { padding: .9rem 1rem; background: #fff7e8; border-left: 4px solid #d69a2d; border-radius: 8px; }
</style>
""", unsafe_allow_html=True)

MODEL_DIR = Path("models")
st.markdown("""
<div class="hero">
  <h1>ConcreteWise</h1>
  <p>Bayesian concrete-strength prediction · 95% predictive uncertainty · preliminary mix screening</p>
</div>
""", unsafe_allow_html=True)

with st.sidebar:
    st.markdown("### 🏗️ ConcreteWise")
    page = st.radio("Workspace", ["Mix calculator", "Model & validation", "Prediction history", "Lab validation", "About"], label_visibility="collapsed")
    st.divider()
    st.caption("Research prototype · UCI concrete-strength data")
    st.caption("Not a structural design or batch-acceptance tool.")

@st.cache_resource(show_spinner=False)
def get_artifacts():
    return load_artifacts(MODEL_DIR)

artifacts = get_artifacts()

if page == "Mix calculator":
    st.subheader("Concrete mix calculator")
    st.write("Enter the mix quantities and target strength. All ingredient quantities are in kg/m³.")
    if artifacts is None:
        st.warning("The Python application is ready, but the trained PyMC-BART model artifact is not present yet. Train it from the Model & validation page before requesting a prediction.")
        st.info("No prediction is generated until the genuine BART model has been trained and saved. This avoids displaying invented or placeholder results.")
    defaults = {
        "Cement": 350.0, "BlastFurnaceSlag": 0.0, "FlyAsh": 0.0, "Water": 190.0,
        "Superplasticizer": 0.0, "CoarseAggregate": 1000.0, "FineAggregate": 800.0, "Age": 28.0,
    }
    labels = {
        "Cement": "Cement", "BlastFurnaceSlag": "Blast furnace slag",
        "FlyAsh": "Fly ash", "Water": "Water", "Superplasticizer": "Superplasticizer",
        "CoarseAggregate": "Coarse aggregate", "FineAggregate": "Fine aggregate", "Age": "Age",
    }
    with st.form("mix_form"):
        left, right = st.columns(2)
        values = {}
        for i, name in enumerate(FEATURES):
            col = left if i % 2 == 0 else right
            with col:
                values[name] = st.number_input(
                    f"{labels[name]} ({'days' if name == 'Age' else 'kg/m³'})",
                    min_value=0.0, value=defaults[name],
                    step=1.0, format="%.2f",
                )
        target_col, level_col = st.columns(2)
        with target_col:
            target_choice = st.selectbox("Target compressive strength (MPa)", [20, 25, 30, 35, 40, 45, 50, "Custom"], index=2)
            target = st.number_input("Custom target (MPa)", min_value=1.0, max_value=150.0, value=30.0, step=1.0) if target_choice == "Custom" else float(target_choice)
        with level_col:
            level = 0.95
            st.caption("Predictive interval: 95%")
        submitted = st.form_submit_button("Calculate strength", type="primary", use_container_width=True)
    if submitted:
        values["target_strength"] = float(target)
        if artifacts is None:
            st.error("A trained model is required. Open Model & validation and train the BART model first.")
        else:
            try:
                with st.spinner("Generating posterior predictive draws…"):
                    result = predict_mix(artifacts, values, level=level)
                st.session_state["last_result"] = {"values": values, "result": result}
                history_path = Path("data/prediction_history.csv")
                history_path.parent.mkdir(parents=True, exist_ok=True)
                row = {**values, "prediction_mpa": result["prediction"], "lower_mpa": result["lower"], "upper_mpa": result["upper"], "screening": result["category"], "timestamp": datetime.now().isoformat(timespec="seconds")}
                pd.DataFrame([row]).to_csv(history_path, mode="a", header=not history_path.exists(), index=False)
            except Exception as exc:
                st.error(f"Prediction was not generated: {exc}")
    saved = st.session_state.get("last_result")
    if saved:
        result = saved["result"]
        st.divider()
        st.subheader("Prediction result")
        a, b, c, d = st.columns(4)
        for col, label, value in [
            (a, "Predicted strength", f'{result["prediction"]:.2f} MPa'),
            (b, f'{int(level*100)}% lower bound', f'{result["lower"]:.2f} MPa'),
            (c, f'{int(level*100)}% upper bound', f'{result["upper"]:.2f} MPa'),
            (d, "Interval width", f'{result["width"]:.2f} MPa'),
        ]:
            with col:
                st.markdown(f'<div class="metric-card"><div class="metric-label">{label}</div><div class="metric-value">{value}</div></div>', unsafe_allow_html=True)
        st.markdown(f"### {result['category']}")
        st.write(result["explanation"])
        for issue in result.get("issues", []):
            if "joint-domain warning" in issue:
                st.warning(issue)
        fig, ax = plt.subplots(figsize=(9, 1.7))
        ax.hlines(0, result["lower"], result["upper"], linewidth=8, color="#4c91a6")
        ax.scatter([result["prediction"]], [0], s=110, color="#102b46", zorder=3, label="Median prediction")
        ax.axvline(float(saved["values"]["target_strength"]), color="#d18b2c", linestyle="--", linewidth=2, label="Target")
        ax.set_yticks([])
        ax.set_xlabel("Compressive strength (MPa)")
        ax.legend(loc="upper center", bbox_to_anchor=(.5, 1.5), ncol=2, frameon=False)
        ax.spines[["top", "right", "left"]].set_visible(False)
        st.pyplot(fig, use_container_width=True)
        st.caption("The interval is a posterior predictive interval expanded using an independent split-conformal calibration set.")
        if artifacts:
            imp_path = MODEL_DIR / "variable_importance.csv"
            if imp_path.exists():
                importance = pd.read_csv(imp_path).sort_values("relative_inclusion", ascending=True)
                st.subheader("BART variable inclusion")
                st.bar_chart(importance.set_index("feature")["relative_inclusion"])
                st.caption("Tree inclusion frequency is an association/usage summary, not a causal effect.")
        buffer = io.BytesIO()
        pdf = canvas.Canvas(buffer, pagesize=A4)
        pdf.setTitle("ConcreteWise prediction report")
        pdf.setFont("Helvetica-Bold", 18)
        pdf.drawString(48, 790, "ConcreteWise — Prediction Summary")
        pdf.setFont("Helvetica", 10)
        pdf.drawString(48, 765, f"Generated: {datetime.now().strftime('%Y-%m-%d %H:%M')}")
        pdf.drawString(48, 735, f"Predicted strength: {result['prediction']:.2f} MPa")
        pdf.drawString(48, 715, f"Predictive interval: {result['lower']:.2f} to {result['upper']:.2f} MPa")
        pdf.drawString(48, 695, f"Target: {saved['values']['target_strength']:.1f} MPa")
        pdf.drawString(48, 675, f"Screen: {result['category']}")
        y_pos = 640
        for name in FEATURES:
            pdf.drawString(48, y_pos, f"{name}: {saved['values'][name]:.2f}")
            y_pos -= 17
        pdf.drawString(48, y_pos - 10, "Research screening only — not structural approval or batch acceptance.")
        pdf.save()
        st.download_button("Download PDF report", buffer.getvalue(), "concretewise_prediction.pdf", "application/pdf")

elif page == "Prediction history":
    st.subheader("Prediction history")
    history_path = Path("data/prediction_history.csv")
    if history_path.exists():
        history = pd.read_csv(history_path)
        st.dataframe(history.sort_values("timestamp", ascending=False), use_container_width=True, hide_index=True)
        st.download_button("Download history CSV", history.to_csv(index=False), "concretewise_prediction_history.csv", "text/csv")
    else:
        st.info("No predictions have been saved on this app instance yet. Hosted temporary storage may reset.")

elif page == "Lab validation":
    st.subheader("Independent laboratory validation records")
    st.caption("These records are stored separately and are never automatically added to model training.")
    lab_path = Path("data/lab_validation_records.csv")
    with st.form("lab_validation_form"):
        sample_id = st.text_input("Sample / batch ID")
        predicted = st.number_input("Predicted strength (MPa)", min_value=0.0, value=30.0, step=0.5)
        observed = st.number_input("Laboratory measured strength (MPa)", min_value=0.0, value=30.0, step=0.5)
        test_age = st.number_input("Test age (days)", min_value=1, max_value=365, value=28)
        lab_notes = st.text_area("Notes (optional)")
        save_lab = st.form_submit_button("Save laboratory comparison", type="primary")
    if save_lab:
        if not sample_id.strip():
            st.error("Enter a sample or batch ID.")
        else:
            lab_path.parent.mkdir(parents=True, exist_ok=True)
            record = {"sample_id": sample_id.strip(), "predicted_mpa": predicted, "observed_mpa": observed, "test_age_days": test_age, "absolute_error_mpa": abs(predicted-observed), "notes": lab_notes, "recorded_at": datetime.now().isoformat(timespec="seconds")}
            pd.DataFrame([record]).to_csv(lab_path, mode="a", header=not lab_path.exists(), index=False)
            st.success("Laboratory comparison saved separately. It has not changed the trained model.")
    if lab_path.exists():
        lab = pd.read_csv(lab_path)
        st.dataframe(lab, use_container_width=True, hide_index=True)
        st.download_button("Download laboratory records CSV", lab.to_csv(index=False), "concretewise_lab_validation.csv", "text/csv")

elif page == "Model & validation":
    st.subheader("Model status and research validation")
    if artifacts is None:
        st.warning("No trained Python BART model artifact found.")
        st.markdown("""
        The training workflow uses the UCI Concrete Compressive Strength dataset and an actual
        Bayesian Additive Regression Trees model through **PyMC-BART**. It separates the data
        into training, calibration and untouched final-test partitions.
        """)
        st.markdown("**Research configuration:** 200 trees · 5,000 tuning/burn-in iterations · 2,000 posterior draws · 95% split-conformal predictive interval.")
        st.markdown('<div class="warning-note">Training is computationally intensive. The model is not trained automatically when the dashboard opens.</div>', unsafe_allow_html=True)
        confirm = st.checkbox("I understand that full Bayesian BART training may take a long time and use substantial CPU/RAM.")
        if st.button("Train PyMC-BART model", type="primary", disabled=not confirm):
            try:
                with st.status("Downloading UCI data and fitting Bayesian BART…", expanded=True) as status:
                    metadata = train_and_save(trees=200, tune=5000, draws=2000, chains=2)
                    status.update(label="Training and held-out evaluation completed.", state="complete")
                st.cache_resource.clear()
                st.success("Model artifacts saved in the models/ directory.")
                st.json(metadata["metrics"])
                st.rerun()
            except Exception as exc:
                st.error(f"Training failed. No model should be used until this is resolved: {exc}")
    else:
        metrics = artifacts["metadata"]["metrics"]
        st.success("Trained PyMC-BART model artifacts loaded.")
        st.json(metrics)
        st.caption("Metrics shown here are calculated from the held-out test partition saved with this model. They are not assumed or hard-coded.")
        imp_path = MODEL_DIR / "variable_importance.csv"
        if imp_path.exists():
            st.dataframe(pd.read_csv(imp_path), use_container_width=True, hide_index=True)
    st.markdown("---")
    st.markdown("**Interpretation boundary:** predictive screening is not a substitute for standard-cured specimen testing, structural design calculations, code checks, or approval by a qualified civil/structural engineer.")

else:
    st.subheader("About ConcreteWise")
    st.write("ConcreteWise is an academic research prototype for exploring Bayesian concrete compressive-strength prediction with uncertainty-aware preliminary screening.")
    st.markdown("""
    **Model:** Bayesian Additive Regression Trees (BART) via PyMC-BART.

    **Data:** UCI Concrete Compressive Strength dataset (Yeh, 1998), with eight mix inputs and compressive strength in MPa.

    **Uncertainty:** posterior draws of the BART regression function plus posterior residual-scale noise form future-observation draws. A separate calibration partition is used for split-conformal interval expansion. The final test partition is held out until final evaluation.

    **Not certified:** this application does not provide structural design approval, IS-code compliance, batch acceptance, or a guarantee of achieved concrete strength.
    """)
    st.link_button("Open GitHub repository", "https://github.com/udesinggirase887-usg/ConcreteWise")
    st.link_button("UCI dataset source", "https://archive.ics.uci.edu/dataset/165/concrete+compressive+strength")
