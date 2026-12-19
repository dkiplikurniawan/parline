"""Data access, translations, formatting and chart builders for the Streamlit dashboard.

The dashboard only reads data. It opens the DuckDB file **read-only** and only for the
duration of one query, because the API process also needs the file (DuckDB allows one
writer process). Model metrics come solely from ``backend/artifacts/metrics.json`` and the
CSV artifacts written next to it by ``backend/data/forecasting.py``.

Everything shown is deterministic SIMULATED data for a fictional retail chain.
"""

from __future__ import annotations

import json
import sys
import time
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import duckdb
import pandas as pd
import plotly.graph_objects as go

REPO_DIR = Path(__file__).resolve().parents[1]
BACKEND_DIR = REPO_DIR / "backend"
# Reuse the backend's SQL catalogue and inventory-status rules. backend/ must come first on
# sys.path: this folder's app.py (the Streamlit script) would otherwise shadow the backend's
# ``app`` package.
while str(BACKEND_DIR) in sys.path:
    sys.path.remove(str(BACKEND_DIR))
sys.path.insert(0, str(BACKEND_DIR))

from app.services.forecast_service import (  # noqa: E402
    ForecastStore,
    branch_risk,
    inventory_status,
    load_branch_items,
)
from data.paths import default_artifacts_dir, default_db_path, load_local_env  # noqa: E402
from data.sql_runner import run_query  # noqa: E402

load_local_env()  # backend/.env, without overriding variables that are already set
LOCK_RETRY_SECONDS = 5.0
BRANCHES = ("BR01", "BR02", "BR03", "BR04", "BR05")
MODEL_ORDER = (
    "seasonal_naive",
    "auto_ets",
    "lgbm_quantile_raw",
    "lgbm_error_buffer",
    "lgbm_conformal",
)
STATUS_ORDER = ("critical", "low", "overstock", "healthy")


class DashboardDataError(RuntimeError):
    """The database or an artifact is missing, locked for too long, or unreadable."""


# ---------------------------------------------------------------------------
# Locations and data access
# ---------------------------------------------------------------------------
def db_path() -> Path:
    return default_db_path()


def artifacts_dir() -> Path:
    return default_artifacts_dir()


@contextmanager
def read_only_connection(path: Path) -> Iterator[duckdb.DuckDBPyConnection]:
    """A short-lived read-only connection; waits briefly while the API holds the lock."""
    if not path.exists():
        raise DashboardDataError(
            f"Database not found at {path}. Build it with: cd backend && "
            "python -m data.data_pipeline && python -m data.forecasting"
        )
    deadline = time.monotonic() + LOCK_RETRY_SECONDS
    delay = 0.05
    while True:
        try:
            con = duckdb.connect(str(path), read_only=True)
            break
        except duckdb.IOException as exc:
            if "lock" not in str(exc).lower() or time.monotonic() >= deadline:
                raise DashboardDataError(f"Cannot open {path}: {exc}") from exc
            time.sleep(delay)
            delay = min(delay * 2, 0.4)
    try:
        yield con
    finally:
        con.close()


def named_query(
    path: Path, name: str, params: dict[str, Any] | None = None, window_days: int | None = None
) -> pd.DataFrame:
    with read_only_connection(path) as con:
        return run_query(con, name, params, window_days=window_days)


def provenance(path: Path) -> dict[str, Any]:
    with read_only_connection(path) as con:
        frame = con.execute("SELECT * FROM data_provenance").df()
    if frame.empty:
        raise DashboardDataError("data_provenance is empty; rebuild the database")
    return frame.iloc[0].to_dict()


def daily_operations(path: Path, start: Any, end: Any, branches: list[str]) -> pd.DataFrame:
    """Per-day revenue, stockout rate and waste cost for the selected branches."""
    placeholders = ", ".join("?" for _ in branches)
    with read_only_connection(path) as con:
        return con.execute(
            f"""
            SELECT sale_date,
                   SUM(observed_sales_qty * selling_price)                     AS revenue_idr,
                   100.0 * AVG(CASE WHEN stockout_flag THEN 1.0 ELSE 0.0 END) AS stockout_rate_pct,
                   SUM(waste_qty * unit_cost)                                  AS waste_cost_idr
            FROM v_daily_inventory_metrics
            WHERE sale_date BETWEEN ? AND ? AND branch_id IN ({placeholders})
            GROUP BY sale_date
            ORDER BY sale_date
            """,
            [start, end, *branches],
        ).df()


