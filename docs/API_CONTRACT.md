# ParLine API Contract (v1)

This is the human-readable contract between the FastAPI backend, the Flutter app (including its offline mock mode) and the Streamlit dashboard. The machine-readable schema, `docs/openapi.json`, is exported directly from the running app. `tests/test_api.py` keeps the two in agreement.

> **Simulated data.** Every value the API serves comes from deterministic simulated data (see `data_provenance`). The numbers in the example payloads below only show the shape of a response. They are not measured results. Real model metrics are published only from `backend/artifacts/metrics.json`.

---

## 1. Conventions

| Topic | Rule |
|---|---|
| Base URL | `http://localhost:8000` (Docker / local). Android emulator: `http://10.0.2.2:8000`. Set in the app with `--dart-define=API_BASE_URL=...`. |
| Versioning | Every business endpoint lives under `/api/v1`. A breaking change ships as `/api/v2`. `GET /health` is unversioned. |
| Format | JSON, UTF-8. Field names are `snake_case`. |
| Auth | `Authorization: Bearer <JWT>` on every `/api/v1/**` route except `POST /api/v1/auth/login`. |
| Language | `Accept-Language: en` (default) or `id`. Only human-readable `message` fields are localised. Codes, enums and field names never change with the language. |
| Request ID | Clients may send `X-Request-ID`. If absent, the server generates one. It is echoed in the response header and in every error body. |
| Dates | Business dates use `YYYY-MM-DD` in the chain's business calendar (Asia/Jakarta). |
| Timestamps | ISO-8601 UTC with a `Z` suffix, e.g. `2026-12-01T00:42:10Z`. |
| Money | Integer IDR (whole rupiah). Every money field ends in `_idr`. |
| Quantities | Integer units for stock and orders. Forecast quantiles are decimals (expected units). |
| "Today" | The API uses `data_provenance.business_as_of_date` as the demo's business date, never the server clock, so every demo run is reproducible. |
| CORS | Allowed origins come from the `CORS_ORIGINS` environment variable (comma-separated). |

### 1.1 Error envelope

Every non-2xx response has the same shape:

```json
{
  "error": {
    "code": "OVERRIDE_REASON_REQUIRED",
    "message": "Add a reason before modifying or rejecting this purchase order.",
    "details": [{ "field": "override_reason", "issue": "must not be empty" }],
    "request_id": "6f1c2a0e-1b7e-4f5e-9d55-0f3f6f2b8a11"
  }
}
```

| HTTP | `code` | When |
|---|---|---|
| 401 | `INVALID_CREDENTIALS` | Login failed. Unknown users and wrong passwords get the same message. |
| 401 | `UNAUTHORIZED` | Missing, malformed or expired token. |
| 403 | `FORBIDDEN_ROLE` | The endpoint requires a different role. |
| 403 | `BRANCH_ACCESS_DENIED` | The user is not assigned to the requested branch. |
| 404 | `NOT_FOUND` | Unknown branch, SKU or purchase order. |
| 409 | `PO_NOT_DRAFT` | A decision was posted on a PO that is already decided. |
| 409 | `DRAFT_ALREADY_EXISTS` | `POST /purchase-orders` when the branch already has an open draft. `details[0].po_id` points to it. |
| 422 | `VALIDATION_ERROR` | Malformed body or query. `details[]` lists each field. |
| 422 | `OVERRIDE_REASON_REQUIRED` | `modify` / `reject` without a non-empty reason. |
| 422 | `MODIFY_WITHOUT_CHANGES` | `modify` where every `approved_qty` equals `recommended_qty`. Use `approve` instead. |
| 422 | `NOTHING_TO_ORDER` | A PO draft would contain no items with `recommended_qty > 0`. |
| 422 | `BATCH_TOO_LARGE` | More than 100 events in one stock-count batch. |
| 503 | `FORECASTS_UNAVAILABLE` | No current production forecast run exists (run `forecasting.py`). `details` names the SKU or `run_id` when a run is incomplete or stale. |
| 503 | `SERVICE_UNAVAILABLE` | The database file is missing or stayed locked by another process past `DB_LOCK_TIMEOUT_SECONDS`. Clients retry later. |
| 500 | `INTERNAL_ERROR` | Unexpected failure. The server logs the stack trace with the `request_id`, and the client gets no internals. |

