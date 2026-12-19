"""ParLine analytics dashboard (Streamlit).

Run from the repository root::

    streamlit run dashboard/app.py

Reads the DuckDB file read-only (``PARLINE_DB_PATH``, default
``backend/parline.duckdb``) and the forecasting artifacts
(``PARLINE_ARTIFACTS_DIR``, default ``backend/artifacts``). All data is simulated.
"""

from __future__ import annotations

import sys
from datetime import timedelta
from pathlib import Path
from typing import Any

import pandas as pd
import streamlit as st

DASHBOARD_DIR = str(Path(__file__).resolve().parent)
if DASHBOARD_DIR not in sys.path:  # `streamlit run` adds it; plain imports may not
    sys.path.insert(0, DASHBOARD_DIR)
import ui  # noqa: E402
import utils as u  # noqa: E402

st.set_page_config(
    page_title="ParLine analytics", page_icon=":material/inventory_2:", layout="wide"
)
st.html(ui.css())

CACHE_SECONDS = 60


@st.cache_data(ttl=CACHE_SECONDS, show_spinner=False)
def cached_provenance(path: str) -> dict[str, Any]:
    return u.provenance(Path(path))


@st.cache_data(ttl=CACHE_SECONDS, show_spinner=False)
def cached_query(
    path: str, name: str, params: tuple[tuple[str, Any], ...] = (), window_days: int | None = None
) -> pd.DataFrame:
    return u.named_query(Path(path), name, dict(params) or None, window_days)


@st.cache_data(ttl=CACHE_SECONDS, show_spinner=False)
def cached_daily(path: str, start: Any, end: Any, branches: tuple[str, ...]) -> pd.DataFrame:
    return u.daily_operations(Path(path), start, end, list(branches))


@st.cache_data(ttl=CACHE_SECONDS, show_spinner=False)
def cached_inventory(path: str, branches: tuple[str, ...]) -> pd.DataFrame:
    return u.current_inventory(Path(path), list(branches))


@st.cache_data(ttl=CACHE_SECONDS, show_spinner=False)
def cached_artifacts(directory: str) -> u.Artifacts | None:
    return u.load_artifacts(Path(directory))


def column_config(columns: list[str], language: str) -> dict[str, Any]:
    """Readable, bilingual headers; numbers are formatted by `u.styled_table`."""
    config: dict[str, Any] = {}
    for column in columns:
        if column not in u.COLUMNS:
            continue
        label = u.column_label(column, language)
        kind = u.COLUMNS[column][1]
        if kind == "date":
            config[column] = st.column_config.DateColumn(label, format="D MMM YYYY")
        else:
            unit = {"idr": " (Rp)", "pct": " (%)"}.get(kind, "")
            config[column] = st.column_config.Column(label + unit)
    return config


def table(frame: pd.DataFrame, language: str) -> None:
    st.dataframe(
        u.styled_table(frame, language),
        hide_index=True,
        width="stretch",
        column_config=column_config(list(frame.columns), language),
    )


def data_table(frame: pd.DataFrame, language: str) -> None:
    with st.expander(u.t("show_data", language), icon=":material/table_rows:"):
        table(frame, language)


def chart(figure: Any) -> None:
    st.plotly_chart(figure, width="stretch", theme=None)


def period_totals(rows: pd.DataFrame) -> dict[str, float]:
    sku_days = rows["sku_days"].sum()
    return {
        "revenue": rows["revenue_idr"].sum(),
        "stockout_rate": (rows["stockout_rate_pct"] * rows["sku_days"]).sum() / sku_days,
        "lost": rows["est_lost_sales_idr"].sum(),
        "waste": rows["waste_cost_idr"].sum(),
    }


def perishable_waste_rate(rows: pd.DataFrame) -> float | None:
    handled = rows["waste_units"].sum() + rows["sold_units"].sum()
    return 100.0 * rows["waste_units"].sum() / handled if handled else None


# ---------------------------------------------------------------------------
# Sidebar: brand, language and filters
# ---------------------------------------------------------------------------
current_language = st.session_state.get("language", "en")
st.sidebar.html(ui.sidebar_brand_html("ParLine", u.t("tagline", current_language)))
language = st.sidebar.radio(
    "Language / Bahasa",
    options=["en", "id"],
    format_func=lambda code: {"en": "English", "id": "Bahasa Indonesia"}[code],
    horizontal=True,
    key="language",
)
st.sidebar.header(u.t("filters", language))
branches = st.sidebar.multiselect(
    u.t("branches", language), options=list(u.BRANCHES), default=list(u.BRANCHES), key="branches"
)
window_days = st.sidebar.slider(u.t("window_days", language), 7, 90, 28, step=7, key="window")