def current_inventory(path: Path, branches: list[str]) -> pd.DataFrame:
    """Server-side inventory status (API_CONTRACT §2.1), computed by the API's own code."""
    store = ForecastStore()
    rows = []
    with read_only_connection(path) as con:
        for branch_id in branches:
            items, _, source = load_branch_items(con, store, branch_id, require_forecasts=False)
            stockout_risk, expiry_risk = branch_risk(items)
            for item in items:
                status, reason, cover = inventory_status(item)
                rows.append(
                    {
                        "branch_id": branch_id,
                        "sku_id": item.sku_id,
                        "name": item.name,
                        "category": item.category,
                        "is_perishable": item.is_perishable,
                        "on_hand_qty": item.on_hand_qty,
                        "on_order_qty": item.on_order_qty,
                        "avg_daily_demand_p50": round(item.avg_daily_demand, 1),
                        "days_of_cover": round(cover, 1),
                        "status": status,
                        "status_reason_code": reason,
                        "expiring_soon_qty": item.expiring_soon_qty,
                        "demand_source": source,
                        "branch_stockout_risk_idr": stockout_risk,
                        "branch_expiry_risk_idr": expiry_risk,
                    }
                )
    return pd.DataFrame(rows)


@dataclass(frozen=True)
class Artifacts:
    metrics: dict[str, Any]
    segments: pd.DataFrame
    costs: pd.DataFrame


def load_artifacts(directory: Path) -> Artifacts | None:
    """``None`` when forecasting has not run yet; raises if a file exists but is corrupt."""
    metrics_path = directory / "metrics.json"
    if not metrics_path.exists():
        return None
    try:
        metrics = json.loads(metrics_path.read_text(encoding="utf-8"))
        segments = pd.read_csv(directory / "backtest_segments.csv")
        costs = pd.read_csv(directory / "cost_simulation.csv")
    except (OSError, ValueError) as exc:
        raise DashboardDataError(
            f"Cannot read forecasting artifacts in {directory}: {exc}"
        ) from exc
    return Artifacts(metrics=metrics, segments=segments, costs=costs)


