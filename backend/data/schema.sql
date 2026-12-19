-- =============================================================================
-- ParLine relational schema
-- Dialect: DuckDB (tested on DuckDB 2.x), written in a PostgreSQL-portable subset.
-- =============================================================================
--
-- DATA PROVENANCE
--   Every row in this database is deterministic SIMULATED data produced by
--   backend/data/data_pipeline.py from a fixed random seed. The chain, branches,
--   products, users and sales are fictional. Nothing here describes a real
--   business, store, customer or employee.
--
-- CONVENTIONS
--   * Money is stored as BIGINT whole rupiah (IDR has no minor unit in practice).
--   * Business dates (sale_date, target_date, ...) are DATE values in the chain's
--     local business calendar (Asia/Jakarta, UTC+7).
--   * Event timestamps are TIMESTAMP values in UTC (naive). The API serialises
--     them as ISO-8601 with a trailing 'Z'.
--   * Status vocabularies are enforced with CHECK constraints so the API, the
--     mobile app and the database share one set of values.
--
-- POSTGRESQL COMPATIBILITY NOTES
--   * Types used: VARCHAR, INTEGER, BIGINT, BOOLEAN, DATE, TIMESTAMP,
--     DOUBLE PRECISION, JSON, UUID. All exist in PostgreSQL 14+.
--     Recommended upgrades when porting: JSON -> JSONB, TIMESTAMP -> TIMESTAMPTZ.
--   * Surrogate keys use CREATE SEQUENCE + DEFAULT nextval('...'), which both
--     engines accept. (PostgreSQL alternative: GENERATED ALWAYS AS IDENTITY.)
--   * DuckDB does not support ON DELETE CASCADE. The domain never deletes rows:
--     events are append-only and documents change by status transitions.
--   * DuckDB cannot UPDATE a row that a FOREIGN KEY references. The only parent
--     row that changes after insert is purchase_orders (status transitions), so
--     po_items.po_id is enforced by the service layer instead (see po_items).
--     PostgreSQL has no such limit: declare that foreign key when porting.
--   * DuckDB needs no secondary indexes for analytical scans (zone maps).
--     Recommended PostgreSQL indexes are listed at the end of this file.
--   * Concurrency: DuckDB allows one writer process. The FastAPI service owns
--     the single read-write connection. PostgreSQL removes that limit unchanged.
--
-- REBUILD
--   data_pipeline.py builds a fresh database file from this script and swaps it
--   in atomically, so seeding is idempotent and never leaves a half-built file.
--   Every statement here uses IF NOT EXISTS / OR REPLACE and can be re-run safely.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- Sequences (surrogate keys)
-- -----------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS seq_users                START 1;
CREATE SEQUENCE IF NOT EXISTS seq_stock_count_events   START 1;
CREATE SEQUENCE IF NOT EXISTS seq_forecasts            START 1;
CREATE SEQUENCE IF NOT EXISTS seq_purchase_orders      START 1001;
CREATE SEQUENCE IF NOT EXISTS seq_po_items             START 1;
CREATE SEQUENCE IF NOT EXISTS seq_audit_logs           START 1;


-- -----------------------------------------------------------------------------
-- 1. Provenance: one row that states, in data, that this dataset is simulated.
--    The API, dashboard and reports read this row for their disclosure banners.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS data_provenance (
    dataset_id           VARCHAR      PRIMARY KEY,          -- e.g. 'parline-sim-v1'
    is_simulated         BOOLEAN      NOT NULL CHECK (is_simulated),
    generator            VARCHAR      NOT NULL,             -- 'backend/data/data_pipeline.py'
    generator_version    VARCHAR      NOT NULL,
    random_seed          INTEGER      NOT NULL,
    history_start_date   DATE         NOT NULL,
    history_end_date     DATE         NOT NULL,
    business_as_of_date  DATE         NOT NULL,             -- "today" in the demo: day after history ends
    n_branches           INTEGER      NOT NULL CHECK (n_branches > 0),
    n_skus               INTEGER      NOT NULL CHECK (n_skus > 0),
    currency             VARCHAR      NOT NULL DEFAULT 'IDR',
    timezone             VARCHAR      NOT NULL DEFAULT 'Asia/Jakarta',
    disclaimer           VARCHAR      NOT NULL,
    generated_at         TIMESTAMP    NOT NULL,
    CHECK (history_end_date > history_start_date),
    CHECK (business_as_of_date > history_end_date)
);


