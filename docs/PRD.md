# ParLine — Product Requirements Document

| | |
|---|---|
| **Product** | ParLine: offline-first stock counting + calibrated, explainable restock recommendations |
| **Status** | v1 scope, portfolio build (solo, 4–6 weeks) |
| **Platforms** | Flutter mobile app (Android first, iOS-ready) · FastAPI backend · Streamlit executive dashboard |
| **Data** | 100 % deterministic **simulated** data for a fictional chain (see §2) |
| **Companion docs** | [`API_CONTRACT.md`](API_CONTRACT.md) · [`UX_SPEC.md`](UX_SPEC.md) · [`../backend/data/schema.sql`](../backend/data/schema.sql) |

---

## 1. Summary

Small multi-branch food and convenience retailers lose money in two opposite directions. Perishables are over-ordered and thrown away, and fast movers run out before the next delivery. Branch staff count stock on paper or on flaky connections, and area managers approve orders from gut feel because the numbers they get have no stated uncertainty.

ParLine closes that loop:

1. **Branch staff** count stock one-handed, by barcode or search. Counts are saved instantly to an on-device outbox and sync safely when the connection returns, with no lost or double-applied counts and an explicit conflict choice.
2. **The forecasting engine** produces p10/p50/p90 demand with **calibrated** uncertainty, and turns it into order quantities that respect shelf life and minimum order sizes.
3. **Area managers** see exceptions across branches sorted by money at risk. They read *why* each number was recommended and approve, modify or reject purchase orders. Every override carries a mandatory, audited reason.
4. **An executive dashboard** shows backtest accuracy, coverage calibration, SQL-driven insights and a policy simulator, so the trade-off between stockout and waste is visible in rupiah.

The guiding principle: **accessible and data-driven products are only as good as the evidence behind them.** Every metric shown is computed by code in this repository. Every claim about people waits for real usability sessions.

---

## 2. Context, provenance and honesty rules

- **Fictional chain.** It is a generic coffee, bakery and convenience chain with **5 branches** and **50 SKUs**, priced in **IDR**. Branch names (Central Plaza, Campus Corner, Station Hub, Riverside Mall, Hillside Residence), city labels, products and users are invented. The project is not tied to any real or private business.
- **Simulated data.** `backend/data/data_pipeline.py` generates 24 months of daily data (2024-12-01 → 2026-11-30) from a fixed seed. The demo's "today" is `2026-12-01`, which is stored in `data_provenance.business_as_of_date`. It is not taken from the system clock, so every run is reproducible.
- **Metrics provenance.** Forecast and backtest numbers in the README, case study, dashboard and app come **only** from `backend/artifacts/metrics.json`, which `backend/data/forecasting.py` writes. No number is typed by hand.
- **Human-research placeholders.** SUS scores, task success, timings, participant counts and before/after revisions stay `[TO_BE_MEASURED]` / `[N participants]` until real sessions happen (UX_SPEC §12).
- **Visible disclosure.** The login screen, settings, dashboard banner, generated reports and API (`provenance`, `is_demo`) all state that the data is simulated and the accounts are demo accounts.

---

## 3. Personas

### P1 — Rina, branch shift lead (Branch Staff)
- Opens the branch at 06:00. Counts bakery and chilled items before the morning delivery, often with one hand while the other holds a tray.
- Store Wi-Fi drops in the back room and chiller area, so she has learned not to trust "Saved?" spinners.
- Bilingual. She prefers Indonesian UI but recognises English product names.
- **Needs:** count fast, never lose a count, know what's about to expire or run out this shift.

### P2 — Dimas, area manager (Area Manager)
- Oversees 5 branches. Approves purchase orders each morning, usually on his phone between visits.
- Gets blamed for both waste and empty shelves. He distrusts "black box" numbers.
- **Needs:** see which branch needs attention first and why. Override a recommendation with context and leave an audit trail. Know how much to trust the model.