# ---------------------------------------------------------------------------
# Translations (EN / ID, switchable live)
# ---------------------------------------------------------------------------
TEXT: dict[str, dict[str, str]] = {
    "title": {"en": "ParLine analytics", "id": "Analitik ParLine"},
    "tagline": {"en": "Analytics · simulated chain", "id": "Analitik · jaringan simulasi"},
    "money_at_risk": {"en": "Money at risk today", "id": "Uang berisiko hari ini"},
    "risk_caption": {
        "en": "across {n} branches: stockout or expiry risk, whichever is higher (simulated)",
        "id": "di {n} cabang: risiko kehabisan stok atau kedaluwarsa, mana yang lebih besar "
        "(simulasi)",
    },
    "chip_history": {"en": "History {start} → {end}", "id": "Riwayat {start} → {end}"},
    "chip_as_of": {"en": "As of {date}", "id": "Per {date}"},
    "chip_window": {"en": "KPIs: last {n} days", "id": "KPI: {n} hari terakhir"},
    "kpi_period": {
        "en": "{start} → {end} · {branches}. Changes compare with the previous {n} days.",
        "id": "{start} → {end} · {branches}. Perubahan dibanding {n} hari sebelumnya.",
    },
    "subtitle": {
        "en": "Inventory health, forecast calibration and reorder cost for a fictional chain.",
        "id": "Kesehatan stok, kalibrasi prakiraan, dan biaya pemesanan untuk jaringan fiktif.",
    },
    "simulated_banner": {
        "en": "**Simulated demo data.** Every number on this page comes from deterministic "
        "simulated data for a fictional retail chain. Not real business results.",
        "id": "**Data demo simulasi.** Semua angka di halaman ini berasal dari data simulasi "
        "deterministik untuk jaringan ritel fiktif. Bukan hasil bisnis nyata.",
    },
    "language": {"en": "Language", "id": "Bahasa"},
    "filters": {"en": "Filters", "id": "Filter"},
    "branches": {"en": "Branches", "id": "Cabang"},
    "window_days": {"en": "KPI window (days)", "id": "Jendela KPI (hari)"},
    "category": {"en": "Category", "id": "Kategori"},
    "all_categories": {"en": "All categories", "id": "Semua kategori"},
    "variant": {"en": "Backtest horizon", "id": "Horizon backtest"},
    "segment": {"en": "Cost segment", "id": "Segmen biaya"},
    "tab_overview": {"en": "Overview", "id": "Ringkasan"},
    "tab_inventory": {"en": "Inventory risk", "id": "Risiko stok"},
    "tab_accuracy": {"en": "Forecast accuracy", "id": "Akurasi prakiraan"},
    "tab_cost": {"en": "Cost simulation", "id": "Simulasi biaya"},
    "revenue": {"en": "Revenue", "id": "Pendapatan"},
    "stockout_rate": {"en": "Stockout rate", "id": "Tingkat kehabisan stok"},
    "lost_sales": {"en": "Est. lost sales", "id": "Perkiraan penjualan hilang"},
    "waste_cost": {"en": "Waste cost", "id": "Biaya waste"},
    "waste_rate": {"en": "Waste rate", "id": "Tingkat waste"},
    "waste_rate_help": {
        "en": "Perishable SKUs only: wasted units / (sold + wasted units).",
        "id": "Hanya SKU mudah rusak: unit terbuang / (unit terjual + terbuang).",
    },
    "lost_sales_help": {
        "en": "Estimated from observable data only: recent non-stockout demand on stockout days.",
        "id": "Diperkirakan hanya dari data yang teramati: permintaan terbaru tanpa kehabisan "
        "stok pada hari kehabisan stok.",
    },
    "daily_stockout": {"en": "Daily stockout rate", "id": "Tingkat kehabisan stok harian"},
    "by_branch": {
        "en": "Stockouts and lost sales by branch",
        "id": "Kehabisan stok dan penjualan hilang per cabang",
    },
    "show_data": {"en": "Show data table", "id": "Tampilkan tabel data"},
    "status_by_branch": {
        "en": "Current inventory status by branch (SKUs)",
        "id": "Status stok saat ini per cabang (SKU)",
    },
    "exceptions": {"en": "Exceptions to act on", "id": "Pengecualian yang perlu ditindak"},
    "abc_xyz": {"en": "ABC-XYZ segmentation (SKUs)", "id": "Segmentasi ABC-XYZ (SKU)"},
    "abc_xyz_help": {
        "en": "ABC: share of revenue (A = top 80 %). XYZ: weekly demand variability "
        "(X = steady, Z = erratic). Last 364 days, chain-wide.",
        "id": "ABC: porsi pendapatan (A = 80 % teratas). XYZ: variabilitas permintaan mingguan "
        "(X = stabil, Z = tidak menentu). 364 hari terakhir, seluruh jaringan.",
    },
    "waste_top": {"en": "Highest perishable waste cost", "id": "Biaya waste tertinggi"},
    "accuracy_intro": {
        "en": "Rolling-origin backtest from `backend/artifacts/metrics.json`. Stockout days are "
        "excluded from scoring because censored sales understate demand.",
        "id": "Backtest rolling-origin dari `backend/artifacts/metrics.json`. Hari kehabisan "
        "stok dikecualikan karena penjualan tersensor meremehkan permintaan.",
    },
    "coverage_chart": {
        "en": "p90 coverage by model (target 90 %)",
        "id": "Cakupan p90 per model (target 90 %)",
    },
    "coverage_by_horizon": {
        "en": "p90 coverage by forecast day",
        "id": "Cakupan p90 per hari prakiraan",
    },
    "window_coverage": {
        "en": "7-day order-window totals: p90 coverage",
        "id": "Total jendela pesanan 7 hari: cakupan p90",
    },
    "coverage_note": {
        "en": "p90 coverage = share of actuals at or below the p90 forecast (target 90 %). "
        "Interval coverage = share inside [p10, p90] (nominal 80 %).",
        "id": "Cakupan p90 = porsi nilai aktual di bawah atau sama dengan prakiraan p90 "
        "(target 90 %). Cakupan interval = porsi di dalam [p10, p90] (nominal 80 %).",
    },
    "no_artifacts": {
        "en": "Forecasting artifacts not found. Run `cd backend && python -m data.forecasting`.",
        "id": "Artefak prakiraan tidak ditemukan. Jalankan `cd backend && python -m "
        "data.forecasting`.",
    },
    "cost_intro": {
        "en": "**Evaluation only.** Each model's reorder policy is replayed against the "
        "simulator's latent demand, which a real store would never observe. Stockout cost = "
        "lost units x margin; waste cost = expired units x unit cost.",
        "id": "**Hanya untuk evaluasi.** Kebijakan pemesanan tiap model diputar ulang terhadap "
        "permintaan laten simulator, yang tidak pernah teramati di toko nyata. Biaya kehabisan "
        "stok = unit hilang x margin; biaya waste = unit kedaluwarsa x biaya unit.",
    },
    "cost_chart": {
        "en": "Replayed cost at 90 % service level (IDR)",
        "id": "Biaya replay pada tingkat layanan 90 % (IDR)",
    },
    "sl_sweep": {
        "en": "LightGBM + conformal: total cost by service level (IDR)",
        "id": "LightGBM + konformal: total biaya per tingkat layanan (IDR)",
    },
    "stockout": {"en": "Stockout", "id": "Kehabisan stok"},
    "waste": {"en": "Waste", "id": "Waste"},
    "total": {"en": "Total", "id": "Total"},
    "target": {"en": "Target 90 %", "id": "Target 90 %"},
    "source": {"en": "Source", "id": "Sumber"},
    "generated_at": {"en": "generated", "id": "dibuat"},
    "demand_fallback": {
        "en": "No production forecast found: inventory status uses recent sales history.",
        "id": "Prakiraan produksi tidak ditemukan: status stok memakai riwayat penjualan terbaru.",
    },
    "no_exceptions": {"en": "No exceptions for this filter.", "id": "Tidak ada pengecualian."},
    "select_branch": {"en": "Select at least one branch.", "id": "Pilih minimal satu cabang."},
    "date": {"en": "Date", "id": "Tanggal"},
    "as_of": {"en": "as of", "id": "per"},
    "model": {"en": "Model", "id": "Model"},
    "policy": {"en": "Policy", "id": "Kebijakan"},
    "service_level": {"en": "Service level", "id": "Tingkat layanan"},
    "forecast_day": {"en": "Days ahead", "id": "Hari ke depan"},
    "skus": {"en": "SKUs", "id": "SKU"},
    "accuracy_table": {"en": "Backtest metrics by model", "id": "Metrik backtest per model"},
    "cost_table": {"en": "Replayed cost by policy", "id": "Biaya replay per kebijakan"},
}

