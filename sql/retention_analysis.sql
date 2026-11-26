-- ============================================================================
-- Mobile Game Retention & Churn Analytics — Flood-It! (Firebase Telemetry)
-- Dataset: firebase-public-project.analytics_153293282.events_*
-- ============================================================================

-- 1A. Overall Dataset Scale & Date Span
SELECT
  MIN(PARSE_DATE('%Y%m%d', event_date)) AS start_date,
  MAX(PARSE_DATE('%Y%m%d', event_date)) AS end_date,
  COUNT(*) AS total_events,
  COUNT(DISTINCT user_pseudo_id) AS unique_players
FROM `firebase-public-project.analytics_153293282.events_*`;


-- 1B. Event Inventory & Nested Parameter Keys
SELECT
  event_name,
  COUNT(*) AS event_count,
  COUNT(DISTINCT user_pseudo_id) AS unique_users,
  ARRAY_AGG(DISTINCT param.key IGNORE NULLS ORDER BY param.key) AS available_param_keys
FROM `firebase-public-project.analytics_153293282.events_*`,
  UNNEST(event_params) AS param
GROUP BY event_name
ORDER BY event_count DESC;


-- 2. Activation Funnel & D1 / D7 / D30 Cohort Retention (Right-Censoring Safe)
WITH player_first_open AS (
  SELECT
    user_pseudo_id,
    MIN(PARSE_DATE('%Y%m%d', event_date)) AS cohort_date,
    DATE_TRUNC(MIN(PARSE_DATE('%Y%m%d', event_date)), WEEK(MONDAY)) AS cohort_week
  FROM `firebase-public-project.analytics_153293282.events_*`
  WHERE event_name = 'first_open'
  GROUP BY user_pseudo_id
),
dataset_bounds AS (
  SELECT MAX(PARSE_DATE('%Y%m%d', event_date)) AS max_date
  FROM `firebase-public-project.analytics_153293282.events_*`
),
player_daily_activity AS (
  SELECT DISTINCT
    e.user_pseudo_id,
    PARSE_DATE('%Y%m%d', e.event_date) AS active_date,
    LOGICAL_OR(e.event_name IN ('level_start', 'level_start_quickplay')) AS started_level,
    LOGICAL_OR(e.event_name IN ('level_complete', 'level_complete_quickplay')) AS completed_level
  FROM `firebase-public-project.analytics_153293282.events_*` e
  GROUP BY e.user_pseudo_id, active_date
),
user_retention_flags AS (
  SELECT
    f.user_pseudo_id,
    f.cohort_date,
    f.cohort_week,
    b.max_date,
    MAX(CASE WHEN a.active_date = f.cohort_date AND a.started_level THEN 1 ELSE 0 END) AS d0_started_level,
    MAX(CASE WHEN a.active_date = f.cohort_date AND a.completed_level THEN 1 ELSE 0 END) AS d0_completed_level,
    MAX(CASE WHEN DATE_DIFF(a.active_date, f.cohort_date, DAY) = 1 THEN 1 ELSE 0 END) AS retained_d1,
    MAX(CASE WHEN DATE_DIFF(a.active_date, f.cohort_date, DAY) = 7 THEN 1 ELSE 0 END) AS retained_d7,
    MAX(CASE WHEN DATE_DIFF(a.active_date, f.cohort_date, DAY) = 30 THEN 1 ELSE 0 END) AS retained_d30,
    MAX(CASE WHEN DATE_DIFF(a.active_date, f.cohort_date, DAY) BETWEEN 1 AND 7 THEN 1 ELSE 0 END) AS retained_w1_rolling
  FROM player_first_open f
  CROSS JOIN dataset_bounds b
  LEFT JOIN player_daily_activity a
    ON f.user_pseudo_id = a.user_pseudo_id
  GROUP BY f.user_pseudo_id, f.cohort_date, f.cohort_week, b.max_date
)
SELECT
  cohort_week,
  COUNT(*) AS new_players,
  ROUND(100.0 * AVG(d0_started_level), 2) AS d0_level_start_pct,
  ROUND(100.0 * AVG(d0_completed_level), 2) AS d0_level_complete_pct,
  ROUND(100.0 * AVG(CASE WHEN DATE_DIFF(max_date, cohort_date, DAY) >= 1 THEN retained_d1 END), 2) AS d1_retention_pct,
  ROUND(100.0 * AVG(CASE WHEN DATE_DIFF(max_date, cohort_date, DAY) >= 7 THEN retained_d7 END), 2) AS d7_retention_pct,
  ROUND(100.0 * AVG(CASE WHEN DATE_DIFF(max_date, cohort_date, DAY) >= 7 THEN retained_w1_rolling END), 2) AS w1_rolling_retention_pct,
  ROUND(100.0 * AVG(CASE WHEN DATE_DIFF(max_date, cohort_date, DAY) >= 30 THEN retained_d30 END), 2) AS d30_retention_pct
FROM user_retention_flags
GROUP BY cohort_week
ORDER BY cohort_week;