### P3 — Executive or recruiter reviewing the dashboard (secondary)
- Wants a one-page answer: what are we losing, where, and what should we do. The analysis must show its methods.

---

## 4. Goals and non-goals

### Goals
| ID | Goal |
|---|---|
| G1 | Zero silent data loss for offline stock counts. Every count ends as synced, or as an explicit conflict decision. |
| G2 | Recommendations come with calibrated uncertainty. The p90 bound should cover about 90 % of actual demand in backtests, measured, not assumed. |
| G3 | Recommendations are explainable in plain language, in EN and ID, in at most 3 reasons. |
| G4 | Perishable orders never exceed expected sell-through before expiry. |
| G5 | Every human override of a recommendation is reasoned and auditable. |
| G6 | WCAG 2.2 AA-level accessibility for the mobile UI (contrast, targets, non-colour status, text scaling to 1.3×). |
| G7 | Recruiters can evaluate the mobile app without running a backend (Demo/Offline Mock Mode). |

### Non-goals (v1)
- Real POS, ERP or supplier integrations. Payments. Multi-tenant SaaS.
- Supplier management, receiving workflows, transfers between branches.
- Dark mode. It is specified as a later token set, but v1 is light-mode high-contrast only.
- Push notifications. Alerts are in-app on open and on sync.
- Promotions and price-elasticity modelling.
- Real-time multi-writer database scale. DuckDB is single-writer, and the PostgreSQL port path is documented in `schema.sql`.

---

## 5. User stories and acceptance criteria

### Branch Staff
| ID | Story | Acceptance criteria |
|---|---|---|
| US-S1 | As staff I see this shift's alerts (critical, low, expiring) the moment I open the app. | Home shows counts per status and the top 5 urgent SKUs from the cache when offline, with "last updated" time. |
| US-S2 | As staff I scan a barcode to open the count sheet for that SKU. | A recognised EAN-13 opens the count sheet in ≤ 1 tap. An unknown code shows "Not found" with manual search prefilled. |
| US-S3 | As staff I can count without a camera. | If camera permission is denied or unavailable, manual search is offered immediately with a path to Settings. Nothing blocks counting. |
| US-S4 | As staff my count is saved even with no connection. | Saving writes to `sync_outbox` before any network call. The offline banner shows the queued count. Restarting the app keeps the queue. |
| US-S5 | As staff I can force a sync and see what happened. | "Sync now" runs immediately. Results show synced / conflict / failed counts. Failures retry with exponential backoff. |
| US-S6 | As staff I resolve a conflict when someone else counted the same item. | The conflict sheet shows my count vs. the server count, who changed it and when. "Keep mine" re-submits against the new version. "Accept server" updates my cache. |
| US-S7 | As staff I see items expiring within 48 h so I can mark them down or move them forward. | Expiry list sorted by expiry date, then quantity, with an empty state when nothing is expiring. |

### Area Manager
| ID | Story | Acceptance criteria |
|---|---|---|
| US-M1 | As a manager I see branches sorted by urgency. | Overview sorted by the larger of stockout risk and expiry risk in IDR, with counts per status per branch. |
| US-M2 | As a manager I see a SKU forecast with its uncertainty. | Chart shows 28-day history, a p50 line, a shaded p10–p90 band and a current-stock reference line, plus a text summary for screen readers. |
| US-M3 | As a manager I can ask "Why this number?". | Shows baseline, weekday lift, payday/holiday flag, trend, waste-cap flag and the top 3 reasons in plain language. |
| US-M4 | As a manager I approve, modify or reject a PO draft. | Modify and reject require a non-empty reason (UI and API). Decisions write `audit_logs`. Approving above the shelf-life cap shows a warning. |
| US-M5 | As a manager I know how far to trust the model. | The transparency panel shows MASE, WAPE, p90 pinball loss, p90 coverage vs. the 90 % target, and a calibrated vs. uncalibrated comparison, all from `metrics.json`, with the backtest design stated. |
| US-M6 | As a manager I can see the impact of service level on cost (dashboard). | The simulator shows expected stockout vs. waste cost in IDR for 80/85/90/95 % service and several cost ratios. |