### 1.2 Pagination

List endpoints that can grow use page-based pagination: `page` starts at 1 (default 1), and `page_size` defaults to 25 with a maximum of 100.

```json
{ "items": [], "page": 1, "page_size": 25, "total": 50, "has_next": true }
```

### 1.3 Roles

| Capability | `branch_staff` | `area_manager` |
|---|---|---|
| List branches | own branch only | all branches in their area |
| Read inventory | own branch | any branch in area |
| Submit stock counts | own branch | any branch in area |
| Read recommendations | own branch | any branch in area |
| Create / decide purchase orders | no | yes |
| Read purchase orders | own branch, read-only | all |
| Read KPIs | own branch | all / any branch |

---

## 2. Shared domain rules

### 2.1 Inventory status (server-computed, one definition everywhere)

```
d      = mean daily p50 demand over the next 7 days (production lgbm_conformal forecast);
         fallback when no forecast exists: 28-day mean of observed sales on non-stockout days
cover  = on_hand_qty / max(d, 0.1)                           -- days of cover
safety = 1 day (perishable) | 3 days (non-perishable)

critical   on_hand_qty = 0  OR  cover < lead_time_days
low        cover < lead_time_days + safety
overstock  perishable:     on_hand_qty > d * shelf_life_days         (cannot sell before expiry)
                           OR expiring_soon_qty > d * 2              (48 h of expiring units > 48 h of sales)
           non-perishable: cover > 45
healthy    otherwise
```

Precedence is `critical > low > overstock > healthy`. Every inventory row also carries a `status_reason_code` so clients can explain the badge: `OUT_OF_STOCK`, `COVER_BELOW_LEAD_TIME`, `COVER_BELOW_SAFETY`, `SELL_THROUGH_EXCEEDS_SHELF_LIFE`, `EXPIRING_SOON`, `EXCESS_COVER` or `OK`. The UI labels `overstock` as **Overstock / Expiry risk** (ID: *Stok berlebih / Risiko kedaluwarsa*).

### 2.2 Reorder policy (what `recommended_order_qty` means)

```
H  = horizon_days (coverage window, starts when the order arrives)
L  = lead_time_days        S = shelf_life_days        moq = min_order_qty
sl = service_level in {0.80, 0.85, 0.90, 0.95}

P        = max(0, on_hand + on_order - p50(demand over the lead time))     -- projected stock at delivery
need     = Q_sl(total demand over H)          -- conformal-calibrated upper quantile of the window total
raw      = max(0, need - P)
cap      = max(0, p50(D_S) - P)        -- perishables only; D_S = demand over the S days from delivery
qty      = min(raw, cap) if perishable else raw            -> waste_cap_applied = (raw > cap)
units    = round(qty), never above floor(cap) for a perishable
order    = ceil(units / moq) * moq, except that a perishable never exceeds cap:
           if the rounded value > cap, use floor(cap / moq) * moq      -> reason MOQ_ROUNDING
```

Timing: an order placed on the business date arrives `L` days later. The lead-time demand covers the `L` days before delivery, and the coverage window `H` and the shelf-life window `S` both start on the delivery day.

The cap uses the full shelf-life window `S`, not `min(S, H)`. Units that are not sold within `S` days of delivery expire, whatever the horizon. With `min(S, H)` a short horizon (`H < S`) would cap every perishable at the median of the very window it is ordering for, so the chosen service level would never matter. The waste-cost formula below uses the same `D_S`.

The window-total quantiles are calibrated on window totals. They are not sums of daily quantiles, because quantiles do not add. Expected costs integrate over the calibrated predictive distribution, using a piecewise-linear quantile function through the calibrated quantiles:

- `expected_stockout_cost_idr = E[max(D_W - (P + order), 0)] * (selling_price - unit_cost)`, the lost gross margin. `W = H`, except for a perishable with `S < H`, where `W = S`: stock from this order expires after `S` days, so later days are served by later deliveries.
- `expected_waste_cost_idr = E[max(P + order - D_S, 0)] * unit_cost`, for perishables only. Non-perishables report `0` because holding cost is out of scope (see PRD §9).

### 2.3 Offline sync semantics (idempotency + optimistic concurrency)

