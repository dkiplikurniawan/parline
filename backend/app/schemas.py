"""Pydantic v2 request / response models. Field names follow API_CONTRACT.md exactly."""

from __future__ import annotations

from datetime import date, datetime
from typing import Annotated, Any, Literal
from uuid import UUID

from pydantic import (
    AfterValidator,
    BaseModel,
    ConfigDict,
    Field,
    WithJsonSchema,
    model_validator,
)

from data.reorder import SERVICE_LEVELS

InventoryStatus = Literal["critical", "low", "overstock", "healthy"]
StatusReason = Literal[
    "OUT_OF_STOCK",
    "COVER_BELOW_LEAD_TIME",
    "COVER_BELOW_SAFETY",
    "SELL_THROUGH_EXCEEDS_SHELF_LIFE",
    "EXPIRING_SOON",
    "EXCESS_COVER",
    "OK",
]
Category = Literal[
    "bakery", "ready_meals", "chilled_dairy", "beverages", "snacks", "pantry", "household"
]


def _check_service_level(value: float) -> float:
    if value not in SERVICE_LEVELS:
        allowed = ", ".join(f"{level:g}" for level in SERVICE_LEVELS)
        raise ValueError(f"must be one of {allowed}")
    return value


# A float restricted to the supported levels. (A Literal of floats would reject "0.95"
# sent as a query-string value, so membership is checked after float parsing.)
ServiceLevel = Annotated[
    float,
    AfterValidator(_check_service_level),
    WithJsonSchema({"type": "number", "enum": list(SERVICE_LEVELS)}),
]


class Strict(BaseModel):
    model_config = ConfigDict(extra="forbid")


# ---------------------------------------------------------------------------
# Errors / health
# ---------------------------------------------------------------------------
class ErrorDetail(BaseModel):
    field: str | None = None
    issue: str | None = None
    po_id: int | None = None


class ErrorBody(BaseModel):
    code: str
    message: str
    details: list[ErrorDetail]
    request_id: str


class ErrorResponse(BaseModel):
    error: ErrorBody


class HealthArtifacts(BaseModel):
    metrics_json: bool
    production_forecast: bool


class HealthData(BaseModel):
    is_simulated: bool
    dataset_id: str
    business_as_of_date: date


class HealthResponse(BaseModel):
    status: Literal["ok", "degraded", "unavailable"]
    version: str
    database: Literal["ok", "unavailable"]
    artifacts: HealthArtifacts | None = None
    data: HealthData | None = None


# ---------------------------------------------------------------------------
# Auth
# ---------------------------------------------------------------------------
class LoginRequest(Strict):
    username: str = Field(min_length=1, max_length=64)
    password: str = Field(min_length=1, max_length=256)


class UserOut(BaseModel):
    user_id: int
    username: str
    display_name: str
    role: Literal["branch_staff", "area_manager"]
    branch_id: str | None
    area_code: str
    is_demo: bool