---

## 6. Functional requirements

### 6.1 Data simulation and storage (`backend/data`)
| ID | Requirement |
|---|---|
| FR-D1 | `schema.sql` defines the 14 tables (users, branches, skus, calendar_days, daily_sales, sim_diagnostics, inventory_snapshots, stock_count_events, forecast_runs, forecasts, purchase_orders, po_items, audit_logs, data_provenance) with CHECK constraints for every domain rule. |
| FR-D2 | The generator uses a fixed seed. It produces 730 days × 5 branches × 50 SKUs = 182,500 `daily_sales` rows. Re-running gives identical rows and never duplicates them (drop and rebuild). |
| FR-D3 | SKU mix: 25 perishables (shelf life 2–5 days: bakery, ready meals, chilled dairy and drinks) and 25 non-perishables (30+ days: packaged beverages, snacks, pantry, household). Barcodes are valid EAN-13s in the GS1 200–299 restricted range. |
| FR-D4 | Demand effects: branch format (office, campus, transit, mall, residential), day-of-week profile, payday window (25th–2nd), holiday and seasonal peaks (approximate Indonesian calendar: year-end, Eid al-Fitr with Ramadan shift, Independence Day, Chinese New Year), slow trend and noise (negative binomial). |
| FR-D5 | Inventory is simulated by a deliberately imperfect replenishment heuristic. Recorded sales are **censored** at available stock (`stockout_flag`). Perishables are FIFO with expiry, and units are written off as `waste_qty`. |
| FR-D6 | Latent demand is written only to `sim_diagnostics`. Feature code must never read it, and a test enforces this. |
| FR-D7 | Demo users have scrypt-hashed passwords (stdlib `hashlib.scrypt`) and `is_demo = TRUE`. The demo password comes from `DEMO_USER_PASSWORD`. |
| FR-D8 | `sql_queries.sql` holds five named analytical queries using CTEs and window functions (`LAG`, moving averages, `NTILE`, running totals): (1) ABC-XYZ segmentation, (2) stockout rate and estimated lost sales (IDR) by branch from observable data only, using a censored-demand estimate E[D − c | D ≥ c] (normal approximation, inverse Mills ratio) that is validated against simulator truth by a diagnostic query, (3) perishable waste and expiry-risk cost (IDR), (4) demand anomaly flags (rolling z-score), (5) forecast accuracy by branch, category and horizon. A Python runner executes them by name, and tests assert their invariants. |

### 6.2 Forecasting and calibration (`backend/data/forecasting.py`)
| ID | Requirement |
|---|---|
| FR-F1 | **Rolling-origin backtest.** Several chronological origins (14-day spacing, 14-day test horizon, plus a 30-day horizon variant). Every feature uses only data up to its origin, and a test proves no feature row uses a date after its origin. |
| FR-F2 | **Models.** (a) Seasonal naive (same weekday last week). (b) AutoETS / exponential smoothing (`statsmodels`). (c) A global LightGBM quantile regression for p10/p50/p90 as a direct multi-horizon model. |
| FR-F3 | **Calibration.** Split-conformal calibration on a dedicated window **before** each test window. The test window is never used. An **uncalibrated** simple error-based buffer (p50 ± z·σ of training residuals) is reported next to it to show the difference. The multi-day totals that drive ordering are calibrated directly (quantiles do not add) on censoring-adjusted totals: observed sales plus the observable-only lost-sales estimate. |
| FR-F4 | **Metrics** written to `backend/artifacts/metrics.json` plus CSVs: MASE (scaled by in-sample seasonal-naive MAE), WAPE, p90 pinball loss, `coverage_p90_pct` (one-sided, target 90 %) and `interval_coverage_p10_p90_pct` (nominal 80 %). Accuracy is evaluated on observed sales, excluding censored stockout days, and the exclusion is reported. |
| FR-F5 | **Business cost simulation.** Each model's reorder policy is replayed over the backtest and costed in IDR: stockout as lost gross margin, waste at unit cost. Because the data is simulated, the replay uses the simulator's latent demand from `sim_diagnostics`, an evaluation-only use. That is stated wherever the number is shown. |
| FR-F6 | **Reorder logic** follows API_CONTRACT §2.2: service-level quantile of demand over the window, minus projected stock, capped by expected sell-through within shelf life for perishables, then rounded to MOQ without breaking the cap. |
| FR-F7 | **Explainability JSON** per SKU: `baseline_avg`, `weekday_lift_pct`, `holiday_or_payday_flag`, `trend_direction`, `waste_cap_applied`, `top_reasons[]` (code + params + localised message). |
| FR-F8 | **LightGBM environment guard.** On import failure (for example a missing OpenMP runtime on macOS), stop with a clear message and the install command (`brew install libomp`). Never silently swap in another model. |