STATUS_LABELS = {
    "critical": {"en": "Critical", "id": "Kritis"},
    "low": {"en": "Low", "id": "Rendah"},
    "overstock": {"en": "Overstock", "id": "Kelebihan"},
    "healthy": {"en": "Healthy", "id": "Sehat"},
}
# Same wording as the mobile app (mobile/lib/l10n/app_*.arb, category*).
CATEGORY_LABELS = {
    "bakery": {"en": "Bakery", "id": "Roti & kue"},
    "ready_meals": {"en": "Ready meals", "id": "Makanan siap saji"},
    "chilled_dairy": {"en": "Chilled & dairy", "id": "Dingin & susu"},
    "beverages": {"en": "Beverages", "id": "Minuman"},
    "snacks": {"en": "Snacks", "id": "Camilan"},
    "pantry": {"en": "Pantry", "id": "Bahan pokok"},
    "household": {"en": "Household", "id": "Rumah tangga"},
}
MODEL_LABELS = {
    "seasonal_naive": {"en": "Seasonal naive", "id": "Naif musiman"},
    "auto_ets": {"en": "AutoETS", "id": "AutoETS"},
    "lgbm_quantile_raw": {"en": "LightGBM quantile (raw)", "id": "LightGBM kuantil (mentah)"},
    "lgbm_error_buffer": {"en": "LightGBM + error buffer", "id": "LightGBM + buffer galat"},
    "lgbm_conformal": {"en": "LightGBM + conformal", "id": "LightGBM + konformal"},
    "lgbm_conformal_observed_totals": {
        "en": "Conformal, observed totals (ablation)",
        "id": "Konformal, total teramati (ablasi)",
    },
    "as_simulated_store_heuristic": {
        "en": "Simulated store heuristic (reference)",
        "id": "Heuristik toko simulasi (acuan)",
    },
}
# Table columns: label per language and how the value is formatted (see app.py `table`).
COLUMNS: dict[str, tuple[dict[str, str], str]] = {
    "branch_id": ({"en": "Branch", "id": "Cabang"}, "text"),
    "branch_name": ({"en": "Name", "id": "Nama"}, "text"),
    "sku_id": ({"en": "SKU", "id": "SKU"}, "text"),
    "name": ({"en": "Item", "id": "Barang"}, "text"),
    "category": ({"en": "Category", "id": "Kategori"}, "text"),
    "status": ({"en": "Status", "id": "Status"}, "text"),
    "status_reason_code": ({"en": "Reason code", "id": "Kode alasan"}, "text"),
    "sale_date": ({"en": "Date", "id": "Tanggal"}, "date"),
    "sku_days": ({"en": "SKU-days", "id": "SKU-hari"}, "int"),
    "stockout_days": ({"en": "Stockout days", "id": "Hari kehabisan"}, "int"),
    "stockout_rate_pct": ({"en": "Stockout rate", "id": "Tingkat kehabisan"}, "pct"),
    "stockout_episodes": ({"en": "Episodes", "id": "Episode"}, "int"),
    "est_lost_units": ({"en": "Est. lost units", "id": "Perk. unit hilang"}, "dec1"),
    "est_lost_sales_idr": ({"en": "Est. lost sales", "id": "Perk. penjualan hilang"}, "idr"),
    "est_lost_margin_idr": ({"en": "Est. lost margin", "id": "Perk. margin hilang"}, "idr"),
    "loss_rank": ({"en": "Rank", "id": "Peringkat"}, "int"),
    "revenue_idr": ({"en": "Revenue", "id": "Pendapatan"}, "idr"),
    "waste_cost_idr": ({"en": "Waste cost", "id": "Biaya waste"}, "idr"),
    "on_hand_qty": ({"en": "On hand", "id": "Stok ada"}, "int"),
    "on_order_qty": ({"en": "On order", "id": "Dipesan"}, "int"),
    "avg_daily_demand_p50": ({"en": "Daily demand (p50)", "id": "Permintaan harian (p50)"}, "dec1"),
    "days_of_cover": ({"en": "Days of cover", "id": "Hari cukup"}, "dec1"),
    "expiring_soon_qty": ({"en": "Expiring ≤ 48 h", "id": "Kedaluwarsa ≤ 48 jam"}, "int"),
    "shelf_life_days": ({"en": "Shelf life (days)", "id": "Umur simpan (hari)"}, "int"),
    "received_units": ({"en": "Received", "id": "Diterima"}, "int"),
    "sold_units": ({"en": "Sold", "id": "Terjual"}, "int"),
    "waste_units": ({"en": "Wasted", "id": "Terbuang"}, "int"),
    "waste_rate_pct": ({"en": "Waste rate", "id": "Tingkat waste"}, "pct"),
    "waste_quartile": ({"en": "Waste quartile", "id": "Kuartil waste"}, "int"),
    "expiry_risk_idr": ({"en": "Expiry risk", "id": "Risiko kedaluwarsa"}, "idr"),
    "policy": ({"en": "Policy", "id": "Kebijakan"}, "text"),
    "service_level": ({"en": "Service level", "id": "Tingkat layanan"}, "dec2"),
    "fill_rate_pct": ({"en": "Fill rate", "id": "Fill rate"}, "pct"),
    "stockout_cost_idr": ({"en": "Stockout cost", "id": "Biaya kehabisan"}, "idr"),
    "total_cost_idr": ({"en": "Total cost", "id": "Total biaya"}, "idr"),
    "vs_latent_pct": ({"en": "vs latent demand", "id": "vs permintaan laten"}, "pct"),
    "vs_adjusted_observed_pct": (
        {"en": "vs adjusted observed", "id": "vs teramati (disesuaikan)"},
        "pct",
    ),
    "n_windows": ({"en": "Windows", "id": "Jendela"}, "int"),
    "MASE": ({"en": "MASE", "id": "MASE"}, "dec3"),
    "WAPE %": ({"en": "WAPE", "id": "WAPE"}, "pct"),
    "Bias %": ({"en": "Bias", "id": "Bias"}, "pct"),
    "Pinball p90": ({"en": "Pinball p90", "id": "Pinball p90"}, "dec3"),
    "p90 coverage %": ({"en": "p90 coverage", "id": "Cakupan p90"}, "pct"),
    "p10-p90 coverage %": ({"en": "p10–p90 coverage", "id": "Cakupan p10–p90"}, "pct"),
}

