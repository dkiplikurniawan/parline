"""Streamlit dashboard smoke test (AppTest) plus its formatting and visual-layer helpers."""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

import pandas as pd
import pytest
from streamlit.testing.v1 import AppTest

DASHBOARD_DIR = Path(__file__).resolve().parents[2] / "dashboard"
APP_PATH = DASHBOARD_DIR / "app.py"
# Loaded under its own name: a bare `import utils` with dashboard/ first on sys.path would let
# dashboard/app.py shadow the backend's `app` package.
_spec = importlib.util.spec_from_file_location(
    "parline_dashboard_utils", DASHBOARD_DIR / "utils.py"
)
assert _spec is not None and _spec.loader is not None
dashboard_utils = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(dashboard_utils)
_ui_spec = importlib.util.spec_from_file_location("parline_dashboard_ui", DASHBOARD_DIR / "ui.py")
assert _ui_spec is not None and _ui_spec.loader is not None
dashboard_ui = importlib.util.module_from_spec(_ui_spec)
_ui_spec.loader.exec_module(dashboard_ui)


@pytest.fixture(autouse=True)
def restore_main_module():
    """AppTest runs dashboard/app.py as a new ``__main__`` module and leaves it in sys.modules.
    A later ``spawn`` worker (the AutoETS pool in test_forecasting.py) would then re-run the
    dashboard script on start-up and die, so each test hands the original module back."""
    main = sys.modules["__main__"]
    yield
    sys.modules["__main__"] = main


def html_bodies(app: AppTest) -> list[str]:
    return [element.proto.body for element in app.get("html")]


@pytest.fixture
def dashboard_env(api_paths: tuple[Path, Path], monkeypatch: pytest.MonkeyPatch) -> Path:
    db_path, artifacts = api_paths
    monkeypatch.setenv("PARLINE_DB_PATH", str(db_path))
    monkeypatch.setenv("PARLINE_ARTIFACTS_DIR", str(artifacts))
    return artifacts


def test_dashboard_renders_all_tabs_in_both_languages(dashboard_env: Path) -> None:
    app = AppTest.from_file(str(APP_PATH), default_timeout=180).run()
    assert not app.exception, [e.value for e in app.exception]
    assert not app.error, [e.value for e in app.error]
    assert [tab.label for tab in app.tabs] == [
        "Overview",
        "Inventory risk",
        "Forecast accuracy",
        "Cost simulation",
    ]
    assert "Simulated demo data" in app.info[0].value
    assert [m.label for m in app.metric][:2] == ["Revenue", "Stockout rate"]
    assert all(m.value for m in app.metric)
    # Every KPI compares with the previous window of real (simulated) history: no fake deltas.
    assert all(m.delta and m.delta[0] in "+-" for m in app.metric), [m.delta for m in app.metric]

    # The hero shows the same money-at-risk total as the mobile Overview.
    inventory = dashboard_utils.current_inventory(
        Path(dashboard_env.parent / "parline.duckdb"), list(dashboard_utils.BRANCHES)
    )
    risk = dashboard_utils.money_at_risk(inventory)
    hero = next(body for body in html_bodies(app) if "rp-hero" in body)
    assert "Money at risk today" in hero
    assert dashboard_utils.format_idr_short(risk, "en") in hero
    assert dashboard_utils.format_idr(risk, "en") in hero  # full value for screen readers

    app.sidebar.radio(key="language").set_value("id").run()
    assert not app.exception, [e.value for e in app.exception]
    assert [tab.label for tab in app.tabs][0] == "Ringkasan"
    assert "Data demo simulasi" in app.info[0].value
    assert any("Uang berisiko hari ini" in body for body in html_bodies(app))
    assert "," in app.metric[1].value  # Indonesian decimal comma

    app.sidebar.multiselect(key="branches").set_value(["BR03"]).run()
    app.sidebar.radio(key="variant").set_value("h14").run()  # the small test run has only h14
    app.sidebar.radio(key="segment_id").set_value("perishable").run()
    app.sidebar.selectbox(key="category_id").set_value("bakery").run()
    assert not app.exception, [e.value for e in app.exception]

    # Filters survive a language switch, and the widgets show the new language's labels.
    app.sidebar.radio(key="language").set_value("en").run()
    assert app.sidebar.radio(key="segment_en").value == "perishable"
    assert app.sidebar.selectbox(key="category_en").value == "bakery"
    assert app.sidebar.selectbox(key="category_en").options[1] == "Bakery"

    app.sidebar.multiselect(key="branches").set_value([]).run()
    assert not app.exception
    assert any("Select at least one branch" in info.value for info in app.info)