### 6.3 Backend API (`backend/app`)
| ID | Requirement |
|---|---|
| FR-A1 | Endpoints, payloads and error codes exactly as in `API_CONTRACT.md`. `docs/openapi.json` is exported from the app. |
| FR-A2 | JWT (PyJWT, HS256) with `JWT_SECRET_KEY` from the environment. A dev fallback is allowed only with a startup warning log. Role checks per API_CONTRACT §1.3. |
| FR-A3 | Idempotent, version-checked batch stock-count sync (`accepted` / `duplicate` / `conflict`). |
| FR-A4 | PO lifecycle with mandatory override reasons and `audit_logs`. |
| FR-A5 | Structured JSON errors with `request_id`. No stack traces in responses. No silently swallowed exceptions. |
| FR-A6 | CORS origins from the environment. `.env.example` lists every variable. `Dockerfile` plus a root `docker-compose.yml` run the API and dashboard. |

### 6.4 Mobile app (`mobile/`)
| ID | Requirement |
|---|---|
| FR-M1 | Feature-first clean architecture (`core/` + `features/{auth,inventory,stock_count,forecasts,purchase_orders,analytics}`), Riverpod (`Notifier` / `AsyncNotifier`), strict lints. |
| FR-M2 | Dio client with an auth interceptor, timeouts, typed errors and `--dart-define=API_BASE_URL`. |
| FR-M3 | **Demo/Offline Mock Mode** toggle on login, backed by fixtures that match the API contract. |
| FR-M4 | Drift (SQLite) caches inventory and forecasts and holds the persistent `sync_outbox` (`client_event_id`, `payload_json`, `base_version`, `status` pending/syncing/synced/conflict/failed, `retry_count`, `last_error`, `created_at`). |
| FR-M5 | Sync triggers automatically on reconnect and manually via "Sync now", with exponential backoff and a conflict sheet ("Keep mine" / "Accept server"). |
| FR-M6 | `mobile_scanner` with camera permission handling and manual fallback. `fl_chart` forecast band chart. |
| FR-M7 | EN/ID live language switch (ARB). Semantics labels, 48 × 48 dp targets, AA contrast, no overflow at 1.3× text scale. |
| FR-M8 | Unit tests (outbox retry and idempotency, offline repository fallback, PO override validation) and widget tests (offline banner count, count validation, modify-with-reason sheet, 1.3× text scale). |

### 6.5 Executive dashboard (`dashboard/`)
| ID | Requirement |
|---|---|
| FR-DB1 | Sidebar: branch, category, perishable filter, target service level (80/85/90/95 %), waste-vs-stockout cost ratio, EN/ID toggle. |
| FR-DB2 | A permanent simulated-data banner. |
| FR-DB3 | Four tabs: (1) Executive summary and a one-page memo with 3 data-derived actions, (2) Backtest and coverage calibration, (3) SQL insights: ABC-XYZ, stockout/waste, anomalies, (4) Reorder policy simulator. |