-- -----------------------------------------------------------------------------
-- 2. Master data
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS branches (
    branch_id     VARCHAR   PRIMARY KEY,                     -- 'BR01'..'BR05'
    name          VARCHAR   NOT NULL UNIQUE,                 -- fictional, e.g. 'Central Plaza'
    area_code     VARCHAR   NOT NULL,                        -- all demo branches: 'AREA-1'
    store_format  VARCHAR   NOT NULL
                  CHECK (store_format IN ('office', 'campus', 'transit', 'mall', 'residential')),
    city_label    VARCHAR   NOT NULL,                        -- fictional label, never a real address
    opened_on     DATE      NOT NULL,
    is_active     BOOLEAN   NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS users (
    user_id        INTEGER    PRIMARY KEY DEFAULT nextval('seq_users'),
    username       VARCHAR    NOT NULL UNIQUE,
    display_name   VARCHAR    NOT NULL,
    role           VARCHAR    NOT NULL CHECK (role IN ('branch_staff', 'area_manager')),
    branch_id      VARCHAR    REFERENCES branches (branch_id),  -- NULL = every branch in area_code
    area_code      VARCHAR    NOT NULL,
    -- Format: 'scrypt$<n>$<r>$<p>$<salt_b64>$<hash_b64>' produced by hashlib.scrypt.
    password_hash  VARCHAR    NOT NULL,
    is_demo        BOOLEAN    NOT NULL DEFAULT TRUE,
    is_active      BOOLEAN    NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (role = 'area_manager' OR branch_id IS NOT NULL),
    CHECK (password_hash LIKE 'scrypt$%')
);

CREATE TABLE IF NOT EXISTS skus (
    sku_id           VARCHAR   PRIMARY KEY,                  -- 'SKU001'..'SKU050'
    name             VARCHAR   NOT NULL,
    category         VARCHAR   NOT NULL
                     CHECK (category IN ('bakery', 'ready_meals', 'chilled_dairy',
                                         'beverages', 'snacks', 'pantry', 'household')),
    is_perishable    BOOLEAN   NOT NULL,
    shelf_life_days  INTEGER   NOT NULL CHECK (shelf_life_days > 0),
    unit             VARCHAR   NOT NULL,                     -- 'pcs', 'bottle', 'pack', ...
    unit_cost        BIGINT    NOT NULL CHECK (unit_cost > 0),       -- IDR
    selling_price    BIGINT    NOT NULL CHECK (selling_price > 0),   -- IDR
    min_order_qty    INTEGER   NOT NULL CHECK (min_order_qty >= 1),
    lead_time_days   INTEGER   NOT NULL CHECK (lead_time_days BETWEEN 1 AND 14),
    -- EAN-13 in the GS1 restricted-circulation range (prefixes 200-299), so a
    -- fictional barcode can never collide with a real retail product.
    barcode          VARCHAR   NOT NULL UNIQUE
                     CHECK (length(barcode) = 13 AND substr(barcode, 1, 1) = '2'),
    is_active        BOOLEAN   NOT NULL DEFAULT TRUE,
    CHECK (selling_price > unit_cost),
    -- Domain rule: perishables live 2-5 days, non-perishables 30+ days.
    CHECK ((is_perishable AND shelf_life_days BETWEEN 2 AND 5)
           OR (NOT is_perishable AND shelf_life_days >= 30))
);

-- Calendar facts that are known in advance (legitimate forecasting features).
-- Covers the full history plus the forecast horizon.
CREATE TABLE IF NOT EXISTS calendar_days (
    cal_date      DATE      PRIMARY KEY,
    day_of_week   INTEGER   NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),   -- ISO 8601: 1 = Monday
    is_weekend    BOOLEAN   NOT NULL,
    is_payday     BOOLEAN   NOT NULL,       -- payday window: 25th of a month through the 2nd of the next
    is_holiday    BOOLEAN   NOT NULL,
    holiday_name  VARCHAR,                  -- generic label, e.g. 'Eid al-Fitr (approx.)'
    season_label  VARCHAR,                  -- e.g. 'ramadan', 'year_end'; NULL otherwise
    CHECK (is_holiday OR holiday_name IS NULL)
);


