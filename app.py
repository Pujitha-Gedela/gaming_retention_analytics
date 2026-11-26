import streamlit as st
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go

st.set_page_config(page_title="Flood-It! Player Retention Analytics", layout="wide")

st.title("Mobile Game Retention & Churn Analytics — Flood-It! (Firebase Telemetry)")
st.caption("Dataset: Google Firebase Public Analytics (5.70M events | 15,175 players | Jun 12 – Oct 3, 2018)")

cohort_df = pd.read_csv("data/02_cohort_retention.csv")
level_df = pd.read_csv("data/03_level_progression.csv")
seg_df = pd.read_csv("data/04_behavioral_segments.csv")

# Weighted KPI calculations
total_new = int(cohort_df["new_players"].sum())
d0_start = (cohort_df["new_players"] * cohort_df["d0_level_start_pct"]).sum() / total_new
d0_comp = (cohort_df["new_players"] * cohort_df["d0_level_complete_pct"]).sum() / total_new
d1_ret = (cohort_df["new_players"] * cohort_df["d1_retention_pct"]).sum() / total_new

v7 = cohort_df.dropna(subset=["d7_retention_pct"])
d7_ret = (v7["new_players"] * v7["d7_retention_pct"]).sum() / v7["new_players"].sum()

v30 = cohort_df.dropna(subset=["d30_retention_pct"])
d30_ret = (v30["new_players"] * v30["d30_retention_pct"]).sum() / v30["new_players"].sum()

st.subheader("1. Activation & Retention Funnel (New Players = 4,319)")
c1, c2, c3, c4, c5 = st.columns(5)
c1.metric("D0 Level Start", f"{d0_start:.1f}%", "Strong initial entry")
c2.metric("D0 Level Complete", f"{d0_comp:.1f}%", "-27.6 pp activation drop")
c3.metric("D1 Retention", f"{d1_ret:.2f}%", "Regressed in Sep cohorts")
c4.metric("D7 Retention", f"{d7_ret:.2f}%", "37.88% W1 rolling")
c5.metric("D30 Retention", f"{d30_ret:.2f}%", "97.9% 30-day churn")

st.divider()

col_left, col_right = st.columns(2)

with col_left:
    st.subheader("2. Weekly Cohort Retention Trend (D1, W1 Rolling, D7)")
    fig_cohort = go.Figure()
    fig_cohort.add_trace(go.Scatter(x=cohort_df["cohort_week"], y=cohort_df["d1_retention_pct"], mode="lines+markers", name="D1 Retention %"))
    fig_cohort.add_trace(go.Scatter(x=cohort_df["cohort_week"], y=cohort_df["w1_rolling_retention_pct"], mode="lines+markers", name="W1 Rolling %"))
    fig_cohort.add_trace(go.Scatter(x=cohort_df["cohort_week"], y=cohort_df["d7_retention_pct"], mode="lines+markers", name="D7 Exact %"))
    fig_cohort.update_layout(height=360, xaxis_title="Acquisition Week", yaxis_title="Retention (%)", legend=dict(orientation="h", y=1.12))
    st.plotly_chart(fig_cohort, use_container_width=True)

with col_right:
    st.subheader("3. Campaign Level Progression & Difficulty Walls")
    lvl_clean = level_df[level_df["level_num"] >= 1].copy()
    fig_lvl = go.Figure()
    fig_lvl.add_trace(go.Bar(x=lvl_clean["level_num"], y=lvl_clean["players_started"], name="Players Started", marker_color="#3b82f6"))
    fig_lvl.add_trace(go.Scatter(x=lvl_clean["level_num"], y=lvl_clean["fail_per_start_pct"], name="Fail / Start %", yaxis="y2", mode="lines+markers", line=dict(color="#ef4444", width=2.5)))
    fig_lvl.update_layout(
        height=360,
        xaxis_title="Campaign Level",
        yaxis=dict(title="Unique Players"),
        yaxis2=dict(title="Fail / Start (%)", overlaying="y", side="right"),
        legend=dict(orientation="h", y=1.12),
    )
    st.plotly_chart(fig_lvl, use_container_width=True)

st.divider()

st.subheader("4. Player Behavioral Segments & Day-0 Churn Signals (N = 3,998 Matured Players)")
st.dataframe(seg_df, use_container_width=True, hide_index=True)

st.info(
    "**Recommended Product Interventions & A/B Test Proposal:**\n"
    "- **Fix Late-August D1 Regression & D0 Onboarding:** Introduce an interactive 3-move guided tutorial + dynamic difficulty smoothing on Levels 5, 8, and 9 (where fail-per-start jumps to 30.8%–43.6%).\n"
    "- **Cross-Mode Discovery Prompt:** Surface Quickplay mode after Level 3 (80.1% of 10+ day power users adopt Quickplay on Day 0 vs. 62.2% of D0 churners).\n"
    "- **Proposed A/B Test:** Guided D0 Onboarding + Level 5/8 Step Cushion | Primary Metric: **D1 Retention** (+4.0 pp MDE over 21.4% baseline) | Guardrails: **D0 Level Completion Rate** (58.9%) & **Ad/IAP Extra-Step Usage**."
)
