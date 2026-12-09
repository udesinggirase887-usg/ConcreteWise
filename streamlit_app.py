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


st.markdown("""
<style>
:root { --cw-orange:#f28c28; --cw-charcoal:#20272d; --cw-concrete:#e9e8e4; --cw-muted:#78818a; }
[data-testid="stAppViewContainer"] { background: radial-gradient(ellipse at 85% 0%, #f5eee5 0%, #eeece7 42%, #e7e8e7 100%); }
[data-testid="stHeader"] { background: rgba(235,233,228,.78); }
[data-testid="stSidebar"] { background: linear-gradient(180deg,#252c32,#171d22); }
[data-testid="stSidebar"] * { color: #edf0f2 !important; }
[data-testid="stSidebar"] [data-testid="stRadio"] label { padding: .38rem .55rem; border-radius: 8px; }
[data-testid="stSidebar"] [data-testid="stRadio"] label:hover { background: rgba(242,140,40,.15); }
.cw-topbar { display:flex; align-items:center; gap:13px; padding: .5rem .15rem 1rem; border-bottom:1px solid rgba(40,48,54,.12); margin-bottom:1.2rem; }
.cw-brand-mark { width:42px;height:42px;border-radius:11px;background:linear-gradient(145deg,#ffad4c,#e87517);color:#20272d;display:flex;align-items:center;justify-content:center;font-weight:900;font-size:1.05rem;box-shadow:0 7px 18px #e8751740; }
.cw-brand-name { font-family:Manrope,sans-serif;font-weight:900;letter-spacing:.09em;color:#20272d;font-size:1.05rem;line-height:1.2; }
.cw-brand-name span { color:#e87517; }
.cw-brand-tag { color:#737a7e;font-size:.58rem;letter-spacing:.16em;font-weight:700;margin-top:3px; }
.cw-topbar-right { margin-left:auto;color:#687178;font-size:.66rem;font-weight:800;letter-spacing:.12em;display:flex;align-items:center;gap:8px; }
.cw-live-dot { width:7px;height:7px;border-radius:50%;background:#e87517;display:inline-block;box-shadow:0 0 0 4px #e8751722; }
.cw-home-hero { position:relative;overflow:hidden;border-radius:24px;padding:2.8rem 2.5rem;background:linear-gradient(112deg,rgba(25,32,37,.98),rgba(48,57,62,.94)), repeating-linear-gradient(135deg,#fff0 0 13px,#ffffff08 13px 14px);color:white;box-shadow:0 22px 55px #22283125;animation:cw-rise .75s ease both; }
.cw-home-hero:before { content:"";position:absolute;width:390px;height:390px;border:1px solid #f28c2840;border-radius:50%;right:-90px;top:-190px;box-shadow:0 0 0 35px #f28c2810,0 0 0 75px #f28c2809; }
.cw-home-hero:after { content:"";position:absolute;right:8%;bottom:-55px;width:190px;height:190px;border:1px solid #f28c2870;transform:rotate(45deg);background:linear-gradient(135deg,#f28c2820,#fff0); }
.cw-eyebrow { color:#ffad4c;font-size:.7rem;font-weight:800;letter-spacing:.2em;text-transform:uppercase; }
.cw-home-hero h1 { color:#fff;font-family:Manrope,sans-serif;font-size:clamp(2.2rem,5vw,3.7rem);line-height:1.06;letter-spacing:-.045em;margin:.75rem 0;max-width:650px; }
.cw-home-hero h1 span { color:#ff9a37; }
.cw-home-hero p { color:#d0d5d7;font-size:1.02rem;max-width:610px;line-height:1.7; }
.cw-hero-chip { display:inline-block;margin-top:1rem;padding:.48rem .8rem;border:1px solid #ffffff30;border-radius:30px;color:#f5f2ed;font-size:.72rem;letter-spacing:.04em;background:#ffffff0d; }
.cw-section-kicker { color:#d9781d;font-size:.68rem;font-weight:900;letter-spacing:.17em;text-transform:uppercase;margin:1.7rem 0 .45rem; }
.cw-feature { height:100%;background:rgba(255,255,255,.78);border:1px solid #d9d9d4;border-radius:17px;padding:1.15rem;box-shadow:0 8px 25px #252b3010;transition:transform .22s ease,box-shadow .22s ease;animation:cw-rise .65s ease both; }
.cw-feature:hover { transform:translateY(-5px);box-shadow:0 15px 32px #252b3020;border-color:#efad70; }
.cw-feature-icon { width:38px;height:38px;border-radius:11px;background:#fff0df;color:#d9781d;display:flex;align-items:center;justify-content:center;font-size:1.15rem;margin-bottom:.75rem; }
.cw-feature h3 { color:#242c32;font-size:1rem;margin:0 0 .35rem;font-weight:800; }
.cw-feature p { color:#68737b;font-size:.84rem;line-height:1.55;margin:0; }
.cw-stat { background:#252d33;border-radius:14px;padding:1rem 1.1rem;color:white;border-bottom:3px solid #ed8728; }
.cw-stat strong { display:block;color:#ffad4c;font-size:1.45rem;font-family:Manrope,sans-serif; }
.cw-stat span { color:#d4d8da;font-size:.72rem;letter-spacing:.08em;text-transform:uppercase; }
.cw-process { border-left:2px solid #e98b36;padding:.1rem 0 .8rem 1rem;margin-left:.45rem; }
.cw-process strong { color:#273038; }
.cw-process p { color:#6e777d;font-size:.84rem;margin:.2rem 0 0; }
div.stButton > button[kind="primary"] { background:linear-gradient(100deg,#f39a3d,#e7771b);border:0;color:#20272d;font-weight:800;box-shadow:0 7px 18px #e7771b30; }
div.stButton > button[kind="primary"]:hover { background:linear-gradient(100deg,#ffad4c,#e7771b);transform:translateY(-1px); }
@keyframes cw-rise { from {opacity:0;transform:translateY(14px)} to {opacity:1;transform:translateY(0)} }
@keyframes cw-glow { 0%,100% {box-shadow:0 0 0 0 #f28c2800} 50% {box-shadow:0 0 0 7px #f28c2815} }
@media (prefers-reduced-motion: reduce) { *,*::before,*::after {animation:none !important;transition:none !important;scroll-behavior:auto !important;} }
</style>
""", unsafe_allow_html=True)