-- 3. Campaign Level Progression & Difficulty Drop-Off Funnel
WITH level_events AS (
  SELECT
    user_pseudo_id,
    event_name,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'level') AS level_num,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'level_name') AS level_name
  FROM `firebase-public-project.analytics_153293282.events_*`
  WHERE event_name IN ('level_start', 'level_complete', 'level_fail', 'level_retry', 'level_reset')
)
SELECT
  level_num,
  ANY_VALUE(level_name) AS level_name,
  COUNT(DISTINCT CASE WHEN event_name = 'level_start' THEN user_pseudo_id END) AS players_started,
  COUNT(DISTINCT CASE WHEN event_name = 'level_complete' THEN user_pseudo_id END) AS players_completed,
  ROUND(
    100.0 * COUNT(DISTINCT CASE WHEN event_name = 'level_complete' THEN user_pseudo_id END) /
    NULLIF(COUNT(DISTINCT CASE WHEN event_name = 'level_start' THEN user_pseudo_id END), 0),
    2
  ) AS player_completion_rate_pct,
  COUNTIF(event_name = 'level_start') AS total_starts,
  COUNTIF(event_name = 'level_fail') AS total_fails,
  COUNTIF(event_name = 'level_retry') AS total_retries,
  ROUND(
    100.0 * COUNTIF(event_name = 'level_fail') / NULLIF(COUNTIF(event_name = 'level_start'), 0),
    2
  ) AS fail_per_start_pct
FROM level_events
WHERE level_num IS NOT NULL
GROUP BY level_num
ORDER BY level_num
LIMIT 25;


-- 4. Behavioral Segmentation & Day-0 Churn Predictors (Matured 7+ Day Cohorts)
WITH player_first_open AS (
  SELECT
    user_pseudo_id,
    MIN(PARSE_DATE('%Y%m%d', event_date)) AS cohort_date
  FROM `firebase-public-project.analytics_153293282.events_*`
  WHERE event_name = 'first_open'
  GROUP BY user_pseudo_id
),
dataset_bounds AS (
  SELECT MAX(PARSE_DATE('%Y%m%d', event_date)) AS max_date
  FROM `firebase-public-project.analytics_153293282.events_*`
),
player_summary AS (
  SELECT
    f.user_pseudo_id,
    f.cohort_date,
    COUNT(DISTINCT PARSE_DATE('%Y%m%d', e.event_date)) AS active_days,
    MAX(DATE_DIFF(PARSE_DATE('%Y%m%d', e.event_date), f.cohort_date, DAY)) AS max_day_offset,
    COUNTIF(PARSE_DATE('%Y%m%d', e.event_date) = f.cohort_date AND e.event_name IN ('level_start', 'level_start_quickplay')) AS d0_levels_started,
    COUNTIF(PARSE_DATE('%Y%m%d', e.event_date) = f.cohort_date AND e.event_name IN ('level_complete', 'level_complete_quickplay')) AS d0_levels_completed,
    COUNTIF(PARSE_DATE('%Y%m%d', e.event_date) = f.cohort_date AND e.event_name IN ('level_fail', 'level_fail_quickplay')) AS d0_levels_failed,
    MAX(CASE WHEN PARSE_DATE('%Y%m%d', e.event_date) = f.cohort_date AND e.event_name = 'level_start' THEN 1 ELSE 0 END) AS d0_played_campaign,
    MAX(CASE WHEN PARSE_DATE('%Y%m%d', e.event_date) = f.cohort_date AND e.event_name = 'level_start_quickplay' THEN 1 ELSE 0 END) AS d0_played_quickplay,
    MAX(CASE WHEN PARSE_DATE('%Y%m%d', e.event_date) = f.cohort_date AND e.event_name = 'app_exception' THEN 1 ELSE 0 END) AS d0_had_crash,
    MAX(CASE WHEN e.event_name = 'app_remove' THEN 1 ELSE 0 END) AS uninstalled_app
  FROM player_first_open f
  CROSS JOIN dataset_bounds b
  JOIN `firebase-public-project.analytics_153293282.events_*` e
    ON f.user_pseudo_id = e.user_pseudo_id
  WHERE DATE_DIFF(b.max_date, f.cohort_date, DAY) >= 7
  GROUP BY f.user_pseudo_id, f.cohort_date
),
segmented AS (
  SELECT
    *,
    CASE
      WHEN active_days = 1 THEN '1. Day-0 Churned (1 Active Day)'
      WHEN active_days BETWEEN 2 AND 3 THEN '2. Casual (2-3 Active Days)'
      WHEN active_days BETWEEN 4 AND 9 THEN '3. Regular (4-9 Active Days)'
      ELSE '4. Highly Engaged (10+ Active Days)'
    END AS player_segment
  FROM player_summary
)
SELECT
  player_segment,
  COUNT(*) AS players,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 2) AS share_of_players_pct,
  ROUND(AVG(d0_levels_started), 2) AS avg_d0_starts,
  ROUND(AVG(d0_levels_completed), 2) AS avg_d0_completes,
  ROUND(100.0 * SUM(d0_levels_completed) / NULLIF(SUM(d0_levels_started), 0), 2) AS d0_completion_rate_pct,
  ROUND(100.0 * AVG(d0_played_campaign), 2) AS d0_campaign_adoption_pct,
  ROUND(100.0 * AVG(d0_played_quickplay), 2) AS d0_quickplay_adoption_pct,
  ROUND(100.0 * AVG(d0_had_crash), 2) AS d0_crash_rate_pct,
  ROUND(100.0 * AVG(uninstalled_app), 2) AS uninstall_rate_pct
FROM segmented
GROUP BY player_segment
ORDER BY player_segment;