def translated_choice(widget: Any, name: str, label: str, options: list[str], **kwargs: Any) -> Any:
    """A choice widget whose option labels depend on the language.

    The key includes the language, so the browser redraws the translated labels instead of
    keeping the old ones (it would otherwise show a stale label or no selection). The chosen
    value carries over to the other language.
    """
    remembered = st.session_state.get(f"{name}_choice", options[0])
    value = widget(
        label,
        options=options,
        index=options.index(remembered) if remembered in options else 0,
        key=f"{name}_{language}",
        **kwargs,
    )
    st.session_state[f"{name}_choice"] = value
    return value


category = translated_choice(
    st.sidebar.selectbox,
    "category",
    u.t("category", language),
    ["all", *u.CATEGORY_LABELS],
    format_func=lambda c: (
        u.t("all_categories", language) if c == "all" else u.CATEGORY_LABELS[c][language]
    ),
)
artifact_error = None
try:
    artifacts = cached_artifacts(str(u.artifacts_dir()))
except u.DashboardDataError as exc:
    artifacts, artifact_error = None, str(exc)
# Offer only the backtest variants the current metrics.json actually contains.
variants = sorted(artifacts.metrics["variants"], key=lambda v: int(v[1:])) if artifacts else []
variant = st.sidebar.radio(
    u.t("variant", language),
    options=variants or ["h14"],
    format_func=lambda v: f"{v[1:]} d",
    horizontal=True,
    key="variant",
    disabled=not variants,
)
segment = translated_choice(
    st.sidebar.radio,
    "segment",
    u.t("segment", language),
    ["all", "perishable", "non_perishable"],
    format_func=lambda s: {
        "all": {"en": "All SKUs", "id": "Semua SKU"},
        "perishable": {"en": "Perishable", "id": "Mudah rusak"},
        "non_perishable": {"en": "Non-perishable", "id": "Tahan lama"},
    }[s][language],
)

# ---------------------------------------------------------------------------
# Hero and the simulated-data disclosure (always visible)
# ---------------------------------------------------------------------------
title, subtitle = u.t("title", language), u.t("subtitle", language)
db_path = str(u.db_path())
try:
    prov = cached_provenance(db_path)
except u.DashboardDataError as exc:
    st.html(ui.hero_html(title, subtitle, chips=[]))
    st.info(u.t("simulated_banner", language), icon=":material/science:")
    st.error(str(exc))
    st.stop()

selected = tuple(sorted(branches))
history_start = pd.Timestamp(prov["history_start_date"]).date()
end = pd.Timestamp(prov["history_end_date"]).date()
start = end - timedelta(days=window_days - 1)
figure = None
if selected:
    risk = u.money_at_risk(cached_inventory(db_path, selected))
    figure = ui.HeroFigure(
        label=u.t("money_at_risk", language),
        value=u.format_idr_short(risk, language),
        full_value=u.format_idr(risk, language),
        caption=u.t("risk_caption", language, n=len(selected)),
    )
chips = [
    str(prov["dataset_id"]),
    u.t(
        "chip_history",
        language,
        start=u.format_date(prov["history_start_date"], language),
        end=u.format_date(prov["history_end_date"], language),
    ),
    u.t("chip_as_of", language, date=u.format_date(prov["business_as_of_date"], language)),
    u.t("chip_window", language, n=window_days),
]
st.html(ui.hero_html(title, subtitle, chips, figure))
st.info(u.t("simulated_banner", language), icon=":material/science:")

if not branches:
    st.info(u.t("select_branch", language))
    st.stop()
if artifact_error is not None:
    st.error(artifact_error)

tab_overview, tab_inventory, tab_accuracy, tab_cost = st.tabs(
    [
        u.t("tab_overview", language),
        u.t("tab_inventory", language),
        u.t("tab_accuracy", language),
        u.t("tab_cost", language),
    ]
)