class LoginResponse(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    expires_in: int
    user: UserOut


# ---------------------------------------------------------------------------
# Branches and inventory
# ---------------------------------------------------------------------------
class BranchExceptions(BaseModel):
    critical: int
    low: int
    overstock: int
    expiring_soon_skus: int


class BranchRisk(BaseModel):
    stockout_risk_idr: int
    expiry_risk_idr: int
    primary_risk: Literal["stockout", "expiry", "none"]


class BranchSummary(BaseModel):
    branch_id: str
    name: str
    store_format: str
    city_label: str
    exceptions: BranchExceptions
    risk: BranchRisk
    open_po_drafts: int
    last_count_at: datetime | None


class BranchListResponse(BaseModel):
    as_of: date
    items: list[BranchSummary]


class InventoryItem(BaseModel):
    sku_id: str
    name: str
    category: Category
    unit: str
    barcode: str
    is_perishable: bool
    shelf_life_days: int
    lead_time_days: int
    min_order_qty: int
    on_hand_qty: int
    on_order_qty: int
    version: int
    status: InventoryStatus
    status_reason_code: StatusReason
    days_of_cover: float
    avg_daily_demand_p50: float
    earliest_expiry_date: date | None
    expiring_soon_qty: int
    last_counted_at: datetime | None
    updated_at: datetime


class StatusCounts(BaseModel):
    critical: int
    low: int
    healthy: int
    overstock: int


class InventoryMeta(BaseModel):
    branch_id: str
    as_of: date
    status_counts: StatusCounts
    demand_source: Literal["forecast", "history_fallback"]


class InventoryPage(BaseModel):
    items: list[InventoryItem]
    page: int
    page_size: int
    total: int
    has_next: bool
    meta: InventoryMeta


# ---------------------------------------------------------------------------
# Stock counts
# ---------------------------------------------------------------------------
class StockCountEvent(Strict):
    client_event_id: UUID
    branch_id: str = Field(min_length=1, max_length=16)
    sku_id: str = Field(min_length=1, max_length=16)
    counted_qty: int = Field(ge=0, le=1_000_000)
    base_version: int = Field(ge=1)
    counted_at: datetime
    note: str | None = Field(default=None, max_length=500)
    resolution: Literal["keep_mine"] | None = None
    supersedes_client_event_id: UUID | None = None

    @model_validator(mode="after")
    def _resolution_needs_supersedes(self) -> StockCountEvent:
        if (self.resolution is None) != (self.supersedes_client_event_id is None):
            raise ValueError(
                "resolution 'keep_mine' and supersedes_client_event_id must be sent together"
            )
        return self


class StockCountBatch(Strict):
    device_id: str | None = Field(default=None, max_length=128)
    events: list[StockCountEvent] = Field(min_length=1)


class ServerSnapshot(BaseModel):
    on_hand_qty: int
    version: int
    updated_at: datetime
    updated_by: str | None
    source: Literal["simulation", "stock_count"]


class StockCountResult(BaseModel):
    client_event_id: UUID
    status: Literal["accepted", "duplicate", "conflict"]
    sku_id: str
    original_status: Literal["accepted", "conflict"] | None = None
    your_counted_qty: int | None = None
    your_base_version: int | None = None
    server_snapshot: ServerSnapshot


class BatchSummary(BaseModel):
    accepted: int
    duplicate: int
    conflict: int


class StockCountBatchResponse(BaseModel):
    results: list[StockCountResult]
    summary: BatchSummary


# ---------------------------------------------------------------------------
# Forecasts / recommendations
# ---------------------------------------------------------------------------
class Quantiles(BaseModel):
    p10: float
    p50: float
    p90: float


class Reason(BaseModel):
    code: str
    params: dict[str, Any]
    message: str


class Explainability(BaseModel):
    baseline_avg: float
    weekday_lift_pct: float
    holiday_or_payday_flag: Literal["holiday", "payday", "both", "none"]
    trend_direction: Literal["up", "flat", "down"]
    waste_cap_applied: bool
    top_reasons: list[Reason]


class CostEstimate(BaseModel):
    order_value_idr: int
    expected_stockout_cost_idr: int
    expected_waste_cost_idr: int


class DailyQuantiles(Quantiles):
    date: date


class HistoryPoint(BaseModel):
    date: date
    observed_sales_qty: int
    stockout_flag: bool


class Recommendation(BaseModel):
    sku_id: str
    name: str
    category: Category
    is_perishable: bool
    shelf_life_days: int
    lead_time_days: int
    min_order_qty: int
    on_hand_qty: int
    on_order_qty: int
    inventory_status: InventoryStatus
    demand: Quantiles
    recommended_order_qty: int
    cost_estimate: CostEstimate
    explainability: Explainability
    daily: list[DailyQuantiles] | None = None
    history: list[HistoryPoint] | None = None


class CalibrationWindow(BaseModel):
    start: date
    end: date


class BacktestSummary(BaseModel):
    coverage_p90_pct: float | None
    wape_pct: float | None
    source: str


class ModelInfo(BaseModel):
    model_name: str
    run_id: str
    interval_method: str
    calibration_window: CalibrationWindow
    backtest: BacktestSummary


class RecommendationsResponse(BaseModel):
    branch_id: str
    as_of: date
    horizon_days: int
    service_level: float
    is_simulated: bool = True
    model: ModelInfo
    items: list[Recommendation]


# ---------------------------------------------------------------------------
# Purchase orders
# ---------------------------------------------------------------------------
class PurchaseOrderCreate(Strict):
    branch_id: str = Field(min_length=1, max_length=16)
    horizon_days: int = Field(default=7, ge=1, le=14)
    service_level: ServiceLevel = 0.9
    sku_ids: list[str] | None = Field(default=None, max_length=200)


class DecisionItem(Strict):
    po_item_id: int
    approved_qty: int = Field(ge=0, le=100_000)
    override_reason: str | None = Field(default=None, max_length=2000)


class DecisionRequest(Strict):
    decision: Literal["approve", "modify", "reject"]
    override_reason: str | None = Field(default=None, max_length=2000)
    items: list[DecisionItem] | None = None


class PurchaseOrderSummary(BaseModel):
    po_id: int
    branch_id: str
    status: Literal["draft", "approved", "rejected"]
    decision: Literal["approve", "modify", "reject"] | None
    horizon_days: int
    service_level: float
    forecast_run_id: str | None
    item_count: int
    total_recommended_value_idr: int
    total_approved_value_idr: int | None
    created_by: str
    created_at: datetime
    decided_by: str | None
    decided_at: datetime | None


class PurchaseOrderItem(BaseModel):
    po_item_id: int
    sku_id: str
    name: str
    is_perishable: bool
    recommended_qty: int
    approved_qty: int | None
    override_reason: str | None
    unit_cost_idr: int
    demand: Quantiles
    on_hand_at_draft: int
    waste_cap_applied: bool
    explainability: Explainability


class Warning_(BaseModel):
    model_config = ConfigDict(title="Warning")
    code: Literal["ABOVE_SHELF_LIFE_CAP"]
    po_item_id: int
    message: str


class PurchaseOrderDetail(PurchaseOrderSummary):
    decision_reason: str | None = None
    items: list[PurchaseOrderItem]
    warnings: list[Warning_] = Field(default_factory=list)


class PurchaseOrderPage(BaseModel):
    items: list[PurchaseOrderSummary]
    page: int
    page_size: int
    total: int
    has_next: bool


# ---------------------------------------------------------------------------
# Analytics
# ---------------------------------------------------------------------------
class Provenance(BaseModel):
    is_simulated: bool
    dataset_id: str
    generator: str
    random_seed: int
    history_start_date: date
    history_end_date: date
    business_as_of_date: date
    disclaimer: str


class KpiWindow(BaseModel):
    start_date: date
    end_date: date
    days: int
    branch_id: str | None


class Operations(BaseModel):
    revenue_idr: int
    stockout_rate_pct: float
    estimated_lost_sales_idr: int
    waste_cost_idr: int
    waste_rate_pct: float | None


class BranchKpi(BaseModel):
    branch_id: str
    stockout_rate_pct: float
    estimated_lost_sales_idr: int
    waste_cost_idr: int


class BusinessCost(BaseModel):
    stockout: int
    waste: int
    total: int


class ModelAccuracy(BaseModel):
    model_name: str
    mase: float
    wape_pct: float
    pinball_p90: float
    coverage_p90_pct: float
    interval_coverage_p10_p90_pct: float
    business_cost_idr: BusinessCost


class ModelAccuracyBlock(BaseModel):
    source: str
    generated_at: str
    is_simulated: bool
    models: list[ModelAccuracy]


class KpiResponse(BaseModel):
    provenance: Provenance
    window: KpiWindow
    operations: Operations
    by_branch: list[BranchKpi]
    model_accuracy: ModelAccuracyBlock | None
    model_accuracy_status: Literal["ok", "unavailable"]