- **Idempotency key.** The device creates a UUID v4 `client_event_id` when the count is saved locally, before any network call. Replaying that event can never apply it twice.
- **Concurrency token.** `inventory_snapshots.version` starts at 1. Every accepted count increments it. A count carries the `base_version` that the device last saw.
- **Client coalescing.** If a new count for the same branch and SKU is saved while an earlier one is still `pending` in the outbox, the device replaces the pending entry with a new `client_event_id`, so it never races itself. An entry that is already `syncing` is left alone, and the new one waits.

---

## 3. Endpoints

### 3.1 `GET /health`

Unauthenticated liveness and readiness check.

`200 OK`
```json
{
  "status": "ok",
  "version": "1.0.0",
  "database": "ok",
  "artifacts": { "metrics_json": true, "production_forecast": true },
  "data": {
    "is_simulated": true,
    "dataset_id": "parline-sim-v1",
    "business_as_of_date": "2026-12-01"
  }
}
```
`status` is `"degraded"` when the artifacts are missing, though the API stays usable. A `503` with `status: "unavailable"` means the database cannot be opened.

---

### 3.2 `POST /api/v1/auth/login`

Request:
```json
{ "username": "staff.central", "password": "<value of DEMO_USER_PASSWORD>" }
```

`200 OK`
```json
{
  "access_token": "<jwt>",
  "token_type": "bearer",
  "expires_in": 28800,
  "user": {
    "user_id": 1,
    "username": "staff.central",
    "display_name": "Demo Staff · Central Plaza",
    "role": "branch_staff",
    "branch_id": "BR01",
    "area_code": "AREA-1",
    "is_demo": true
  }
}
```

The JWT is HS256-signed with `JWT_SECRET_KEY` and contains the claims `sub` (user_id), `username`, `role`, `branch_id`, `area_code`, `is_demo`, `iat` and `exp`. Lifetime is 8 hours, one shift. When `JWT_SECRET_KEY` is unset, the server uses a dev-only fallback and logs a loud warning at startup.

**Demo accounts.** All accounts are fictional, simulated and flagged `is_demo: true`. The password is set by `DEMO_USER_PASSWORD` (see `backend/.env.example`).

| Username | Role | Branch |
|---|---|---|
| `staff.central` | branch_staff | BR01 Central Plaza |
| `staff.campus` | branch_staff | BR02 Campus Corner |
| `staff.station` | branch_staff | BR03 Station Hub |
| `staff.riverside` | branch_staff | BR04 Riverside Mall |
| `staff.hillside` | branch_staff | BR05 Hillside Residence |
| `manager.area1` | area_manager | all (AREA-1) |

Errors: `401 INVALID_CREDENTIALS`, `422 VALIDATION_ERROR`.

**`GET /api/v1/auth/me`** returns the `user` object above for the bearer token. The app calls it on start-up to restore a stored session. A deactivated account gets `401 UNAUTHORIZED` even with an unexpired token.

---

### 3.3 `GET /api/v1/branches`

Returns the branches the caller can see, **sorted by urgency**: the larger of `stockout_risk_idr` and `expiry_risk_idr`, descending. This endpoint powers the Area Manager's multi-branch exception overview.

`200 OK`
```jsonc
{
  "as_of": "2026-12-01",
  "items": [
    {
      "branch_id": "BR03",
      "name": "Station Hub",
      "store_format": "transit",
      "city_label": "Fictional City North",
      "exceptions": { "critical": 4, "low": 7, "overstock": 3, "expiring_soon_skus": 5 },
      "risk": {
        "stockout_risk_idr": 1250000,   // expected lost margin over each SKU's lead time
        "expiry_risk_idr": 340000,      // expected waste cost of current perishable stock
        "primary_risk": "stockout"      // "stockout" | "expiry" | "none"
      },
      "open_po_drafts": 1,
      "last_count_at": "2026-12-01T00:42:10Z"
    }
  ]
}
```

Risk definitions, summed over the branch's SKUs with the same demand model as §2.2:
- `stockout_risk_idr` = E[max(D_L − on_hand, 0)] × (selling price − unit cost), where D_L is demand over the SKU's lead time. Stock already on order is ignored on purpose: this is the exposure if nothing arrives early.
- `expiry_risk_idr` = E[max(expiring_soon_qty − D_2, 0)] × unit cost for perishables, where D_2 is demand over the next two days, the 48-hour expiry window.
- `primary_risk` is the larger of the two, or `none` when both are 0.