-- -----------------------------------------------------------------------------
-- 3. Observable operational history (what a real POS / back office would know)
-- -----------------------------------------------------------------------------
-- Daily inventory flow per branch x SKU. Recorded sales are CENSORED: they can
-- never exceed available stock, exactly like real point-of-sale data.
CREATE TABLE IF NOT EXISTS daily_sales (
    sale_date           DATE      NOT NULL,
    branch_id           VARCHAR   NOT NULL REFERENCES branches (branch_id),
    sku_id              VARCHAR   NOT NULL REFERENCES skus (sku_id),
    opening_stock_qty   INTEGER   NOT NULL CHECK (opening_stock_qty >= 0),
    received_qty        INTEGER   NOT NULL CHECK (received_qty >= 0),
    observed_sales_qty  INTEGER   NOT NULL CHECK (observed_sales_qty >= 0),
    waste_qty           INTEGER   NOT NULL CHECK (waste_qty >= 0),      -- discarded at expiry, end of day
    closing_stock_qty   INTEGER   NOT NULL CHECK (closing_stock_qty >= 0),
    stockout_flag       BOOLEAN   NOT NULL,   -- all available units sold (observable, no latent info)
    is_payday           BOOLEAN   NOT NULL,   -- denormalised from calendar_days
    is_holiday          BOOLEAN   NOT NULL,   -- denormalised from calendar_days
    PRIMARY KEY (sale_date, branch_id, sku_id),
    -- Inventory flow must balance every day.
    CHECK (closing_stock_qty = opening_stock_qty + received_qty - observed_sales_qty - waste_qty),
    CHECK (NOT stockout_flag OR closing_stock_qty = 0)
);


-- -----------------------------------------------------------------------------
-- 4. SIMULATION GROUND TRUTH (diagnostics only)
-- -----------------------------------------------------------------------------
-- Uncensored latent demand exists only because the data is simulated. It lives
-- in this separate table so that it cannot leak into forecasting features by
-- accident: feature building, model fitting, calibration and the API never read
-- it (enforced by tests/test_forecasting.py). Its only uses are evaluation-only:
-- validating the generator, measuring how well observable-data estimates (for
-- example the lost-sales estimate in sql_queries.sql) recover the truth, and
-- costing each model's reorder policy in forecasting.py's labelled cost replay.
CREATE TABLE IF NOT EXISTS sim_diagnostics (
    sale_date          DATE              NOT NULL,
    branch_id          VARCHAR           NOT NULL,
    sku_id             VARCHAR           NOT NULL,
    expected_demand    DOUBLE PRECISION  NOT NULL CHECK (expected_demand >= 0),  -- latent mean rate
    latent_demand_qty  INTEGER           NOT NULL CHECK (latent_demand_qty >= 0), -- uncensored draw
    lost_sales_qty     INTEGER           NOT NULL CHECK (lost_sales_qty >= 0),    -- latent - observed
    PRIMARY KEY (sale_date, branch_id, sku_id)
);