WINDOW_METHOD_MODELS = {
    "seasonal_naive_normal_sum": "seasonal_naive",
    "auto_ets_normal_sum": "auto_ets",
    "lgbm_raw_normal_sum": "lgbm_quantile_raw",
    "lgbm_error_buffer_normal_sum": "lgbm_error_buffer",
    "lgbm_conformal_window": "lgbm_conformal",
}


def t(key: str, language: str, **values: Any) -> str:
    text = TEXT[key][language]
    return text.format(**values) if values else text


def column_label(column: str, language: str) -> str:
    return COLUMNS[column][0][language] if column in COLUMNS else column


DECIMALS = {"idr": 0, "int": 0, "pct": 1, "dec1": 1, "dec2": 2, "dec3": 3}


def styled_table(frame: pd.DataFrame, language: str) -> Any:
    """A Styler that formats numbers the way the rest of the page does in each language.

    The underlying values stay numeric, so sorting a column in the table still works.
    """
    thousands, decimal = (".", ",") if language == "id" else (",", ".")
    styler = frame.style
    for kind, decimals in DECIMALS.items():
        columns = [c for c in frame.columns if c in COLUMNS and COLUMNS[c][1] == kind]
        if columns:
            styler = styler.format(
                subset=columns,
                precision=decimals,
                thousands=thousands,
                decimal=decimal,
                na_rep="—",
            )
    return styler


def model_label(name: str, language: str) -> str:
    return MODEL_LABELS.get(name, {}).get(language, name)


# ---------------------------------------------------------------------------
# Number formatting (id uses "." for thousands and "," for decimals)
# ---------------------------------------------------------------------------
def format_number(value: float, decimals: int, language: str) -> str:
    text = f"{value:,.{decimals}f}"
    if language == "id":
        text = text.replace(",", "\u0000").replace(".", ",").replace("\u0000", ".")
    return text


def format_idr(value: float, language: str) -> str:
    return f"Rp {format_number(round(value), 0, language)}"


def format_idr_short(value: float, language: str) -> str:
    """Compact money for tiles: Rp 1.13 B / Rp 1,13 M (miliar)."""
    units = (
        [(1e9, "B"), (1e6, "M"), (1e3, "K")]
        if language == "en"
        else [(1e9, "M"), (1e6, "jt"), (1e3, "rb")]
    )
    for size, suffix in units:
        if abs(value) >= size:
            decimals = 0 if size == 1e3 else 2
            return f"Rp {format_number(value / size, decimals, language)} {suffix}"
    return format_idr(value, language)


def format_pct(value: float | None, language: str, decimals: int = 1) -> str:
    if value is None or pd.isna(value):
        return "n/a"
    return f"{format_number(value, decimals, language)} %"


MONTHS = {
    "en": ("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"),
    "id": ("Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"),
}


def format_date(value: Any, language: str) -> str:
    """``1 Dec 2024`` / ``1 Des 2024`` (the mobile app's day-month order)."""
    day = pd.Timestamp(value)
    return f"{day.day} {MONTHS[language][day.month - 1]} {day.year}"


