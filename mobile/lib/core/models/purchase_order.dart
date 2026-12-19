import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/models/recommendation.dart';

enum PoStatus { draft, approved, rejected }

const _poStatuses = {
  'draft': PoStatus.draft,
  'approved': PoStatus.approved,
  'rejected': PoStatus.rejected,
};
const _decisions = {'approve': 'approve', 'modify': 'modify', 'reject': 'reject'};

class PurchaseOrderSummary {
  const PurchaseOrderSummary({
    required this.poId,
    required this.branchId,
    required this.status,
    required this.decision,
    required this.horizonDays,
    required this.serviceLevel,
    required this.forecastRunId,
    required this.itemCount,
    required this.totalRecommendedValueIdr,
    required this.totalApprovedValueIdr,
    required this.createdBy,
    required this.createdAt,
    required this.decidedBy,
    required this.decidedAt,
  });

  factory PurchaseOrderSummary.fromJson(JsonReader r) => PurchaseOrderSummary(
    poId: r.integer('po_id'),
    branchId: r.string('branch_id'),
    status: r.oneOf('status', _poStatuses),
    decision: r.oneOfOrNull('decision', _decisions),
    horizonDays: r.integer('horizon_days'),
    serviceLevel: r.number('service_level'),
    forecastRunId: r.stringOrNull('forecast_run_id'),
    itemCount: r.integer('item_count'),
    totalRecommendedValueIdr: r.integer('total_recommended_value_idr'),
    totalApprovedValueIdr: r.integerOrNull('total_approved_value_idr'),
    createdBy: r.string('created_by'),
    createdAt: r.dateTime('created_at'),
    decidedBy: r.stringOrNull('decided_by'),
    decidedAt: r.dateTimeOrNull('decided_at'),
  );

  final int poId;
  final String branchId;
  final PoStatus status;
  final String? decision;
  final int horizonDays;
  final double serviceLevel;
  final String? forecastRunId;
  final int itemCount;
  final int totalRecommendedValueIdr;
  final int? totalApprovedValueIdr;
  final String createdBy;
  final DateTime createdAt;
  final String? decidedBy;
  final DateTime? decidedAt;
}

class PurchaseOrderItem {
  const PurchaseOrderItem({
    required this.poItemId,
    required this.skuId,
    required this.name,
    required this.isPerishable,
    required this.recommendedQty,
    required this.approvedQty,
    required this.overrideReason,
    required this.unitCostIdr,
    required this.demand,
    required this.onHandAtDraft,
    required this.wasteCapApplied,
    required this.explainability,
  });

  factory PurchaseOrderItem.fromJson(JsonReader r) => PurchaseOrderItem(
    poItemId: r.integer('po_item_id'),
    skuId: r.string('sku_id'),
    name: r.string('name'),
    isPerishable: r.boolean('is_perishable'),
    recommendedQty: r.integer('recommended_qty'),
    approvedQty: r.integerOrNull('approved_qty'),
    overrideReason: r.stringOrNull('override_reason'),
    unitCostIdr: r.integer('unit_cost_idr'),
    demand: Quantiles.fromJson(r.object('demand')),
    onHandAtDraft: r.integer('on_hand_at_draft'),
    wasteCapApplied: r.boolean('waste_cap_applied'),
    explainability: Explainability.fromJson(r.object('explainability')),
  );

  final int poItemId;
  final String skuId;
  final String name;
  final bool isPerishable;
  final int recommendedQty;
  final int? approvedQty;
  final String? overrideReason;
  final int unitCostIdr;
  final Quantiles demand;
  final int onHandAtDraft;
  final bool wasteCapApplied;
  final Explainability explainability;
}

class PoWarning {
  const PoWarning({required this.code, required this.poItemId, required this.message});

  factory PoWarning.fromJson(JsonReader r) => PoWarning(
    code: r.string('code'),
    poItemId: r.integer('po_item_id'),
    message: r.string('message'),
  );

  final String code;
  final int poItemId;
  final String message;
}

class PurchaseOrderDetail {
  const PurchaseOrderDetail({
    required this.summary,
    required this.decisionReason,
    required this.items,
    required this.warnings,
  });

  factory PurchaseOrderDetail.fromJson(JsonReader r) => PurchaseOrderDetail(
    summary: PurchaseOrderSummary.fromJson(r),
    decisionReason: r.stringOrNull('decision_reason'),
    items: r.list('items', PurchaseOrderItem.fromJson),
    warnings: r.list('warnings', PoWarning.fromJson),
  );

  final PurchaseOrderSummary summary;
  final String? decisionReason;
  final List<PurchaseOrderItem> items;
  final List<PoWarning> warnings;
}

class PurchaseOrderPage {
  const PurchaseOrderPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.hasNext,
  });

  factory PurchaseOrderPage.fromJson(JsonReader r) => PurchaseOrderPage(
    items: r.list('items', PurchaseOrderSummary.fromJson),
    page: r.integer('page'),
    pageSize: r.integer('page_size'),
    total: r.integer('total'),
    hasNext: r.boolean('has_next'),
  );

  final List<PurchaseOrderSummary> items;
  final int page;
  final int pageSize;
  final int total;
  final bool hasNext;
}

class DecisionItemChange {
  const DecisionItemChange({required this.poItemId, required this.approvedQty, this.reason});

  final int poItemId;
  final int approvedQty;
  final String? reason;

  Json toJson() => {
    'po_item_id': poItemId,
    'approved_qty': approvedQty,
    if (reason != null) 'override_reason': reason,
  };
}

class DecisionRequest {
  const DecisionRequest({required this.decision, this.overrideReason, this.items});

  final String decision;
  final String? overrideReason;
  final List<DecisionItemChange>? items;

  Json toJson() => {
    'decision': decision,
    if (overrideReason != null) 'override_reason': overrideReason,
    if (items != null) 'items': [for (final item in items!) item.toJson()],
  };
}