---

### 3.4 `GET /api/v1/branches/{branch_id}/inventory`

| Query param | Type | Notes |
|---|---|---|
| `q` | string | Case-insensitive match on SKU name or `sku_id`. |
| `barcode` | string (13 digits) | Exact EAN-13 lookup. When present, the other filters are ignored. Returns 0 or 1 items with `200`, so the scanner can fall back to manual search. |
| `status` | enum, repeatable | `critical` \| `low` \| `healthy` \| `overstock`, e.g. `?status=critical&status=low`. |
| `category` | enum | `bakery` \| `ready_meals` \| `chilled_dairy` \| `beverages` \| `snacks` \| `pantry` \| `household` |
| `perishable` | bool | Optional filter. |
| `sort` | enum | `urgency` (default: status precedence, then lowest cover) \| `name` \| `days_of_cover` |
| `page`, `page_size` | int | See §1.2. |

`200 OK`
```jsonc
{
  "items": [
    {
      "sku_id": "SKU001",
      "name": "Butter Croissant",
      "category": "bakery",
      "unit": "pcs",
      "barcode": "2000000000015",
      "is_perishable": true,
      "shelf_life_days": 2,
      "lead_time_days": 1,
      "min_order_qty": 6,
      "on_hand_qty": 12,
      "on_order_qty": 0,
      "version": 4,                         // send back as base_version when counting
      "status": "low",
      "status_reason_code": "COVER_BELOW_SAFETY",
      "days_of_cover": 0.7,
      "avg_daily_demand_p50": 16.4,
      "earliest_expiry_date": "2026-12-02",
      "expiring_soon_qty": 4,
      "last_counted_at": "2026-11-30T23:10:00Z",
      "updated_at": "2026-11-30T23:10:00Z"
    }
  ],
  "page": 1, "page_size": 25, "total": 50, "has_next": true,
  "meta": {
    "branch_id": "BR01",
    "as_of": "2026-12-01",
    "status_counts": { "critical": 3, "low": 6, "healthy": 35, "overstock": 6 },
    "demand_source": "forecast"         // "forecast" | "history_fallback"
  }
}
```
`status_counts` always describe the whole branch, regardless of filters, so the filter chips can show counts. `demand_source` says where `avg_daily_demand_p50` comes from: the production run's conformal p50 for the next 7 days, or, before `forecasting.py` has run, the mean of the last 28 non-stockout days. The app shows a notice in the fallback case. Errors: `403 BRANCH_ACCESS_DENIED`, `404 NOT_FOUND`, `422 VALIDATION_ERROR`.

---

### 3.5 `POST /api/v1/stock-counts/batch`

Uploads the device's offline outbox. The server processes events **in array order**. Each event is atomic on its own, so a batch never fails halfway: every event gets its own result. Schema errors, unknown SKUs or more than 100 events reject the **whole** batch with `422`, and so does an event for an inaccessible branch (with `403`). Those cases are client bugs, not data races.

Request:
```jsonc
{
  "device_id": "pixel7-demo-01",
  "events": [
    {
      "client_event_id": "0f8b6c1e-5b8e-4d0b-9a7e-2f9a3d6c1b10",
      "branch_id": "BR01",
      "sku_id": "SKU001",
      "counted_qty": 10,
      "base_version": 4,
      "counted_at": "2026-12-01T00:40:02Z",
      "note": null
    },
    {
      "client_event_id": "8d1e2b7a-3c44-4f0e-8a1b-6e5d4c3b2a19",
      "branch_id": "BR01",
      "sku_id": "SKU007",
      "counted_qty": 3,
      "base_version": 2,
      "counted_at": "2026-12-01T00:41:15Z",
      "resolution": "keep_mine",                                         // optional
      "supersedes_client_event_id": "5a4b3c2d-1e0f-4a9b-8c7d-6e5f4a3b2c1d" // required with keep_mine
    }
  ]
}
```

**Per-event algorithm:**