---

## 7. Non-functional requirements

| Area | Requirement |
|---|---|
| Offline | Every staff flow works from the cache with no network. The outbox survives app restarts. Sync is safe to repeat. |
| Performance | Inventory list (50 SKUs) renders from cache in < 300 ms on a mid-range Android device (`[TO_BE_MEASURED]` on device). API p95 < 300 ms for list endpoints on a laptop (measured in M4). |
| Accessibility | WCAG 2.2 AA-level targets: text contrast ≥ 4.5:1, UI boundaries ≥ 3:1, 48 × 48 dp targets, status shown as colour + icon + text, screen-reader labels, 1.3× text scale without clipping. |
| Localisation | EN and ID ship in v1 and switch live without a restart. Layouts tolerate +30 % string expansion. Numbers and IDR are formatted per locale (`Rp 1.250.000` in ID, `IDR 1,250,000` in EN). |
| Security | No secrets in the repository. `.env` is ignored. Scrypt password hashing. Least-privilege role checks. Every money-affecting action is audited. |
| Reproducibility | Fixed seeds. Pinned dependencies. A fixed business date. Regenerating data and metrics gives the same results. |
| Observability | Structured logs with `request_id`. Sync results are visible to users in the Sync Log. |

---

## 8. Design foundations

The UI borrows **proven retail and B2B patterns** rather than inventing new ones. Details, tokens and the screen inventory are in [`UX_SPEC.md`](UX_SPEC.md).

- **Shopify Polaris** is the behavioural reference for merchant and retail patterns: index tables for stock lists, filters with status tabs and counts, badges with tone, banners for system status, empty states, skeleton loading, and page-level primary/secondary actions on forms like the PO review. Its content guidelines (plain, actionable, sentence case) shape the error and override copy.
- **Untitled UI** is the structural reference for component anatomy (label, hint, error), the 4 px spacing scale, the type scale with **tabular numerals**, radius and shadow scales, and neutral line-icon style.
- Both are *references*. No proprietary assets, icons or Figma components are copied (UX_SPEC §2.3).

---

## 9. Architecture overview

```mermaid
flowchart LR
  subgraph Device["Flutter app (Android / iOS)"]
    UI["Feature screens<br/>Riverpod notifiers"] --> Repo["Repositories"]
    Repo --> Drift[("Drift SQLite<br/>cache + sync_outbox")]
    Repo --> Dio["Dio client<br/>auth interceptor"]
    Repo --> Mock["Mock-mode fixtures"]
  end
  subgraph Server["Python backend"]
    API["FastAPI /api/v1"] --> Svc["Services<br/>stock · PO · forecast"]
    Svc --> DB[("DuckDB<br/>parline.duckdb")]
    Svc --> Art["artifacts/metrics.json"]
  end
  subgraph Batch["Offline batch jobs"]
    Gen["data_pipeline.py<br/>simulate + seed"] --> DB
    FC["forecasting.py<br/>backtest + conformal"] --> DB
    FC --> Art
  end
  Dio -->|HTTPS JSON| API
  Dash["Streamlit dashboard"] --> DB
  Dash --> Art
```

---

## 10. Delivery plan (solo, ~6 weeks)

| Week | Milestone | Output | Done when |
|---|---|---|---|
| 1 | M0–M1 Specs and design | PRD, API contract, schema, UX spec | Schema executes in DuckDB with constraint probes passing. Token contrast verified. |
| 2 | M2 Data and SQL | Simulator, seeder, analytical SQL + runner | `pytest tests/test_data_pipeline.py tests/test_sql_queries.py` passes. |
| 3 | M3 Forecasting | Backtest, conformal calibration, cost simulation, `metrics.json` | `pytest tests/test_forecasting.py` passes (leakage, shelf-life cap, coverage). |
| 4 | M4 API, dashboard, Docker | FastAPI, OpenAPI export, Streamlit, Dockerfile/compose | `pytest tests/test_api.py` passes. Dashboard smoke test. Compose validated. |
| 5 | M5 Flutter app | Full app with mock mode, offline sync, l10n | `flutter analyze` clean. `flutter test` passes. |
| 6 | M6 CI and portfolio | GitHub Actions, README, case study, demo script, usability sessions | Final audit passes. Usability results recorded (or still marked pending). |