MODEL_DIR = Path("models")
st.markdown("""
<div class="cw-topbar">
  <div class="cw-brand-mark">CW</div>
  <div><div class="cw-brand-name">CONCRETE<span>WISE</span></div><div class="cw-brand-tag">INTELLIGENT CONCRETE MIX ANALYTICS</div></div>
  <div class="cw-topbar-right">BAYESIAN AI <span class="cw-live-dot"></span> RESEARCH PROTOTYPE</div>
</div>
""", unsafe_allow_html=True)

with st.sidebar:
    st.markdown("### 🏗️ ConcreteWise")
    page = st.radio("Workspace", ["Home", "Mix calculator", "Model & validation", "Prediction history", "Lab validation", "About"], label_visibility="collapsed")
    st.divider()
    st.caption("Research prototype · UCI concrete-strength data")
    st.caption("Not a structural design or batch-acceptance tool.")

@st.cache_resource(show_spinner=False)
def get_artifacts():
    return load_artifacts(MODEL_DIR)

artifacts = get_artifacts()

if page == "Home":
    st.markdown("""
    <section class="cw-home-hero">
      <div class="cw-eyebrow">Engineering intelligence · Built for better decisions</div>
      <h1>Build with confidence.<br><span>Understand the uncertainty.</span></h1>
      <p>Explore concrete mix proportions with Bayesian strength prediction and uncertainty-aware screening. A research-focused workspace for engineers, mix designers and construction teams.</p>
      <div class="cw-hero-chip">BART MODEL &nbsp;·&nbsp; 95% PREDICTIVE INTERVAL &nbsp;·&nbsp; MIX DESIGN EXPLORATION</div>
    </section>
    """, unsafe_allow_html=True)
    st.markdown('<div class="cw-section-kicker">The ConcreteWise workspace</div>', unsafe_allow_html=True)
    feature_cols = st.columns(3)
    feature_cards = [
        ("🧪", "Mix calculator", "Enter eight mix ingredients and age to explore predicted compressive strength and its uncertainty."),
        ("📈", "Model & validation", "Review model status, held-out evaluation metrics and the research workflow."),
        ("📋", "Traceable records", "Review prediction history and keep independent laboratory comparisons separate."),
    ]
    for col, (icon, title, description) in zip(feature_cols, feature_cards):
        with col:
            st.markdown(f'<div class="cw-feature"><div class="cw-feature-icon">{icon}</div><h3>{title}</h3><p>{description}</p></div>', unsafe_allow_html=True)
    st.markdown('<div class="cw-section-kicker">A transparent workflow</div>', unsafe_allow_html=True)
    p1, p2, p3 = st.columns(3)
    for col, number, heading, detail in [
        (p1, "01", "Describe the mix", "Provide ingredient quantities and concrete age in the supported units."),
        (p2, "02", "Estimate with BART", "Use posterior predictive draws to represent model and residual uncertainty."),
        (p3, "03", "Screen the result", "Compare the interval with the target and review the limitations before decisions."),
    ]:
        with col:
            st.markdown(f'<div class="cw-process"><strong>{number} · {heading}</strong><p>{detail}</p></div>', unsafe_allow_html=True)
    st.markdown('<div class="cw-section-kicker">Research configuration</div>', unsafe_allow_html=True)
    a, b, c, d = st.columns(4)
    for col, value, label in [(a,"BART","Bayesian tree ensemble"),(b,"95%","Predictive interval"),(c,"8","Mix input variables"),(d,"MPa","Strength output unit")]:
        with col:
            st.markdown(f'<div class="cw-stat"><strong>{value}</strong><span>{label}</span></div>', unsafe_allow_html=True)
    st.info("Model status is shown on the Model & validation page. No strength estimate is produced until a genuine trained model artifact is available.")
    st.caption("ConcreteWise is a research screening prototype—not structural design approval, code compliance, batch acceptance or a guarantee of achieved strength.")
    st.markdown("[Open the GitHub project](https://github.com/udesinggirase887-usg/ConcreteWise)")

elif page == "Mix calculator":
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
