# Mobile Game Player Retention & Churn Analytics — Flood-It! (BigQuery SQL + Streamlit)

![Dashboard Overview & Cohort/Progression Charts](assets/dashboard_top.png)

![Behavioral Segments & A/B Test Proposal](assets/dashboard_bottom.png)

An end-to-end **Product Analytics & Retention Diagnostics** case study analyzing **5.70M gameplay events** across **15,175 players** from Google's public Firebase mobile gaming dataset (*Flood-It!*, `firebase-public-project.analytics_153293282.events_*`, June 12 – October 3, 2018).

---

## 1. Executive Summary & Key Findings
* **Activation Drop-Off (`-27.6 pp`):** Out of **`4,319`** new players (`first_open`), **`86.50%`** start at least one level on Day 0, but only **`58.90%`** complete a level on Day 0—leaving **41.1%** of new installs without a single completed round.
* **Retention Curve & Late-August Cohort Regression:** Weighted **D1 retention is `21.36%`**, **W1 rolling retention is `37.88%`**, **D7 exact retention is `5.45%`**, and **D30 exact retention is `2.11%`** (evaluated strictly on matured cohorts to avoid right-censoring). Cohort tracking reveals a sharp **D1 retention drop from `28%–32%` in June–July cohorts down to `11.9%–18.2%` starting the week of August 27, 2018**.
* **Campaign Difficulty Walls:** Campaign player volume drops **`75.6%`** between Level 1 (`528` players) and Level 10 (`129` players). Fail-per-start rates surge from **`0.13%` (Level 1)** to **`30.84%` (Level 5)**, peaking at **`43.58%` (Level 8)**, **`39.90%` (Level 9)**, and **`43.35%` (Level 18)**.
* **Day-0 Churn Predictors:** Across `3,998` matured players (`7+` days post-install), **`51.98%` (`2,078`)** churn permanently after Day 0 (`38.16%` uninstall rate). Retained **Regular (`4–9` days)** and **Highly Engaged (`10+` days)** players complete **`5.64`** and **`7.83`** levels on Day 0 (vs. **`2.36`** for D0 churners), and **`80.14%`** of power users adopt **Quickplay mode** on Day 0 (vs. **`62.22%`** of D0 churners).

---

## 2. Telemetry & Schema Audit Notes
* **Session Tracking (`session_start` vs. `ga_session_id`):** In this 2018 Firebase export, `ga_session_id` is unpopulated (`NULL`); session counts (`297,309` sessions across `12,261` users) are derived via `session_start` events.
* **Parameter Instrumentation Asymmetry:** `level_start`, `level_fail`, and `level_retry` log integer `level` parameters, whereas `level_complete` logs string `level_name`. Progression friction is therefore evaluated via unique player funnel drop-off and `fail_per_start_pct` across integer levels.

---

## 3. Segmented Player Behavior (`N = 3,998` Matured Players)

| Player Segment | Players | Share (%) | Avg D0 Starts | Avg D0 Completes | D0 Completion Rate | D0 Campaign Adoption | D0 Quickplay Adoption | Uninstall Rate |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1. Day-0 Churned (1 Active Day)** | 2,078 | 51.98% | 6.72 | 2.36 | 35.08% | 40.62% | 62.22% | 38.16% |
| **2. Casual (2–3 Active Days)** | 1,180 | 29.51% | 10.15 | 4.00 | 39.41% | 52.71% | 62.97% | 40.59% |
| **3. Regular (4–9 Active Days)** | 594 | 14.86% | 14.05 | 5.64 | 40.16% | 56.90% | 63.30% | 27.44% |
| **4. Highly Engaged (10+ Active Days)** | 146 | 3.65% | 19.62 | 7.83 | 39.91% | 48.63% | **80.14%** | **13.01%** |

---

## 4. Product Recommendations & Proposed A/B Experiment
1. **Interactive Day-0 Guided Onboarding + Difficulty Smoothing (Levels 5, 8 & 9):** Add a 3-move interactive first-board walkthrough to push D0 level completion above `70%` and soften step limits on Levels 5, 8, and 9 (`30.8%–43.6%` fail/start) to prevent early rage-quits and uninstalls.
2. **Post-Level-3 Quickplay Discovery Prompt:** Surface a Quickplay mode prompt after Campaign Level 3 to replicate the `80.14%` Day-0 dual-mode adoption seen in `10+` day power players.
3. **Proposed A/B Experiment:**
   * **Hypothesis:** Guided Day-0 onboarding paired with +2 extra moves on Levels 5 and 8 will lift **D1 Retention** from **`21.36%` $\rightarrow$ `25.36%` (`+4.0 pp` MDE)** by reducing Day-0 frustration churn.
   * **Design & Sample Size:** 50/50 randomized split at `first_open` across **`~1,720` new players per variant** (`~3,440` total, ~2 weeks at current install volume) at $\alpha = 0.05$, $80\%$ power.
   * **Primary Metric:** Exact **D1 Retention Rate**.
   * **Guardrails:** **D0 Level Completion Rate** (`58.90%` baseline), **Extra-Step Virtual Currency / Rewarded Ad Usage** (ensure monetization isn't cannibalized), and **App Uninstall Rate (`app_remove`)**.

---

## 5. Repository Structure & Local Setup
* `sql/retention_analysis.sql` — Production BigQuery SQL queries (`UNNEST(event_params)`, right-censored cohort retention, level progression drop-off, and behavioral segmentation).
* `data/` — Aggregated BigQuery export CSVs (`02_cohort_retention.csv`, `03_level_progression.csv`, `04_behavioral_segments.csv`) for zero-credential reproducibility.
* `app.py` — Interactive Streamlit product analytics dashboard.

```bash
git clone [https://github.com/Pujitha-Gedela/gaming-retention-analytics.git](https://github.com/Pujitha-Gedela/gaming-retention-analytics.git)
cd gaming-retention-analytics
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
streamlit run app.py