-- -----------------------------------------------------------------------------
-- 5. Current inventory + offline stock-count sync
-- -----------------------------------------------------------------------------
-- One CURRENT row per branch x SKU. `version` is the optimistic-concurrency
-- token: every accepted stock count increments it, and a client must send the
-- version it last saw (base_version). History lives in daily_sales and
-- stock_count_events.
CREATE TABLE IF NOT EXISTS inventory_snapshots (
    branch_id             VARCHAR    NOT NULL REFERENCES branches (branch_id),
    sku_id                VARCHAR    NOT NULL REFERENCES skus (sku_id),
    on_hand_qty           INTEGER    NOT NULL CHECK (on_hand_qty >= 0),
    on_order_qty          INTEGER    NOT NULL DEFAULT 0 CHECK (on_order_qty >= 0),  -- approved, not yet received
    earliest_expiry_date  DATE,                 -- NULL for non-perishables or zero stock
    expiring_soon_qty     INTEGER    NOT NULL DEFAULT 0 CHECK (expiring_soon_qty >= 0),  -- expires within 48 h
    version               INTEGER    NOT NULL DEFAULT 1 CHECK (version >= 1),
    source                VARCHAR    NOT NULL CHECK (source IN ('simulation', 'stock_count')),
    updated_at            TIMESTAMP  NOT NULL,
    updated_by            INTEGER    REFERENCES users (user_id),
    PRIMARY KEY (branch_id, sku_id),
    CHECK (expiring_soon_qty <= on_hand_qty)
);

-- Every stock count that reaches the server, keyed by the device-generated
-- client_event_id (idempotency key). Persisted rows are 'accepted' or
-- 'conflict'. A replay of a known client_event_id never inserts a second row
-- (UNIQUE): the API answers 'duplicate' and increments replay_count. The
-- 'duplicate' value stays in the CHECK list so the database, API and app share
-- one status vocabulary.
CREATE TABLE IF NOT EXISTS stock_count_events (
    event_id                    BIGINT     PRIMARY KEY DEFAULT nextval('seq_stock_count_events'),
    client_event_id             UUID       NOT NULL UNIQUE,
    branch_id                   VARCHAR    NOT NULL REFERENCES branches (branch_id),
    sku_id                      VARCHAR    NOT NULL REFERENCES skus (sku_id),
    user_id                     INTEGER    NOT NULL REFERENCES users (user_id),
    device_id                   VARCHAR,
    counted_qty                 INTEGER    NOT NULL CHECK (counted_qty >= 0),
    base_version                INTEGER    NOT NULL CHECK (base_version >= 1),
    server_version_at_receipt   INTEGER    NOT NULL CHECK (server_version_at_receipt >= 1),
    resulting_version           INTEGER,   -- set only when accepted
    status                      VARCHAR    NOT NULL
                                CHECK (status IN ('accepted', 'duplicate', 'conflict')),
    resolution                  VARCHAR    CHECK (resolution IN ('keep_mine')),
    supersedes_client_event_id  UUID,      -- the conflicted event a 'keep_mine' retry replaces
    counted_at                  TIMESTAMP  NOT NULL,   -- device clock, UTC
    received_at                 TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    replay_count                INTEGER    NOT NULL DEFAULT 0 CHECK (replay_count >= 0),
    last_replayed_at            TIMESTAMP,
    note                        VARCHAR,
    CHECK ((status = 'accepted') = (resulting_version IS NOT NULL)),
    CHECK ((resolution IS NULL) = (supersedes_client_event_id IS NULL))
);


-- -----------------------------------------------------------------------------
-- 6. Forecasts (backtest + production)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS forecast_runs (
    run_id             VARCHAR    PRIMARY KEY,   -- e.g. 'backtest-20261130', 'production-20261201'
    run_kind           VARCHAR    NOT NULL CHECK (run_kind IN ('backtest', 'production')),
    train_end_date     DATE       NOT NULL,      -- last date whose actuals the models could see
    calibration_start  DATE,                     -- conformal calibration window (never the test window)
    calibration_end    DATE,
    params_json        JSON,
    created_at         TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (calibration_end IS NULL OR calibration_end <= train_end_date)
);