| Step | Condition | Effect | Result `status` |
|---|---|---|---|
| 1 | `client_event_id` already stored | No state change. `replay_count += 1`. | `duplicate` (+ `original_status`) |
| 2 | `base_version == snapshot.version` | `on_hand_qty := counted_qty` and `version += 1`. Event stored as accepted. A `keep_mine` resolution also writes an `audit_logs` row (`stock_count.keep_mine`). | `accepted` |
| 3 | otherwise | No inventory change. Event stored as conflict for audit. | `conflict` (+ `server_snapshot`) |

When a count lowers stock, `expiring_soon_qty` is reduced first-in-first-out: the oldest units are assumed sold first.

`200 OK`
```jsonc
{
  "results": [
    {
      "client_event_id": "0f8b6c1e-5b8e-4d0b-9a7e-2f9a3d6c1b10",
      "status": "accepted",
      "sku_id": "SKU001",
      "server_snapshot": { "on_hand_qty": 10, "version": 5, "updated_at": "2026-12-01T00:42:10Z", "updated_by": "staff.central", "source": "stock_count" }
    },
    {
      "client_event_id": "3e2d1c0b-9a8f-4e7d-8c6b-5a4f3e2d1c0b",
      "status": "duplicate",
      "original_status": "accepted",
      "sku_id": "SKU004",
      "server_snapshot": { "on_hand_qty": 22, "version": 7, "updated_at": "2026-12-01T00:30:00Z", "updated_by": "staff.central", "source": "stock_count" }
    },
    {
      "client_event_id": "9c8b7a6f-5e4d-4c3b-8a29-1f0e9d8c7b6a",
      "status": "conflict",
      "sku_id": "SKU012",
      "your_counted_qty": 12,
      "your_base_version": 3,
      "server_snapshot": { "on_hand_qty": 9, "version": 4, "updated_at": "2026-12-01T00:35:51Z", "updated_by": "manager.area1", "source": "stock_count" }
    }
  ],
  "summary": { "accepted": 1, "duplicate": 1, "conflict": 1 }
}
```

**Conflict resolution (client):**
- **Keep mine.** Send a *new* event with a new `client_event_id`, `base_version = server_snapshot.version`, `resolution: "keep_mine"` and `supersedes_client_event_id` set to the conflicted event. It can conflict again if the server moved in the meantime.
- **Accept server.** Purely local. The app overwrites its cached row with `server_snapshot` and marks the outbox entry resolved. The server already holds the conflict record.

---

### 3.6 `GET /api/v1/forecasts/recommendations`

| Query param | Type | Default | Notes |
|---|---|---|---|
| `branch_id` | string | required | |
| `horizon_days` | int 1–14 | `7` | Coverage window (§2.2). |
| `service_level` | `0.80` \| `0.85` \| `0.90` \| `0.95` | `0.90` | Target cycle service level. |
| `sku_id` | string | | Restrict to one SKU (detail screen). |
| `status` | enum, repeatable | | Filter by inventory status. |
| `include_daily` | bool | `false` | Adds daily `p10/p50/p90` for the chart. |
| `include_history` | bool | `false` | Adds the last 28 days of observed sales and stockout flags. |