---

## 11. Success metrics

| Metric | Target | Source | Status |
|---|---|---|---|
| Offline counts lost or double-applied | 0 | Unit + API tests (idempotency, conflict) | Verified by tests in M4/M5 |
| Backtest `coverage_p90_pct` (conformal) | 90 % ± 3 pp | `metrics.json` | Met in the M3 simulated backtest (value in `metrics.json`) |
| Calibrated vs. uncalibrated coverage gap to target | Calibrated closer to 90 % | `metrics.json` | Partly met in M3. Daily p90: conformal beats the error buffer, but raw LightGBM quantiles were already as close. 7-day totals used for ordering: conformal is far closer than summed daily quantiles (`window_total_coverage`). |
| Simulated policy cost vs. seasonal-naive policy | Lower total IDR cost | `metrics.json` (cost simulation) | Held in the M3 replay on simulated data (latent demand, evaluation only) |
| Task success, staff count task (T1) | ≥ 90 % | Usability kit | `[TO_BE_MEASURED]` · `[N participants]` |
| Time to count one SKU (T1) | ≤ 45 s, first use | Usability kit | `[TO_BE_MEASURED]` |
| Manager explains a recommendation (T3) | ≥ 80 % name 2 correct reasons | Usability kit | `[TO_BE_MEASURED]` |
| SUS score | ≥ 70 | Usability kit | `[TO_BE_MEASURED]` · `[N participants]` |

---

## 12. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Censored sales bias forecasts low | Chronic under-ordering | Exclude stockout days from accuracy metrics. A `RECENT_STOCKOUTS` reason flags it. The lost-sales estimate uses a censored-demand correction and is checked against simulator truth (diagnostics only). It is conservative, and the dashboard shows the measured recovery ratio. |
| Quantile models mis-calibrated | False confidence | Split-conformal calibration on a held-out window, with coverage reported next to an uncalibrated baseline. |
| Leakage in rolling-origin features | Inflated metrics | Features built strictly as of the origin. Tests assert max feature date ≤ origin. Latent demand isolated in `sim_diagnostics`. |
| LightGBM needs OpenMP on macOS (`libomp` currently not installed) | M3 blocked | Fail loudly with `brew install libomp` guidance. CI on Ubuntu ships libgomp. |
| Python 3.15 is very new | Wheel gaps | Verified in M0: every binary wheel resolves for cp315. Pins go in `requirements.txt`. CI and Docker use the same minor version. |
| DuckDB single writer; FK rows can't be updated | Concurrency limits; schema compromise | One API process owns the connection. The `po_items` FK is enforced in the service layer, with the PostgreSQL port path documented in `schema.sql`. |
| Approximate holiday calendar | Unrealistic peaks | Labelled "approx." in data and docs. The data is simulated anyway. |
| Docker not installed locally | Compose not runnable locally | Validate compose syntax in Python. CI or a reviewer runs `docker compose up`. Reported as SKIPPED, not PASS. |

---

## 13. Open questions (decide before M4/M5)
1. Should area managers also count stock in the app? The API allows it, but the UI hides it for v1 to keep the manager flow focused.
2. Should "Accept server" also post an acknowledgement to the server for audit? Currently the server already holds the conflict record.
3. Should the PO draft include zero-quantity lines for SKUs the model considered, for transparency? Currently they are excluded, with an `ON_HAND_COVERS` reason shown on the forecast detail.