def format_signed(value: float, decimals: int, language: str, suffix: str) -> str:
    """``+3.2 %`` / ``-0,4 pp``. A leading ASCII minus tells st.metric the change is down."""
    sign = "+" if value > 0 else "-" if value < 0 else ""
    return f"{sign}{format_number(abs(value), decimals, language)} {suffix}"


def relative_change(current: float, previous: float) -> float | None:
    """Percent change versus the previous window; ``None`` when there is no base to compare."""
    if previous is None or pd.isna(previous) or previous == 0:
        return None
    return 100.0 * (current - previous) / previous


def money_at_risk(inventory: pd.DataFrame) -> int:
    """Sum over branches of max(stockout risk, expiry risk), as on the mobile Overview."""
    if inventory.empty:
        return 0
    per_branch = inventory.groupby("branch_id")[
        ["branch_stockout_risk_idr", "branch_expiry_risk_idr"]
    ].first()
    return int(per_branch.max(axis=1).sum())


# ---------------------------------------------------------------------------
# Chart styling (reference data-viz palette; light surface)
# ---------------------------------------------------------------------------
SERIES_1 = "#257de0"  # blue: the single hue for one-series charts
SERIES_2 = "#f47230"  # orange: second categorical slot
STATUS_COLORS = {  # reserved status palette, always paired with a text label
    "critical": "#dc3c3d",
    "low": "#fbb315",
    "overstock": "#f18a59",
    "healthy": "#0aac23",
}
INK_PRIMARY = "#101828"  # text tokens of docs/UX_SPEC.md §3.2
INK_SECONDARY = "#475467"
GRID = "#eaecf0"
AXIS = "#d0d5dd"
SURFACE = "#ffffff"
SEQUENTIAL_BLUE = ["#cce3fd", "#9dc8f7", "#6aabf1", "#338ced", "#2370cd", "#1757ac", "#0e3d7e"]
FONT = "PlusJakartaSans, system-ui, -apple-system, 'Segoe UI', sans-serif"


def style(fig: go.Figure, *, title: str, height: int = 360, legend: bool = False) -> go.Figure:
    fig.update_layout(
        title={
            "text": title,
            "font": {"size": 16, "color": INK_PRIMARY, "weight": 700},
            "x": 0,
            "xanchor": "left",
            "xref": "container",
        },
        height=height,
        margin={"l": 8, "r": 16, "t": 64, "b": 8},
        paper_bgcolor=SURFACE,
        plot_bgcolor=SURFACE,
        font={"family": FONT, "color": INK_SECONDARY, "size": 12},
        showlegend=legend,
        legend={
            "orientation": "h",
            "yanchor": "bottom",
            "y": 1.0,
            "x": 0,
            "title": None,
            "traceorder": "normal",
        },
        hoverlabel={
            "bgcolor": SURFACE,
            "bordercolor": GRID,
            "font": {"color": INK_PRIMARY, "family": FONT},
        },
        bargap=0.35,
        barcornerradius=4,
    )
    # automargin keeps tick labels inside the figure instead of clipping them.
    fig.update_xaxes(showgrid=False, linecolor=AXIS, ticks="", zeroline=False, automargin=True)
    fig.update_yaxes(gridcolor=GRID, linecolor=AXIS, zeroline=False, automargin=True)
    return fig


def daily_stockout_chart(frame: pd.DataFrame, language: str) -> go.Figure:
    fig = go.Figure(
        go.Scatter(
            x=frame["sale_date"],
            y=frame["stockout_rate_pct"],
            mode="lines",
            line={"color": SERIES_1, "width": 2},
            name=t("stockout_rate", language),
            hovertemplate="%{x|%Y-%m-%d}: %{y:.1f} %<extra></extra>",
        )
    )
    fig.update_yaxes(ticksuffix=" %", rangemode="tozero")
    fig.update_layout(hovermode="x unified")
    return style(fig, title=t("daily_stockout", language), height=300)


def status_by_branch_chart(inventory: pd.DataFrame, language: str) -> go.Figure:
    counts = (
        inventory.groupby(["branch_id", "status"])
        .size()
        .unstack(fill_value=0)
        .reindex(columns=list(STATUS_ORDER), fill_value=0)
        .sort_index(ascending=False)
    )
    fig = go.Figure()
    for status in STATUS_ORDER:
        label = STATUS_LABELS[status][language]
        fig.add_bar(
            y=counts.index,
            x=counts[status],
            orientation="h",
            name=label,
            marker={"color": STATUS_COLORS[status], "line": {"color": SURFACE, "width": 2}},
            hovertemplate=f"%{{y}} · {label}: %{{x}}<extra></extra>",
        )
    fig.update_layout(barmode="stack", barcornerradius=0)
    fig.update_xaxes(title=t("skus", language), showgrid=True, gridcolor=GRID)
    return style(fig, title=t("status_by_branch", language), height=300, legend=True)