`200 OK`
```jsonc
{
  "branch_id": "BR01",
  "as_of": "2026-12-01",
  "horizon_days": 7,
  "service_level": 0.9,
  "is_simulated": true,
  "model": {
    "model_name": "lgbm_conformal",
    "run_id": "production-20261201",
    "interval_method": "split_conformal",
    "calibration_window": { "start": "2026-10-20", "end": "2026-11-30" },   // 42 days
    "backtest": { "coverage_p90_pct": null, "wape_pct": null, "source": "backend/artifacts/metrics.json" }
    // `backtest` echoes metrics.json verbatim; null when the artifact is missing.
  },
  "items": [
    {
      "sku_id": "SKU001",
      "name": "Butter Croissant",
      "category": "bakery",
      "is_perishable": true,
      "shelf_life_days": 2,
      "lead_time_days": 1,
      "min_order_qty": 6,
      "on_hand_qty": 12,
      "on_order_qty": 0,
      "inventory_status": "low",
      "demand": { "p10": 96.0, "p50": 121.0, "p90": 151.0 },   // window totals, illustrative
      "recommended_order_qty": 108,
      "cost_estimate": {
        "order_value_idr": 972000,
        "expected_stockout_cost_idr": 81000,
        "expected_waste_cost_idr": 54000
      },
      "explainability": {
        "baseline_avg": 16.4,                // mean daily observed sales, last 28 days, stockout days excluded
        "weekday_lift_pct": 12.5,            // horizon weekday mix vs baseline
        "holiday_or_payday_flag": "payday",  // "holiday" | "payday" | "both" | "none"
        "trend_direction": "up",             // "up" | "flat" | "down": last 28 d vs prior 28 d, +/-5 % band
        "waste_cap_applied": true,
        "top_reasons": [
          {
            "code": "WASTE_CAP",
            "params": { "uncapped_qty": 140, "capped_qty": 108, "shelf_life_days": 2 },
            "message": "Capped at 108 so stock sells before its 2-day shelf life ends."
          },
          {
            "code": "PAYDAY_WINDOW",
            "params": { "days_in_horizon": 3, "horizon_days": 7, "payday_lift_pct": 8.0 },
            "message": "3 of the 7 days this order covers fall in the payday window (25th–2nd)."
          },
          {
            "code": "TREND_UP",
            "params": { "change_pct": 9.0 },
            "message": "Sales are 9% higher than the previous 4 weeks."
          }
        ]
      },
      "daily":   [ { "date": "2026-12-01", "p10": 12.1, "p50": 16.0, "p90": 20.4 } ],
      "history": [ { "date": "2026-11-30", "observed_sales_qty": 17, "stockout_flag": false } ]
    }
  ]
}
```

**Reason codes.** `top_reasons` holds at most 3 entries. Decision reasons come first, in the order `ON_HAND_COVERS`, `WASTE_CAP`, `MOQ_ROUNDING`. Demand drivers follow, sorted by impact. `BASELINE` appears only when nothing else applies. Clients localise from `code` + `params`, and `message` is the server-localised fallback (`Accept-Language`). Implemented in `backend/data/reorder.py`.

| Code | Meaning | `params` | Shown when / impact |
|---|---|---|---|
| `BASELINE` | Typical daily sales drive the number. | `baseline_avg` | no other reason applies |
| `WEEKDAY_MIX` | The covered days are busier or quieter weekdays than average. | `weekday_lift_pct` | \|lift\| ≥ 5 %; impact = \|lift\| |
| `PAYDAY_WINDOW` | Days in the 25th–2nd payday window. | `days_in_horizon`, `horizon_days`, `payday_lift_pct` | the item's payday lift over the last 84 days is positive; impact = lift × days / horizon |
| `HOLIDAY_IN_HORIZON` | A holiday or seasonal period falls in the covered days. | `days_in_horizon`, `horizon_days`, `label`, `forecast_lift_pct` | impact = \|forecast lift on those days vs. baseline × weekday index\| × days / horizon |
| `TREND_UP` / `TREND_DOWN` | The recent 4 weeks differ from the prior 4 by more than ±5 %. | `change_pct` | impact = \|change\| |
| `RECENT_STOCKOUTS` | Stockout days hide true demand (sales were censored), so the number leans up. | `stockout_days` | ≥ 3 stockout days in the last 28; impact = share of days × 100 |
| `ON_HAND_COVERS` | Current plus on-order stock already covers the need, so the recommendation is 0. | `position_qty`, `need_qty` | decision reason |
| `WASTE_CAP` | The shelf-life cap reduced the quantity. | `uncapped_qty`, `capped_qty`, `shelf_life_days` | decision reason |
| `MOQ_ROUNDING` | Rounded to the minimum order quantity, or down to respect the waste cap. | `from_qty`, `order_qty`, `min_order_qty` | rounded down for the cap, or changed by ≥ 25 % |
| `SERVICE_LEVEL` | The chosen service level moves the quantile used. | `service_level`, `need_qty` | service level ≠ 0.90; impact = change in need vs. 0.90 |

Errors: `403 BRANCH_ACCESS_DENIED`, `404 NOT_FOUND`, `422 VALIDATION_ERROR`, `503 FORECASTS_UNAVAILABLE`.

---

### 3.7 `POST /api/v1/purchase-orders` (area_manager)