-- Daily quantile forecasts. Model variants:
--   seasonal_naive     same weekday last week (+ empirical residual band)
--   auto_ets           statsmodels exponential smoothing with model-based intervals
--   lgbm_quantile_raw  LightGBM quantile regression, uncalibrated
--   lgbm_error_buffer  LightGBM p50 +/- a simple training-error buffer (uncalibrated)
--   lgbm_conformal     LightGBM quantiles + split-conformal calibration
-- DuckDB limitation: a parent row cannot be deleted in the same transaction that
-- deletes the child rows referencing it. forecasting.py replaces every run in ONE
-- transaction (delete forecasts, delete runs, insert both), so forecasts.run_id is
-- NOT declared as a foreign key. forecasting.write_database only writes run_ids it
-- inserts in that transaction, and tests/test_forecasting.py checks for orphans.
-- On PostgreSQL, restore it: run_id VARCHAR NOT NULL REFERENCES forecast_runs (run_id).
CREATE TABLE IF NOT EXISTS forecasts (
    forecast_id   BIGINT            PRIMARY KEY DEFAULT nextval('seq_forecasts'),
    run_id        VARCHAR           NOT NULL,   -- forecast_runs.run_id (see note above)
    model_name    VARCHAR           NOT NULL
                  CHECK (model_name IN ('seasonal_naive', 'auto_ets', 'lgbm_quantile_raw',
                                        'lgbm_error_buffer', 'lgbm_conformal')),
    branch_id     VARCHAR           NOT NULL REFERENCES branches (branch_id),
    sku_id        VARCHAR           NOT NULL REFERENCES skus (sku_id),
    origin_date   DATE              NOT NULL,   -- forecast cutoff: last observed day
    target_date   DATE              NOT NULL,
    horizon_day   INTEGER           NOT NULL CHECK (horizon_day BETWEEN 1 AND 30),
    p10           DOUBLE PRECISION  NOT NULL CHECK (p10 >= 0),
    p50           DOUBLE PRECISION  NOT NULL,
    p90           DOUBLE PRECISION  NOT NULL,
    created_at    TIMESTAMP         NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (run_id, model_name, branch_id, sku_id, origin_date, target_date),
    CHECK (target_date > origin_date),           -- no forecast may target its own past
    CHECK (p10 <= p50 AND p50 <= p90)            -- quantiles must not cross
);


-- -----------------------------------------------------------------------------
-- 7. Purchase orders + human override audit trail
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS purchase_orders (
    po_id            BIGINT            PRIMARY KEY DEFAULT nextval('seq_purchase_orders'),
    branch_id        VARCHAR           NOT NULL REFERENCES branches (branch_id),
    status           VARCHAR           NOT NULL DEFAULT 'draft'
                     CHECK (status IN ('draft', 'approved', 'rejected')),
    decision         VARCHAR           CHECK (decision IN ('approve', 'modify', 'reject')),
    decision_reason  VARCHAR,          -- override_reason from the decision request
    horizon_days     INTEGER           NOT NULL CHECK (horizon_days BETWEEN 1 AND 14),
    service_level    DOUBLE PRECISION  NOT NULL CHECK (service_level BETWEEN 0.5 AND 0.99),
    forecast_run_id  VARCHAR           REFERENCES forecast_runs (run_id),
    created_by       INTEGER           NOT NULL REFERENCES users (user_id),
    created_at       TIMESTAMP         NOT NULL DEFAULT CURRENT_TIMESTAMP,
    decided_by       INTEGER           REFERENCES users (user_id),
    decided_at       TIMESTAMP,
    CHECK ((status = 'draft') = (decision IS NULL)),
    CHECK ((status = 'rejected') = (decision = 'reject')),
    CHECK ((decision IS NULL) = (decided_at IS NULL)),
    -- 'modify' and 'reject' always carry a non-empty reason.
    CHECK (decision IS NULL OR decision = 'approve'
           OR length(trim(coalesce(decision_reason, ''))) > 0)
);