# ---------------------------------------------------------------------------
# 1. Overview
# ---------------------------------------------------------------------------
with tab_overview:
    window_params = (("start_date", start), ("end_date", end), ("branch_id", None))
    previous_end = start - timedelta(days=1)
    previous_start = previous_end - timedelta(days=window_days - 1)
    previous_params = (
        ("start_date", previous_start),
        ("end_date", previous_end),
        ("branch_id", None),
    )
    # Deltas compare with the window just before this one, when the history covers it.
    has_previous = previous_start >= history_start

    kpis = cached_query(db_path, "operations_kpis", window_params)
    now = period_totals(kpis[kpis["branch_id"].isin(selected)])
    perishable = cached_query(db_path, "perishable_waste_by_sku", window_params)
    waste_rate = perishable_waste_rate(perishable[perishable["branch_id"].isin(selected)])
    before: dict[str, float | None] = {}
    if has_previous:
        old = cached_query(db_path, "operations_kpis", previous_params)
        before = dict(period_totals(old[old["branch_id"].isin(selected)]))
        old_perishable = cached_query(db_path, "perishable_waste_by_sku", previous_params)
        before["waste_rate"] = perishable_waste_rate(
            old_perishable[old_perishable["branch_id"].isin(selected)]
        )
    daily = cached_daily(db_path, start, end, selected)

    def relative(key: str) -> str | None:
        change = u.relative_change(now[key], before[key]) if has_previous else None
        return None if change is None else u.format_signed(change, 1, language, "%")

    def points(current: float | None, key: str) -> str | None:
        if not has_previous or current is None or before.get(key) is None:
            return None
        return u.format_signed(current - before[key], 1, language, "pp")

    tiles = [
        (
            "revenue",
            ":material/payments:",
            u.format_idr_short(now["revenue"], language),
            relative("revenue"),
            "normal",
            list(daily["revenue_idr"]),
            None,
        ),
        (
            "stockout_rate",
            ":material/remove_shopping_cart:",
            u.format_pct(now["stockout_rate"], language),
            points(now["stockout_rate"], "stockout_rate"),
            "inverse",
            list(daily["stockout_rate_pct"]),
            None,
        ),
        (
            "lost_sales",
            ":material/trending_down:",
            u.format_idr_short(now["lost"], language),
            relative("lost"),
            "inverse",
            None,
            u.t("lost_sales_help", language),
        ),
        (
            "waste_cost",
            ":material/delete:",
            u.format_idr_short(now["waste"], language),
            relative("waste"),
            "inverse",
            list(daily["waste_cost_idr"]),
            None,
        ),
        (
            "waste_rate",
            ":material/eco:",
            u.format_pct(waste_rate, language),
            points(waste_rate, "waste_rate"),
            "inverse",
            None,
            u.t("waste_rate_help", language),
        ),
    ]
    # A wrapping grid (ui.CSS `grid_kpi`): five across on a wide screen, fewer when narrow.
    with st.container(key="grid_kpi"):
        for key, icon, value, delta, delta_color, series, help_text in tiles:
            st.metric(
                u.t(key, language),
                value,
                delta=delta,
                delta_color=delta_color,
                icon=icon,
                help=help_text,
                chart_data=series,
                chart_type="area",
                height="stretch",
            )
    st.caption(
        u.t(
            "kpi_period",
            language,
            start=u.format_date(start, language),
            end=u.format_date(end, language),
            branches=", ".join(selected),
            n=window_days,
        )
    )

    with st.container(border=True, key="card_daily_stockout"):
        chart(u.daily_stockout_chart(daily, language))
        data_table(daily, language)

    with st.container(border=True, key="card_branch_losses"):
        st.subheader(u.t("by_branch", language), anchor=False)
        losses = cached_query(db_path, "branch_stockout_lost_sales", window_params)
        table(losses[losses["branch_id"].isin(selected)], language)

