-- =============================================================================
-- ParLine analytical queries (DuckDB dialect)
-- =============================================================================
-- Each query starts with a "-- name: <query_name>" marker. data/sql_runner.py
-- loads the file, binds only the named parameters a query references, and
-- returns a DataFrame. Parameters:
--   start_date, end_date  DATE      inclusive analysis window
--   branch_id             VARCHAR   NULL = every branch
--   run_id                VARCHAR   NULL = every backtest run (forecast_accuracy)
-- All data is simulated. Only lost_sales_estimate_validation reads simulation
-- ground truth (sim_diagnostics), and it is labelled as a diagnostic.
-- Money columns are cast to BIGINT whole rupiah (DuckDB sums BIGINT as HUGEINT).


-- name: abc_xyz_segmentation
-- ABC by revenue: A = items inside the first 80 % of cumulative revenue,
-- B = the next 15 %, C = the rest. XYZ by the coefficient of variation of
-- FULL-week unit sales: X <= 0.5 (stable), Y <= 1.0, Z > 1.0 (erratic).
WITH weekly AS (
    SELECT d.sku_id,
           date_trunc('week', d.sale_date)                         AS week_start,
           COUNT(DISTINCT d.sale_date)                             AS days_in_week,
           SUM(d.observed_sales_qty)                               AS units,
           SUM(d.observed_sales_qty * s.selling_price)             AS revenue_idr
    FROM daily_sales AS d
    JOIN skus AS s ON s.sku_id = d.sku_id
    WHERE d.sale_date BETWEEN $start_date AND $end_date
      AND (CAST($branch_id AS VARCHAR) IS NULL OR d.branch_id = $branch_id)
    GROUP BY d.sku_id, date_trunc('week', d.sale_date)
),
sku_stats AS (
    SELECT sku_id,
           CAST(SUM(revenue_idr) AS BIGINT)                           AS revenue_idr,
           CAST(SUM(units) AS BIGINT)                                 AS units,
           AVG(units) FILTER (WHERE days_in_week = 7)                 AS mean_weekly_units,
           STDDEV_SAMP(units) FILTER (WHERE days_in_week = 7)         AS sd_weekly_units
    FROM weekly
    GROUP BY sku_id
),
ranked AS (
    SELECT sku_stats.*,
           CAST(revenue_idr AS DOUBLE) / SUM(revenue_idr) OVER ()            AS revenue_share,
           CAST(SUM(revenue_idr) OVER (ORDER BY revenue_idr DESC, sku_id
                                       ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
                AS DOUBLE) / SUM(revenue_idr) OVER ()                         AS cumulative_share,
           sd_weekly_units / NULLIF(mean_weekly_units, 0)                     AS cv_weekly
    FROM sku_stats
),
classified AS (
    SELECT ranked.*,
           CASE WHEN cumulative_share - revenue_share < 0.80 THEN 'A'
                WHEN cumulative_share - revenue_share < 0.95 THEN 'B'
                ELSE 'C' END                                                  AS abc_class,
           CASE WHEN cv_weekly IS NULL OR cv_weekly > 1.0 THEN 'Z'
                WHEN cv_weekly > 0.5 THEN 'Y'
                ELSE 'X' END                                                  AS xyz_class
    FROM ranked
)
SELECT c.sku_id,
       s.name,
       s.category,
       s.is_perishable,
       c.revenue_idr,
       c.units,
       ROUND(c.revenue_share, 6)                         AS revenue_share,
       ROUND(c.cumulative_share, 6)                      AS cumulative_share,
       ROUND(c.mean_weekly_units, 3)                     AS mean_weekly_units,
       ROUND(c.cv_weekly, 4)                             AS cv_weekly,
       c.abc_class,
       c.xyz_class,
       c.abc_class || c.xyz_class                        AS segment,
       RANK() OVER (ORDER BY c.revenue_idr DESC)         AS revenue_rank
FROM classified AS c
JOIN skus AS s ON s.sku_id = c.sku_id
ORDER BY revenue_rank, c.sku_id;


-- name: branch_stockout_lost_sales
-- Stockout rate, stockout episodes (a new episode starts when the previous
-- day was not a stockout, via LAG in v_daily_inventory_metrics) and lost sales
-- estimated from observable data only.
SELECT v.branch_id,
       b.name                                                                    AS branch_name,
       COUNT(*)                                                                  AS sku_days,
       SUM(CASE WHEN v.stockout_flag THEN 1 ELSE 0 END)                          AS stockout_days,
       ROUND(100.0 * AVG(CASE WHEN v.stockout_flag THEN 1.0 ELSE 0.0 END), 3)    AS stockout_rate_pct,
       SUM(CASE WHEN v.stockout_episode_start THEN 1 ELSE 0 END)                 AS stockout_episodes,
       ROUND(SUM(v.est_lost_units), 1)                                           AS est_lost_units,
       CAST(ROUND(SUM(v.est_lost_units * v.selling_price)) AS BIGINT)            AS est_lost_sales_idr,
       CAST(ROUND(SUM(v.est_lost_units * (v.selling_price - v.unit_cost))) AS BIGINT)
                                                                                 AS est_lost_margin_idr,
       RANK() OVER (ORDER BY SUM(v.est_lost_units * v.selling_price) DESC)       AS loss_rank
FROM v_daily_inventory_metrics AS v
JOIN branches AS b ON b.branch_id = v.branch_id
WHERE v.sale_date BETWEEN $start_date AND $end_date
  AND (CAST($branch_id AS VARCHAR) IS NULL OR v.branch_id = $branch_id)
GROUP BY v.branch_id, b.name
ORDER BY loss_rank, v.branch_id;


-- name: lost_sales_estimate_validation
-- DIAGNOSTIC ONLY: compares the observable lost-sales estimate with the
-- simulator's ground truth, which a real business would never have. It shows
-- how far the estimate can be trusted, and is never used as a model feature.
WITH joined AS (
    SELECT v.branch_id,
           v.is_perishable,
           v.est_lost_units,
           g.lost_sales_qty,
           v.selling_price
    FROM v_daily_inventory_metrics AS v
    JOIN sim_diagnostics AS g
      ON g.sale_date = v.sale_date AND g.branch_id = v.branch_id AND g.sku_id = v.sku_id
    WHERE v.sale_date BETWEEN $start_date AND $end_date
)
SELECT branch_id,
       is_perishable,
       ROUND(SUM(est_lost_units), 1)                                              AS est_lost_units,
       CAST(SUM(lost_sales_qty) AS BIGINT)                                         AS true_lost_units,
       ROUND(SUM(est_lost_units) / NULLIF(SUM(lost_sales_qty), 0), 4)             AS estimate_to_truth_ratio,
       CAST(ROUND(SUM(est_lost_units * selling_price)) AS BIGINT)                  AS est_lost_sales_idr,
       CAST(SUM(lost_sales_qty * selling_price) AS BIGINT)                         AS true_lost_sales_idr
FROM joined
GROUP BY GROUPING SETS ((branch_id, is_perishable), ())
ORDER BY branch_id NULLS LAST, is_perishable;


-- name: perishable_waste_by_sku
-- Waste for perishables per branch x SKU, a waste-rate quartile (NTILE,
-- 1 = worst), and the current expiry risk: units expiring within 48 h that
-- recent sales are unlikely to clear, valued at cost.
WITH sku_waste AS (
    SELECT d.branch_id,
           d.sku_id,
           s.name,
           s.category,
           s.shelf_life_days,
           s.unit_cost,
           CAST(SUM(d.received_qty) AS BIGINT)                                   AS received_units,
           CAST(SUM(d.observed_sales_qty) AS BIGINT)                             AS sold_units,
           CAST(SUM(d.waste_qty) AS BIGINT)                                      AS waste_units,
           CAST(SUM(d.waste_qty * s.unit_cost) AS BIGINT)                        AS waste_cost_idr,
           AVG(d.observed_sales_qty) FILTER (
               WHERE d.sale_date > CAST($end_date AS DATE) - 14)                 AS avg_daily_sales_14d
    FROM daily_sales AS d
    JOIN skus AS s ON s.sku_id = d.sku_id
    WHERE s.is_perishable
      AND d.sale_date BETWEEN $start_date AND $end_date
      AND (CAST($branch_id AS VARCHAR) IS NULL OR d.branch_id = $branch_id)
    GROUP BY d.branch_id, d.sku_id, s.name, s.category, s.shelf_life_days, s.unit_cost
),
rated AS (
    SELECT sku_waste.*,
           CAST(waste_units AS DOUBLE) / NULLIF(sold_units + waste_units, 0)     AS waste_rate
    FROM sku_waste
)
SELECT r.branch_id,
       r.sku_id,
       r.name,
       r.category,
       r.shelf_life_days,
       r.received_units,
       r.sold_units,
       r.waste_units,
       r.waste_cost_idr,
       ROUND(100.0 * r.waste_rate, 3)                                            AS waste_rate_pct,
       NTILE(4) OVER (ORDER BY r.waste_rate DESC NULLS LAST, r.branch_id, r.sku_id)
                                                                                 AS waste_quartile,
       COALESCE(i.expiring_soon_qty, 0)                                          AS expiring_soon_qty,
       CAST(ROUND(GREATEST(COALESCE(i.expiring_soon_qty, 0)
                           - 2 * COALESCE(r.avg_daily_sales_14d, 0), 0) * r.unit_cost) AS BIGINT)
                                                                                 AS expiry_risk_idr
FROM rated AS r
LEFT JOIN inventory_snapshots AS i ON i.branch_id = r.branch_id AND i.sku_id = r.sku_id
ORDER BY r.waste_cost_idr DESC, r.branch_id, r.sku_id;


-- name: waste_cost_monthly_running
-- Monthly perishable waste cost per branch with a running total and the
-- month-over-month change (LAG).
WITH monthly AS (
    SELECT d.branch_id,
           CAST(date_trunc('month', d.sale_date) AS DATE)                        AS month_start,
           CAST(SUM(d.waste_qty) AS BIGINT)                                      AS waste_units,
           CAST(SUM(d.waste_qty * s.unit_cost) AS BIGINT)                        AS waste_cost_idr
    FROM daily_sales AS d
    JOIN skus AS s ON s.sku_id = d.sku_id
    WHERE s.is_perishable
      AND d.sale_date BETWEEN $start_date AND $end_date
      AND (CAST($branch_id AS VARCHAR) IS NULL OR d.branch_id = $branch_id)
    GROUP BY d.branch_id, CAST(date_trunc('month', d.sale_date) AS DATE)
)
SELECT branch_id,
       month_start,
       waste_units,
       waste_cost_idr,
       CAST(SUM(waste_cost_idr) OVER (PARTITION BY branch_id ORDER BY month_start
                                      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            AS BIGINT)                                                           AS running_waste_cost_idr,
       waste_cost_idr - LAG(waste_cost_idr) OVER (PARTITION BY branch_id ORDER BY month_start)
                                                                                 AS mom_change_idr
FROM monthly
ORDER BY branch_id, month_start;


-- name: demand_anomalies
-- Rolling z-score of daily sales against the previous 28 days (moving average
-- and standard deviation), with an absolute floor so low-volume noise is not
-- flagged. Each flag carries calendar context so analysts can separate
-- explained peaks (holidays, seasons) from unexplained ones.
WITH stats AS (
    SELECT d.branch_id,
           d.sku_id,
           d.sale_date,
           d.observed_sales_qty,
           d.stockout_flag,
           AVG(d.observed_sales_qty) OVER w28                               AS rolling_mean_28d,
           STDDEV_SAMP(d.observed_sales_qty) OVER w28                       AS rolling_sd_28d,
           LAG(d.observed_sales_qty, 7) OVER (PARTITION BY d.branch_id, d.sku_id
                                              ORDER BY d.sale_date)              AS same_weekday_last_week
    FROM daily_sales AS d
    WHERE d.sale_date BETWEEN CAST($start_date AS DATE) - 35 AND $end_date
      AND (CAST($branch_id AS VARCHAR) IS NULL OR d.branch_id = $branch_id)
    WINDOW w28 AS (PARTITION BY d.branch_id, d.sku_id ORDER BY d.sale_date
                        ROWS BETWEEN 28 PRECEDING AND 1 PRECEDING)
),
scored AS (
    SELECT stats.*,
           (observed_sales_qty - rolling_mean_28d) / NULLIF(rolling_sd_28d, 0)   AS z_score
    FROM stats
    WHERE sale_date BETWEEN $start_date AND $end_date
),
flagged AS (
    SELECT scored.*,
           CASE WHEN z_score >= 3.5 AND observed_sales_qty >= rolling_mean_28d + 5 THEN 'spike'
                WHEN z_score <= -3.0 AND NOT stockout_flag AND rolling_mean_28d >= 5 THEN 'drop'
           END                                                                   AS anomaly_type
    FROM scored
)
SELECT f.branch_id,
       f.sku_id,
       s.name,
       s.category,
       f.sale_date,
       f.anomaly_type,
       f.observed_sales_qty,
       ROUND(f.rolling_mean_28d, 2)                                              AS rolling_mean_28d,
       ROUND(f.rolling_sd_28d, 2)                                                AS rolling_sd_28d,
       ROUND(f.z_score, 2)                                                       AS z_score,
       f.same_weekday_last_week,
       c.is_payday,
       c.is_holiday,
       c.holiday_name,
       c.season_label,
       (c.is_holiday OR c.season_label IS NOT NULL)                              AS calendar_explained
FROM flagged AS f
JOIN skus AS s ON s.sku_id = f.sku_id
JOIN calendar_days AS c ON c.cal_date = f.sale_date
WHERE f.anomaly_type IS NOT NULL
ORDER BY ABS(f.z_score) DESC, f.sale_date, f.branch_id, f.sku_id;


-- name: forecast_accuracy
-- Backtest accuracy by model x {overall, branch, category, horizon} using
-- GROUPING SETS. Stockout days are excluded because censored sales understate
-- true demand. Pinball loss uses tau = 0.9 for the p90 quantile.
-- coverage_p90_pct: actuals at or below p90 (one-sided, target 90).
-- interval_coverage_p10_p90_pct: actuals inside [p10, p90] (nominal 80).
WITH scored AS (
    SELECT f.model_name,
           f.branch_id,
           s.category,
           f.horizon_day,
           CAST(d.observed_sales_qty AS DOUBLE)                                  AS actual,
           f.p10,
           f.p50,
           f.p90
    FROM forecasts AS f
    JOIN forecast_runs AS r ON r.run_id = f.run_id AND r.run_kind = 'backtest'
    JOIN daily_sales AS d
      ON d.branch_id = f.branch_id AND d.sku_id = f.sku_id AND d.sale_date = f.target_date
    JOIN skus AS s ON s.sku_id = f.sku_id
    WHERE NOT d.stockout_flag
      AND (CAST($run_id AS VARCHAR) IS NULL OR f.run_id = $run_id)
)
SELECT model_name,
       CASE WHEN GROUPING(branch_id) = 0 THEN 'branch'
            WHEN GROUPING(category) = 0 THEN 'category'
            WHEN GROUPING(horizon_day) = 0 THEN 'horizon'
            ELSE 'overall' END                                                   AS dimension,
       COALESCE(branch_id, category, CAST(horizon_day AS VARCHAR), 'all')        AS dimension_value,
       COUNT(*)                                                                  AS n_obs,
       ROUND(100.0 * SUM(ABS(actual - p50)) / NULLIF(SUM(actual), 0), 3)        AS wape_pct,
       ROUND(100.0 * (SUM(p50) - SUM(actual)) / NULLIF(SUM(actual), 0), 3)      AS bias_pct,
       ROUND(AVG(GREATEST(0.9 * (actual - p90), (0.9 - 1.0) * (actual - p90))), 4)
                                                                                 AS pinball_p90,
       ROUND(100.0 * AVG(CASE WHEN actual <= p90 THEN 1.0 ELSE 0.0 END), 3)      AS coverage_p90_pct,
       ROUND(100.0 * AVG(CASE WHEN actual BETWEEN p10 AND p90 THEN 1.0 ELSE 0.0 END), 3)
                                                                                 AS interval_coverage_p10_p90_pct
FROM scored
GROUP BY GROUPING SETS ((model_name), (model_name, branch_id), (model_name, category),
                        (model_name, horizon_day))
ORDER BY model_name, dimension, branch_id, category, horizon_day;


-- name: operations_kpis
-- Window KPIs per branch plus an all-branch total row (ROLLUP).
SELECT COALESCE(v.branch_id, 'ALL')                                              AS branch_id,
       GROUPING(v.branch_id) = 1                                                 AS is_total,
       COUNT(*)                                                                  AS sku_days,
       CAST(SUM(v.observed_sales_qty * v.selling_price) AS BIGINT)               AS revenue_idr,
       ROUND(100.0 * AVG(CASE WHEN v.stockout_flag THEN 1.0 ELSE 0.0 END), 3)    AS stockout_rate_pct,
       CAST(ROUND(SUM(v.est_lost_units * v.selling_price)) AS BIGINT)            AS est_lost_sales_idr,
       CAST(SUM(v.waste_qty * v.unit_cost) AS BIGINT)                            AS waste_cost_idr,
       ROUND(100.0 * SUM(CASE WHEN v.is_perishable THEN v.waste_qty ELSE 0 END)
             / NULLIF(SUM(CASE WHEN v.is_perishable
                               THEN v.waste_qty + v.observed_sales_qty ELSE 0 END), 0), 3)
                                                                                 AS waste_rate_pct
FROM v_daily_inventory_metrics AS v
WHERE v.sale_date BETWEEN $start_date AND $end_date
  AND (CAST($branch_id AS VARCHAR) IS NULL OR v.branch_id = $branch_id)
GROUP BY ROLLUP (v.branch_id)
ORDER BY is_total, branch_id;