Creates a **draft** PO from the current recommendations.

Request:
```json
{ "branch_id": "BR01", "horizon_days": 7, "service_level": 0.9, "sku_ids": null }
```
With `sku_ids: null`, the draft includes every SKU with `recommended_order_qty > 0`. Each item snapshots its quantiles, on-hand quantity and explainability object, so the review shows exactly what the recommendation said at draft time.

`201 Created` returns the PO detail (§3.9). Writes `audit_logs` (`po.create`).
Errors: `403 FORBIDDEN_ROLE`, `409 DRAFT_ALREADY_EXISTS`, `422 NOTHING_TO_ORDER`, `503 FORECASTS_UNAVAILABLE`.

### 3.8 `GET /api/v1/purchase-orders`

Query: `branch_id`, `status` (`draft` \| `approved` \| `rejected`), `page`, `page_size`. Staff are always scoped to their own branch.

`200 OK`
```jsonc
{
  "items": [
    {
      "po_id": 1001, "branch_id": "BR01", "status": "draft", "decision": null,
      "horizon_days": 7, "service_level": 0.9,
      "forecast_run_id": "production-20261201",   // the run the draft was computed from
      "item_count": 18,
      "total_recommended_value_idr": 4230000,
      "total_approved_value_idr": null,
      "created_by": "manager.area1", "created_at": "2026-12-01T01:00:00Z",
      "decided_by": null, "decided_at": null
    }
  ],
  "page": 1, "page_size": 25, "total": 1, "has_next": false
}
```

### 3.9 `GET /api/v1/purchase-orders/{po_id}`

The PO summary plus `items[]`. Each item has `po_item_id`, `sku_id`, `name`, `is_perishable`, `recommended_qty`, `approved_qty`, `override_reason`, `unit_cost_idr`, `demand {p10,p50,p90}`, `on_hand_at_draft`, `waste_cap_applied` and the `explainability` snapshot. A PO that is not `draft` also carries `decision_reason`. Errors: `403`, `404`.

### 3.10 `POST /api/v1/purchase-orders/{po_id}/decision` (area_manager)

Request:
```jsonc
{
  "decision": "modify",                             // "approve" | "modify" | "reject"
  "override_reason": "Branch closes early on Sunday for maintenance",
  "items": [
    { "po_item_id": 17, "approved_qty": 24 },
    { "po_item_id": 18, "approved_qty": 0, "override_reason": "Supplier shortage this week" }
  ]
}
```

| `decision` | `override_reason` | `items` | Effect |
|---|---|---|---|
| `approve` | optional | must be omitted | `approved_qty := recommended_qty` for every item. Status becomes `approved`. |
| `modify` | **required**: 3–500 chars after trimming | **required**: at least one item whose `approved_qty` differs from `recommended_qty`. Unlisted items keep the recommended quantity. | Status becomes `approved`. Each changed item stores its own `override_reason`, or the top-level one. |
| `reject` | **required**: 3–500 chars after trimming | must be omitted | Status becomes `rejected`. Nothing is ordered. |

On `approve`/`modify`, each item's `approved_qty` is added to `inventory_snapshots.on_order_qty`. This does not bump `version`, which only guards counted on-hand stock. Every decision writes one `audit_logs` row (`po.approve` \| `po.modify` \| `po.reject`) with the actor, reason, and `before_json` / `after_json` item quantities.

`200 OK` returns the PO detail plus non-blocking `warnings`:
```json
{ "warnings": [ { "code": "ABOVE_SHELF_LIFE_CAP", "po_item_id": 17, "message": "Approved quantity exceeds expected sell-through before expiry." } ] }
```
Errors: `403 FORBIDDEN_ROLE`, `404 NOT_FOUND`, `409 PO_NOT_DRAFT`, `422 OVERRIDE_REASON_REQUIRED`, `422 MODIFY_WITHOUT_CHANGES`, `422 VALIDATION_ERROR` (unknown `po_item_id`, negative quantity, or `items` sent with approve/reject).

---

### 3.11 `GET /api/v1/analytics/kpis`

Query: `branch_id` (optional for managers, forced for staff), `window_days` (7–90, default 28).