def abc_xyz_heatmap(segments: pd.DataFrame, language: str) -> go.Figure:
    grid = (
        segments.groupby(["abc_class", "xyz_class"])
        .size()
        .unstack(fill_value=0)
        .reindex(index=["A", "B", "C"], columns=["X", "Y", "Z"], fill_value=0)
    )
    fig = go.Figure(
        go.Heatmap(
            z=grid.values,
            x=grid.columns,
            y=grid.index,
            colorscale=[[i / (len(SEQUENTIAL_BLUE) - 1), c] for i, c in enumerate(SEQUENTIAL_BLUE)],
            zmin=0,
            text=grid.values,
            texttemplate="%{text}",
            textfont={"size": 14},
            xgap=2,
            ygap=2,
            hovertemplate="%{y}%{x}: %{z} " + t("skus", language) + "<extra></extra>",
            colorbar={"title": t("skus", language), "thickness": 10},
        )
    )
    fig.update_yaxes(autorange="reversed", showgrid=False)
    return style(fig, title=t("abc_xyz", language), height=300)


def top_waste_chart(waste: pd.DataFrame, language: str, limit: int = 10) -> go.Figure:
    top = waste.nlargest(limit, "waste_cost_idr").iloc[::-1]
    labels = top["branch_id"] + " · " + top["name"]
    fig = go.Figure(
        go.Bar(
            y=labels,
            x=top["waste_cost_idr"],
            orientation="h",
            marker={"color": SERIES_1},
            text=[format_idr_short(v, language) for v in top["waste_cost_idr"]],
            textposition="outside",
            textfont={"color": INK_PRIMARY},
            hovertemplate="%{y}: Rp %{x:,.0f}<extra></extra>",
        )
    )
    fig.update_xaxes(
        showticklabels=False, showgrid=False, range=[0, float(top["waste_cost_idr"].max()) * 1.2]
    )
    return style(fig, title=t("waste_top", language), height=380)


def coverage_chart(models: list[dict[str, Any]], language: str) -> go.Figure:
    """Dot plot: the values sit close to 90 %, and bars would need a truncated baseline."""
    names = [model_label(m["model_name"], language) for m in models]
    values = [m["coverage_p90_pct"] for m in models]
    fig = go.Figure(
        go.Scatter(
            x=values,
            y=names,
            mode="markers+text",
            marker={"color": SERIES_1, "size": 12, "line": {"color": SURFACE, "width": 2}},
            text=[format_pct(v, language) for v in values],
            # Labels sit on the side away from the 90 % target line.
            textposition=["middle left" if v < 90 else "middle right" for v in values],
            textfont={"color": INK_PRIMARY},
            hovertemplate="%{y}: %{x:.2f} %<extra></extra>",
        )
    )
    fig.add_vline(
        x=90,
        line={"color": INK_PRIMARY, "width": 1.5, "dash": "dash"},
        annotation_text=t("target", language),
        annotation_position="top",
        annotation_font={"color": INK_PRIMARY},
    )
    low, high = min([*values, 90.0]), max([*values, 90.0])
    fig.update_xaxes(range=[low - 3, high + 3], ticksuffix=" %", showgrid=True, gridcolor=GRID)
    fig.update_yaxes(autorange="reversed", showgrid=False)
    return style(fig, title=t("coverage_chart", language))


def coverage_by_horizon_chart(segments: pd.DataFrame, variant: str, language: str) -> go.Figure:
    rows = segments[(segments["variant"] == variant) & (segments["dimension"] == "horizon_day")]
    fig = go.Figure()
    for name, color in (("lgbm_conformal", SERIES_1), ("lgbm_quantile_raw", SERIES_2)):
        part = rows[rows["model_name"] == name].copy()
        part["day"] = part["value"].astype(int)
        part = part.sort_values("day")
        fig.add_scatter(
            x=part["day"],
            y=part["coverage_p90_pct"],
            mode="lines+markers",
            name=model_label(name, language),
            line={"color": color, "width": 2},
            marker={"size": 8, "line": {"color": SURFACE, "width": 2}},
            hovertemplate="%{x}: %{y:.1f} %<extra>" + model_label(name, language) + "</extra>",
        )
    # The target is named in the legend: an in-plot label would sit on the data points.
    fig.add_hline(y=90, line={"color": INK_PRIMARY, "width": 1.5, "dash": "dash"})
    fig.add_scatter(
        x=[None],
        y=[None],
        mode="lines",
        name=t("target", language),
        line={"color": INK_PRIMARY, "width": 1.5, "dash": "dash"},
        hoverinfo="skip",
    )
    fig.update_xaxes(title=t("forecast_day", language), dtick=1 if variant == "h14" else 5)
    fig.update_yaxes(ticksuffix=" %")
    fig = style(fig, title=t("coverage_by_horizon", language), legend=True)
    # In a half-width card the three legend entries wrap to two rows: leave room for both
    # between the title and the plot, so the legend never sits on the title.
    # The title keeps the height it has on the other cards (as in a 64 px top margin).
    fig.update_layout(
        margin_t=104,
        title={"y": 1 - 26 / fig.layout.height, "yanchor": "middle", "yref": "container"},
    )
    return fig


