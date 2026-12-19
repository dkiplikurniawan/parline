"""The Flutter mock fixtures must follow the API's response schemas exactly.

Each fixture is validated against the Pydantic response model named in ``index.json`` and
serialised back. The round trip must reproduce the file, so a fixture can neither miss a
field nor carry a field the API does not send.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import numpy as np
import pytest
from pydantic import BaseModel

from app import mock_inputs, schemas
from app.export_fixtures import FIXTURES_DIR, MOCK_TOKENS, PARITY_FILE
from data.reorder import DemandDistribution, ItemState, recommend_order

INDEX = json.loads((FIXTURES_DIR / "index.json").read_text(encoding="utf-8"))
ENTRIES = INDEX["files"]


def test_index_lists_every_fixture_and_discloses_simulated_data() -> None:
    assert INDEX["is_simulated"] is True and "SIMULATED" in INDEX["description"]
    listed = {entry["file"] for entry in ENTRIES}
    on_disk = {p.name for p in FIXTURES_DIR.glob("*.json")} - {"index.json"}
    assert listed == on_disk


@pytest.mark.parametrize("entry", ENTRIES, ids=[e["file"] for e in ENTRIES])
def test_fixture_round_trips_through_the_response_model(entry: dict[str, Any]) -> None:
    # API responses use the API's models; the mock-only decision inputs have their own.
    model: type[BaseModel] = getattr(schemas, entry["schema"], None) or getattr(
        mock_inputs, entry["schema"]
    )
    payload = json.loads((FIXTURES_DIR / entry["file"]).read_text(encoding="utf-8"))
    parsed = model.model_validate(payload)
    assert parsed.model_dump(mode="json") == payload


def test_fixtures_carry_no_real_tokens_and_only_demo_accounts() -> None:
    for role in ("branch_staff", "area_manager"):
        body = json.loads((FIXTURES_DIR / f"login_{role}.json").read_text(encoding="utf-8"))
        assert body["access_token"] in MOCK_TOKENS.values()
        assert body["user"]["is_demo"] is True
    for path in FIXTURES_DIR.glob("*.json"):
        assert "eyJ" not in path.read_text(encoding="utf-8"), f"{path.name} contains a JWT"


def test_recommendation_fixtures_include_chart_series_and_both_languages() -> None:
    english = json.loads((FIXTURES_DIR / "recommendations_BR01_en.json").read_text("utf-8"))
    indonesian = json.loads((FIXTURES_DIR / "recommendations_BR01_id.json").read_text("utf-8"))
    assert english["is_simulated"] is True
    first_en, first_id = english["items"][0], indonesian["items"][0]
    assert first_en["daily"] and first_en["history"]
    assert first_en["recommended_order_qty"] == first_id["recommended_order_qty"]
    assert (
        first_en["explainability"]["top_reasons"][0]["message"]
        != first_id["explainability"]["top_reasons"][0]["message"]
    )


def test_fixture_directory_is_inside_the_flutter_assets() -> None:
    assert Path(__file__).resolve().parents[2] / "mobile/assets/fixtures" == FIXTURES_DIR


class _ExportedWindows:
    """The windows a recommendation reads, rebuilt from one item's exported decision inputs."""

    def __init__(self, levels: list[float], inputs: dict[str, Any], stock: dict[str, Any]) -> None:
        lead = stock["lead_time_days"]
        arrival = 1 + lead

        def dist(values: list[float]) -> DemandDistribution:
            return DemandDistribution(np.asarray(levels), np.asarray(values))

        self.windows = {
            (1, lead): dist(inputs["lead_window"]),
            (arrival, mock_inputs.MOCK_HORIZON_DAYS): dist(inputs["demand_window"]),
        }
        if inputs["shelf_window"] is not None:
            self.windows[(arrival, stock["shelf_life_days"])] = dist(inputs["shelf_window"])

    def window(self, start: int, length: int) -> DemandDistribution:
        return self.windows[(start, length)]


def _load(name: str) -> Any:
    return json.loads((FIXTURES_DIR / name).read_text(encoding="utf-8"))


def test_decision_inputs_alone_reproduce_every_parity_case() -> None:
    """The exported inputs are complete: Python's own policy, fed only with them, gives the
    recorded answers. The Flutter engine is held to the same file."""
    parity = json.loads(PARITY_FILE.read_text(encoding="utf-8"))
    assert parity["is_simulated"] is True
    assert parity["columns"] == list(mock_inputs.PARITY_COLUMNS)
    checked = 0
    for branch in parity["branches"]:
        inputs = _load(f"decision_inputs_{branch['branch_id']}.json")
        stock = {i["sku_id"]: i for i in _load(f"inventory_{branch['branch_id']}.json")["items"]}
        by_sku = {i["sku_id"]: i for i in inputs["items"]}
        assert set(by_sku) == set(stock)
        for row in branch["cases"]:
            case = dict(zip(parity["columns"], row, strict=True))
            item, sku = by_sku[case["sku_id"]], stock[case["sku_id"]]
            state = ItemState(
                is_perishable=sku["is_perishable"],
                shelf_life_days=sku["shelf_life_days"],
                lead_time_days=sku["lead_time_days"],
                min_order_qty=sku["min_order_qty"],
                unit_cost=item["unit_cost"],
                selling_price=item["selling_price"],
                on_hand_qty=case["on_hand_qty"],
                on_order_qty=case["on_order_qty"],
            )
            windows = _ExportedWindows(inputs["window_levels"], item, sku)
            decision = recommend_order(
                state, windows, inputs["horizon_days"], inputs["service_level"]
            )
            assert decision.order_qty == case["recommended_order_qty"]
            assert decision.cap == case["cap"]
            assert decision.expected_stockout_cost_idr == case["expected_stockout_cost_idr"]
            assert decision.expected_waste_cost_idr == case["expected_waste_cost_idr"]
            checked += 1
    assert checked > 1000


def test_parity_file_covers_every_decision_reason_and_message() -> None:
    parity = json.loads(PARITY_FILE.read_text(encoding="utf-8"))
    column = parity["columns"].index("decision_reasons")
    seen: set[str] = set()
    for branch in parity["branches"]:
        for row in branch["cases"]:
            for reason in row[column]:
                seen.add(reason["code"])
                if branch["branch_id"] == "BR01":
                    assert set(reason["message"]) == {"en", "id"}
    assert seen == {"ON_HAND_COVERS", "WASTE_CAP", "MOQ_ROUNDING"}