-- DuckDB limitation: a row referenced by a FOREIGN KEY cannot be UPDATEd, even
-- on non-key columns (DuckDB rewrites the update as delete + insert). Because
-- purchase_orders rows change status, po_items.po_id is NOT declared as a
-- foreign key here. po_service.py only inserts items inside the transaction that
-- creates their PO, and tests/test_api.py checks for orphans. On PostgreSQL,
-- restore it: po_id BIGINT NOT NULL REFERENCES purchase_orders (po_id).
CREATE TABLE IF NOT EXISTS po_items (
    po_item_id           BIGINT            PRIMARY KEY DEFAULT nextval('seq_po_items'),
    po_id                BIGINT            NOT NULL,
    sku_id               VARCHAR           NOT NULL REFERENCES skus (sku_id),
    recommended_qty      INTEGER           NOT NULL CHECK (recommended_qty >= 0),
    approved_qty         INTEGER           CHECK (approved_qty >= 0),   -- NULL until decided
    override_reason      VARCHAR,          -- required whenever approved_qty differs from recommended_qty
    unit_cost            BIGINT            NOT NULL CHECK (unit_cost > 0),   -- IDR snapshot at draft time
    p10_demand           DOUBLE PRECISION  NOT NULL,   -- horizon totals at draft time
    p50_demand           DOUBLE PRECISION  NOT NULL,
    p90_demand           DOUBLE PRECISION  NOT NULL,
    on_hand_at_draft     INTEGER           NOT NULL CHECK (on_hand_at_draft >= 0),
    waste_cap_applied    BOOLEAN           NOT NULL,
    explainability_json  JSON              NOT NULL,  -- snapshot of the "Why this number?" object
    UNIQUE (po_id, sku_id),
    CHECK (approved_qty IS NULL OR approved_qty = recommended_qty
           OR length(trim(coalesce(override_reason, ''))) > 0)
);

CREATE TABLE IF NOT EXISTS audit_logs (
    audit_id       BIGINT     PRIMARY KEY DEFAULT nextval('seq_audit_logs'),
    occurred_at    TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actor_user_id  INTEGER    NOT NULL REFERENCES users (user_id),
    actor_role     VARCHAR    NOT NULL CHECK (actor_role IN ('branch_staff', 'area_manager')),
    action         VARCHAR    NOT NULL
                   CHECK (action IN ('po.create', 'po.approve', 'po.modify', 'po.reject',
                                     'stock_count.keep_mine')),
    entity_type    VARCHAR    NOT NULL CHECK (entity_type IN ('purchase_order', 'inventory_snapshot')),
    entity_id      VARCHAR    NOT NULL,
    reason         VARCHAR,
    before_json    JSON,
    after_json     JSON,
    request_id     VARCHAR,
    CHECK (action NOT IN ('po.modify', 'po.reject', 'stock_count.keep_mine')
           OR length(trim(coalesce(reason, ''))) > 0)
);