`200 OK`
```jsonc
{
  "provenance": {
    "is_simulated": true,
    "dataset_id": "parline-sim-v1",
    "generator": "backend/data/data_pipeline.py",
    "random_seed": 42,
    "history_start_date": "2024-12-01",
    "history_end_date": "2026-11-30",
    "business_as_of_date": "2026-12-01",
    "disclaimer": "Simulated demo data for a fictional retail chain. Not real business results."
  },
  "window": { "start_date": "2026-11-03", "end_date": "2026-11-30", "days": 28, "branch_id": null },
  "operations": {                       // live SQL over daily_sales
    "revenue_idr": 0,
    "stockout_rate_pct": 0.0,           // share of branch-SKU-days that sold out
    "estimated_lost_sales_idr": 0,      // estimated from OBSERVABLE data only (sql_queries.sql #2)
    "waste_cost_idr": 0,
    "waste_rate_pct": 0.0               // wasted units / (sold + wasted) units, perishables
  },
  "by_branch": [ { "branch_id": "BR01", "stockout_rate_pct": 0.0, "estimated_lost_sales_idr": 0, "waste_cost_idr": 0 } ],
  "model_accuracy": {                   // verbatim subset of backend/artifacts/metrics.json
    "source": "backend/artifacts/metrics.json",
    "generated_at": "...",
    "is_simulated": true,
    "models": [
      {
        "model_name": "lgbm_conformal",
        "mase": 0.0, "wape_pct": 0.0, "pinball_p90": 0.0,
        "coverage_p90_pct": 0.0,                 // share of actuals <= p90 (target 90)
        "interval_coverage_p10_p90_pct": 0.0,    // share inside [p10, p90] (nominal 80)
        "business_cost_idr": { "stockout": 0, "waste": 0, "total": 0 }
      }
    ]
  },
  "model_accuracy_status": "ok"         // "ok" | "unavailable" (metrics.json missing => model_accuracy: null)
}
```

**Coverage definitions.** These are used everywhere, including the README and dashboard.
- `coverage_p90_pct` is the share of actuals at or below the p90 forecast. It is the one-sided coverage that matches a 90 % service level, and the conformal calibration targets it.
- `interval_coverage_p10_p90_pct` is the share of actuals inside [p10, p90]. Its nominal value is 80 %, which is reported so the two numbers are never confused.

---

## 4. Mock-mode parity (Flutter)

The app's Demo/Offline Mock Mode serves local JSON fixtures that follow these response shapes exactly. Fixture parsing goes through the same DTOs as live responses, and `flutter test` runs a contract test over every fixture. Mock mode labels itself in the UI ("Demo data · offline mock"). It never claims to be live.

**Stock-dependent numbers are recomputed, not replayed.** Counts and approved orders change stock in mock mode, so the mock applies the server rules instead of returning the recorded values:

| What | Rule | Mock implementation |
|---|---|---|
| Inventory status, days of cover | §2.1 | `MockBackend` |
| Recommended quantity, cost estimate, decision reasons (`ON_HAND_COVERS`, `WASTE_CAP`, `MOQ_ROUNDING`), shelf-life cap | §2.2, §3.6 | `mobile/lib/core/network/reorder_engine.dart` |
| Branch stockout and expiry risk | §3.3 | `reorder_engine.dart` (`branchRisk`) |
| `ABOVE_SHELF_LIFE_CAP` warnings | §3.10 | exact cap from the engine |

The forecast itself stays the exported production run: `decision_inputs_<branch>.json` (written by `backend/app/mock_inputs.py`, listed in `index.json` with schema `MockDecisionInputs` and no endpoint) holds the calibrated window quantiles, unit economics and ranked demand drivers in both languages. Mock mode therefore supports `horizon_days = 7` and `service_level = 0.90` only and answers other values with `422 VALIDATION_ERROR`.

Parity is tested, not assumed: `python -m app.export_fixtures` also writes `mobile/test/fixtures/decision_parity.json`, Python's answers for up to six stock states of every SKU (1,418 cases) plus branch risk at two stock levels. `test/core/reorder_engine_test.dart` must reproduce every quantity, cap, cost (to the rupiah), reason code and reason parameter, and the message texts in both languages for BR01, which covers every decision message; and `backend/tests/test_mobile_fixtures.py` checks that the exported inputs alone reproduce the same file in Python.