def test_dashboard_explains_missing_artifacts(
    dashboard_env: Path, monkeypatch: pytest.MonkeyPatch, tmp_path: Path
) -> None:
    monkeypatch.setenv("PARLINE_ARTIFACTS_DIR", str(tmp_path))
    app = AppTest.from_file(str(APP_PATH), default_timeout=180).run()
    assert not app.exception, [e.value for e in app.exception]
    assert any("python -m data.forecasting" in info.value for info in app.info)


def test_dashboard_reports_a_missing_database(
    monkeypatch: pytest.MonkeyPatch, tmp_path: Path
) -> None:
    monkeypatch.setenv("PARLINE_DB_PATH", str(tmp_path / "missing.duckdb"))
    app = AppTest.from_file(str(APP_PATH), default_timeout=60).run()
    assert not app.exception, [e.value for e in app.exception]
    assert "Database not found" in app.error[0].value


def test_number_formatting_follows_the_language() -> None:
    assert dashboard_utils.format_number(1234567.891, 2, "en") == "1,234,567.89"
    assert dashboard_utils.format_number(1234567.891, 2, "id") == "1.234.567,89"
    assert dashboard_utils.format_idr_short(1_134_637_000, "en") == "Rp 1.13 B"
    assert dashboard_utils.format_idr_short(34_675_397, "id") == "Rp 34,68 jt"
    assert dashboard_utils.format_pct(None, "en") == "n/a"
    assert dashboard_utils.format_pct(8.943, "id") == "8,9 %"
    assert dashboard_utils.format_date("2024-12-01", "en") == "1 Dec 2024"
    assert dashboard_utils.format_date("2026-12-01", "id") == "1 Des 2026"
    assert dashboard_utils.format_signed(3.25, 1, "id", "%") == "+3,2 %"
    assert dashboard_utils.format_signed(-0.44, 1, "en", "pp") == "-0.4 pp"
    assert dashboard_utils.format_signed(0.0, 1, "en", "pp") == "0.0 pp"


def test_change_and_money_at_risk_helpers() -> None:
    assert dashboard_utils.relative_change(110.0, 100.0) == pytest.approx(10.0)
    assert dashboard_utils.relative_change(5.0, 0.0) is None  # no base, no invented delta
    inventory = pd.DataFrame(
        {
            "branch_id": ["BR01", "BR01", "BR02"],
            "branch_stockout_risk_idr": [300, 300, 50],
            "branch_expiry_risk_idr": [100, 100, 80],
        }
    )
    # Per branch the larger of the two risks, counted once per branch.
    assert dashboard_utils.money_at_risk(inventory) == 380
    assert dashboard_utils.money_at_risk(inventory.iloc[0:0]) == 0


def test_tables_format_numbers_in_the_page_language() -> None:
    frame = pd.DataFrame(
        {"branch_id": ["BR01"], "revenue_idr": [1234567], "waste_rate_pct": [8.94]}
    )
    english = dashboard_utils.styled_table(frame, "en").to_html()
    indonesian = dashboard_utils.styled_table(frame, "id").to_html()
    assert "1,234,567" in english and "8.9" in english
    assert "1.234.567" in indonesian and "8,9" in indonesian
    assert dashboard_utils.column_label("revenue_idr", "id") == "Pendapatan"


def test_hero_escapes_text_and_reads_the_full_value() -> None:
    figure = dashboard_ui.HeroFigure(
        label="Money at risk today",
        value="Rp 10.52 M",
        full_value="Rp 10,524,344",
        caption="across 5 branches (simulated)",
    )
    html = dashboard_ui.hero_html("<b>Title</b>", "Subtitle", ["Chip & co"], figure)
    assert "&lt;b&gt;Title&lt;/b&gt;" in html and "<b>" not in html
    assert "Chip &amp; co" in html
    assert '<span aria-hidden="true">Rp 10.52 M</span>' in html
    assert '<span class="rp-sr">Rp 10,524,344</span>' in html
    assert "rp-hero__figure" not in dashboard_ui.hero_html("Title", "Subtitle", [])