-- -----------------------------------------------------------------------------
-- 8. Analytical view: observable daily metrics + lost-sales estimate
-- -----------------------------------------------------------------------------
-- Lost sales are estimated from OBSERVABLE data only, the way a real analyst
-- would have to. A stockout day means demand D reached the units available c.
-- The naive "typical demand minus sales" is biased towards zero (shelves run
-- out precisely on high-demand days), so the view uses the conditional
-- expectation under a normal approximation:
--     E[D - c | D >= c] = m + s * lambda(z) - c,   z = (c - m) / s
-- where m is the same-weekday mean of the previous four weeks (fallback: the
-- 28-day mean), s is the 28-day standard deviation, and lambda is the inverse
-- Mills ratio phi(z) / (1 - Phi(z)). Censored days stay in m and s as lower
-- bounds: dropping them keeps only low-demand days and biases m further down.
-- The estimate is still conservative. lost_sales_estimate_validation measures
-- how much of the simulated truth it recovers.
-- DuckDB has no erf(), so 1 - Phi(z) uses the Abramowitz-Stegun 7.1.26 erfc
-- polynomial (|error| < 1.5e-7). For z >= 0 the exp terms cancel, leaving
-- lambda = sqrt(2/pi) / P(t), which stays stable deep in the tail.
-- sql_queries.sql builds the branch-loss, KPI and estimate-validation queries
-- on top of this single definition. The view reads no simulation ground truth.
CREATE OR REPLACE VIEW v_daily_inventory_metrics AS
WITH base AS (
    SELECT d.sale_date,
           d.branch_id,
           d.sku_id,
           s.category,
           s.is_perishable,
           s.selling_price,
           s.unit_cost,
           d.observed_sales_qty,
           d.received_qty,
           d.waste_qty,
           d.closing_stock_qty,
           d.stockout_flag,
           AVG(d.observed_sales_qty) OVER (
               PARTITION BY d.branch_id, d.sku_id, EXTRACT(ISODOW FROM d.sale_date)
               ORDER BY d.sale_date
               ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING)                AS dow_baseline_qty,
           AVG(d.observed_sales_qty) OVER (
               PARTITION BY d.branch_id, d.sku_id
               ORDER BY d.sale_date
               ROWS BETWEEN 28 PRECEDING AND 1 PRECEDING)               AS recent_baseline_qty,
           STDDEV_SAMP(d.observed_sales_qty) OVER (
               PARTITION BY d.branch_id, d.sku_id
               ORDER BY d.sale_date
               ROWS BETWEEN 28 PRECEDING AND 1 PRECEDING)               AS recent_sd_qty,
           LAG(d.stockout_flag) OVER (
               PARTITION BY d.branch_id, d.sku_id
               ORDER BY d.sale_date)                                    AS prev_day_stockout
    FROM daily_sales AS d
    JOIN skus AS s ON s.sku_id = d.sku_id
),
censoring AS (
    SELECT base.*,
           COALESCE(dow_baseline_qty, recent_baseline_qty)              AS demand_mean_est,
           CASE WHEN stockout_flag AND recent_sd_qty > 0
                THEN (observed_sales_qty - COALESCE(dow_baseline_qty, recent_baseline_qty))
                     / recent_sd_qty
           END                                                          AS z_cut
    FROM base
),
tail AS (
    SELECT censoring.*,
           1.0 / (1.0 + 0.3275911 * ABS(z_cut) / sqrt(2.0))             AS erfc_t
    FROM censoring
),
mills AS (
    SELECT tail.*,
           erfc_t * (0.254829592 + erfc_t * (-0.284496736 + erfc_t * (1.421413741
               + erfc_t * (-1.453152027 + erfc_t * 1.061405429))))      AS erfc_poly
    FROM tail
),
estimated AS (
    SELECT mills.*,
           CASE WHEN z_cut IS NULL THEN NULL
                WHEN z_cut >= 0 THEN sqrt(2.0 / pi()) / erfc_poly
                ELSE (exp(-0.5 * z_cut * z_cut) / sqrt(2.0 * pi()))
                     / (1.0 - 0.5 * erfc_poly * exp(-0.5 * z_cut * z_cut))
           END                                                          AS inverse_mills
    FROM mills
)
SELECT sale_date, branch_id, sku_id, category, is_perishable, selling_price, unit_cost,
       observed_sales_qty, received_qty, waste_qty, closing_stock_qty, stockout_flag,
       demand_mean_est, recent_sd_qty,
       CASE WHEN NOT stockout_flag OR demand_mean_est IS NULL THEN 0
            WHEN inverse_mills IS NULL THEN GREATEST(demand_mean_est - observed_sales_qty, 0)
            ELSE GREATEST(demand_mean_est + recent_sd_qty * inverse_mills - observed_sales_qty, 0)
       END                                                              AS est_lost_units,
       (stockout_flag AND NOT COALESCE(prev_day_stockout, FALSE))       AS stockout_episode_start
FROM estimated;


-- =============================================================================
-- Recommended PostgreSQL indexes (not needed by DuckDB's columnar scans)
-- =============================================================================
-- CREATE INDEX ix_daily_sales_branch_sku_date ON daily_sales (branch_id, sku_id, sale_date);
-- CREATE INDEX ix_forecasts_lookup ON forecasts (run_id, branch_id, sku_id, target_date);
-- CREATE INDEX ix_stock_count_events_branch ON stock_count_events (branch_id, received_at);
-- CREATE INDEX ix_purchase_orders_branch_status ON purchase_orders (branch_id, status);
-- CREATE INDEX ix_audit_logs_entity ON audit_logs (entity_type, entity_id, occurred_at);