# ---------------------------------------------------------------------------
# 2. Inventory risk
# ---------------------------------------------------------------------------
with tab_inventory:
    inventory = cached_inventory(db_path, selected)
    if (inventory["demand_source"] == "history_fallback").any():
        st.info(u.t("demand_fallback", language))
    if category != "all":
        inventory = inventory[inventory["category"] == category]
    with st.container(key="grid_pair_inventory"):
        with st.container(border=True, key="card_status_by_branch"):
            chart(u.status_by_branch_chart(inventory, language))
        with st.container(border=True, key="card_abc_xyz"):
            abc = cached_query(db_path, "abc_xyz_segmentation", window_days=364)
            if category != "all":
                abc = abc[abc["category"] == category]
            chart(u.abc_xyz_heatmap(abc, language))
            st.caption(u.t("abc_xyz_help", language))

    with st.container(border=True, key="card_exceptions"):
        st.subheader(u.t("exceptions", language), anchor=False)
        # Same hue families as the status chart; the text label always names the status.
        icons = {"critical": "🔴", "low": "🟡", "overstock": "🟠", "healthy": "🟢"}
        exceptions = inventory[inventory["status"] != "healthy"].copy()
        if exceptions.empty:
            st.info(u.t("no_exceptions", language))
        else:
            rank = {status: i for i, status in enumerate(u.STATUS_ORDER)}
            exceptions["rank"] = exceptions["status"].map(rank)
            exceptions = exceptions.sort_values(["rank", "days_of_cover", "branch_id", "sku_id"])
            exceptions["status"] = [
                f"{icons[s]} {u.STATUS_LABELS[s][language]}" for s in exceptions["status"]
            ]
            table(
                exceptions[
                    [
                        "status",
                        "status_reason_code",
                        "branch_id",
                        "sku_id",
                        "name",
                        "on_hand_qty",
                        "on_order_qty",
                        "avg_daily_demand_p50",
                        "days_of_cover",
                        "expiring_soon_qty",
                    ]
                ],
                language,
            )

    waste_rows = cached_query(
        db_path,
        "perishable_waste_by_sku",
        (("start_date", start), ("end_date", end), ("branch_id", None)),
    )
    waste_rows = waste_rows[waste_rows["branch_id"].isin(selected)]
    if category != "all":
        waste_rows = waste_rows[waste_rows["category"] == category]
    if not waste_rows.empty:
        with st.container(border=True, key="card_top_waste"):
            chart(u.top_waste_chart(waste_rows, language))
            data_table(waste_rows, language)

# ---------------------------------------------------------------------------
# 3. Forecast accuracy and calibration (metrics.json only)
# ---------------------------------------------------------------------------
with tab_accuracy:
    if artifacts is None:
        st.info(u.t("no_artifacts", language))
    else:
        metrics = artifacts.metrics
        st.markdown(u.t("accuracy_intro", language))
        st.caption(
            f"{u.t('source', language)}: backend/artifacts/metrics.json · "
            f"{u.t('generated_at', language)} {metrics['generated_at']} · {metrics['disclaimer']}"
        )
        models = metrics["variants"][variant]["models"]
        accuracy = pd.DataFrame(
            [
                {
                    u.t("model", language): u.model_label(m["model_name"], language),
                    "MASE": m["mase"],
                    "WAPE %": m["wape_pct"],
                    "Bias %": m["bias_pct"],
                    "Pinball p90": m["pinball_p90"],
                    "p90 coverage %": m["coverage_p90_pct"],
                    "p10-p90 coverage %": m["interval_coverage_p10_p90_pct"],
                }
                for m in models
            ]
        )
        with st.container(border=True, key="card_accuracy_table"):
            st.subheader(u.t("accuracy_table", language), anchor=False)
            table(accuracy, language)
            st.caption(u.t("coverage_note", language))
        with st.container(key="grid_pair_accuracy"):
            with st.container(border=True, key="card_coverage"):
                chart(u.coverage_chart(models, language))
            with st.container(border=True, key="card_coverage_horizon"):
                chart(u.coverage_by_horizon_chart(artifacts.segments, variant, language))
        window = u.window_coverage_frame(metrics, language)
        with st.container(border=True, key="card_window_coverage"):
            chart(u.window_coverage_chart(window, language))
            data_table(window, language)

# ---------------------------------------------------------------------------
# 4. Cost simulation (evaluation only)
# ---------------------------------------------------------------------------
with tab_cost:
    if artifacts is None:
        st.info(u.t("no_artifacts", language))
    else:
        st.markdown(u.t("cost_intro", language))
        frame = u.cost_frame(artifacts.costs, segment)
        with st.container(border=True, key="card_cost"):
            chart(u.cost_chart(frame, language))
        with st.container(border=True, key="card_service_level"):
            chart(u.service_level_sweep_chart(artifacts.costs, segment, language))
        shown = frame.reset_index()[
            [
                "policy",
                "service_level",
                "fill_rate_pct",
                "waste_rate_pct",
                "stockout_cost_idr",
                "waste_cost_idr",
                "total_cost_idr",
            ]
        ]
        shown["policy"] = [u.model_label(p, language) for p in shown["policy"]]
        # The store heuristic has no service level; show a dash instead of an empty cell.
        shown["service_level"] = [
            "—" if pd.isna(v) else u.format_number(v, 2, language) for v in shown["service_level"]
        ]
        with st.container(border=True, key="card_cost_table"):
            st.subheader(u.t("cost_table", language), anchor=False)
            table(shown, language)