def window_coverage_frame(metrics: dict[str, Any], language: str) -> pd.DataFrame:
    methods = metrics["window_total_coverage"]["methods"]
    rows = []
    for key, model in WINDOW_METHOD_MODELS.items():
        if key in methods:
            rows.append(
                {
                    t("model", language): model_label(model, language),
                    "vs_latent_pct": methods[key]["coverage_p90_vs_latent_pct"],
                    "vs_adjusted_observed_pct": methods[key][
                        "coverage_p90_vs_adjusted_observed_pct"
                    ],
                    "n_windows": methods[key]["n_windows"],
                }
            )
    return pd.DataFrame(rows)


def window_coverage_chart(frame: pd.DataFrame, language: str) -> go.Figure:
    names = frame[t("model", language)]
    values = frame["vs_adjusted_observed_pct"]
    fig = go.Figure(
        go.Bar(
            y=names,
            x=values,
            orientation="h",
            marker={"color": SERIES_1},
            text=[format_pct(v, language) for v in values],
            # Outside the bar end: an inside label collides with the 90 % line near the target.
            textposition="outside",
            textfont={"color": INK_PRIMARY},
            cliponaxis=False,
            hovertemplate="%{y}: %{x:.2f} %<extra></extra>",
        )
    )
    fig.add_vline(
        x=90,
        line={"color": INK_PRIMARY, "width": 1.5, "dash": "dash"},
        annotation_text=t("target", language),
        annotation_position="top",
        annotation_font={"color": INK_PRIMARY},
    )
    fig.update_xaxes(
        range=[0, 100],
        ticksuffix=" %",
        showgrid=True,
        gridcolor=GRID,
        tickvals=[0, 20, 40, 60, 80, 100],
    )
    fig.update_yaxes(autorange="reversed", showgrid=False)
    return style(fig, title=t("window_coverage", language))


def cost_frame(costs: pd.DataFrame, segment: str) -> pd.DataFrame:
    rows = costs[costs["segment"] == segment]
    at_90 = rows[(rows["service_level"] == 0.9) | rows["service_level"].isna()]
    order = [*MODEL_ORDER, "lgbm_conformal_observed_totals", "as_simulated_store_heuristic"]
    return at_90.set_index("policy").reindex([p for p in order if p in set(at_90["policy"])])


def cost_chart(frame: pd.DataFrame, language: str) -> go.Figure:
    names = [model_label(p, language) for p in frame.index]
    fig = go.Figure()
    for column, key, color in (
        ("stockout_cost_idr", "stockout", SERIES_1),
        ("waste_cost_idr", "waste", SERIES_2),
    ):
        fig.add_bar(
            y=names,
            x=frame[column],
            orientation="h",
            name=t(key, language),
            marker={"color": color, "line": {"color": SURFACE, "width": 2}},
            hovertemplate="%{y}: Rp %{x:,.0f}<extra>" + t(key, language) + "</extra>",
        )
    fig.add_scatter(
        y=names,
        x=frame["total_cost_idr"],
        mode="text",
        text=[format_idr_short(v, language) for v in frame["total_cost_idr"]],
        textposition="middle right",
        textfont={"color": INK_PRIMARY},
        showlegend=False,
        hoverinfo="skip",
    )
    fig.update_layout(barmode="stack", barcornerradius=0)
    fig.update_yaxes(autorange="reversed", showgrid=False)
    fig.update_xaxes(
        showgrid=True,
        gridcolor=GRID,
        tickprefix="Rp ",
        range=[0, float(frame["total_cost_idr"].max()) * 1.18],
    )
    return style(fig, title=t("cost_chart", language), height=400, legend=True)


def service_level_sweep_chart(costs: pd.DataFrame, segment: str, language: str) -> go.Figure:
    rows = costs[(costs["policy"] == "lgbm_conformal") & (costs["segment"] == segment)]
    rows = rows.sort_values("service_level")
    fig = go.Figure(
        go.Scatter(
            x=rows["service_level"],
            y=rows["total_cost_idr"],
            mode="lines+markers+text",
            line={"color": SERIES_1, "width": 2},
            marker={"size": 8, "line": {"color": SURFACE, "width": 2}},
            text=[format_idr_short(v, language) for v in rows["total_cost_idr"]],
            textposition="top center",
            textfont={"color": INK_PRIMARY},
            hovertemplate="%{x:.2f}: Rp %{y:,.0f}<extra></extra>",
        )
    )
    fig.update_xaxes(
        title=t("service_level", language), tickformat=".2f", tickvals=list(rows["service_level"])
    )
    fig.update_yaxes(tickprefix="Rp ", range=[0, float(rows["total_cost_idr"].max()) * 1.2])
    return style(fig, title=t("sl_sweep", language), height=340)
