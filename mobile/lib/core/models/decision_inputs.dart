import 'package:parline/core/models/json_reader.dart';

/// A demand driver of a "Why this number?" explanation, already ranked by the backend.
class ReasonTemplate {
  const ReasonTemplate({
    required this.code,
    required this.params,
    required this.impact,
    required this.messages,
  });

  factory ReasonTemplate.fromJson(JsonReader r) {
    final message = r.object('message');
    return ReasonTemplate(
      code: r.string('code'),
      params: r.raw('params'),
      impact: r.number('impact'),
      messages: {'en': message.string('en'), 'id': message.string('id')},
    );
  }

  final String code;
  final Json params;
  final double impact;
  final Map<String, String> messages;

  String message(String language) => messages[language] ?? messages['en']!;
}

/// The stock-independent part of an explanation (backend `data.reorder.demand_drivers`).
class ExplanationInputs {
  const ExplanationInputs({
    required this.baselineAvg,
    required this.weekdayLiftPct,
    required this.holidayOrPaydayFlag,
    required this.trendDirection,
    required this.drivers,
    required this.baselineReason,
  });

  factory ExplanationInputs.fromJson(JsonReader r) => ExplanationInputs(
    baselineAvg: r.number('baseline_avg'),
    weekdayLiftPct: r.number('weekday_lift_pct'),
    holidayOrPaydayFlag: r.oneOf('holiday_or_payday_flag', const {
      'holiday': 'holiday',
      'payday': 'payday',
      'both': 'both',
      'none': 'none',
    }),
    trendDirection: r.oneOf('trend_direction', const {'up': 'up', 'flat': 'flat', 'down': 'down'}),
    drivers: r.list('drivers', ReasonTemplate.fromJson),
    baselineReason: ReasonTemplate.fromJson(r.object('baseline_reason')),
  );

  final double baselineAvg;
  final double weekdayLiftPct;
  final String holidayOrPaydayFlag;
  final String trendDirection;
  final List<ReasonTemplate> drivers;
  final ReasonTemplate baselineReason;
}

/// Quantile values of the window totals one SKU's recommendation reads (at `windowLevels`).
class ItemDecisionInputs {
  const ItemDecisionInputs({
    required this.skuId,
    required this.unitCost,
    required this.sellingPrice,
    required this.leadWindow,
    required this.demandWindow,
    required this.shelfWindow,
    required this.expiryWindow,
    required this.explanation,
  });

  factory ItemDecisionInputs.fromJson(JsonReader r) => ItemDecisionInputs(
    skuId: r.string('sku_id'),
    unitCost: r.integer('unit_cost'),
    sellingPrice: r.integer('selling_price'),
    leadWindow: r.numbers('lead_window'),
    demandWindow: r.numbers('demand_window'),
    shelfWindow: r.numbersOrNull('shelf_window'),
    expiryWindow: r.numbersOrNull('expiry_window'),
    explanation: ExplanationInputs.fromJson(r.object('explanation')),
  );

  final String skuId;
  final int unitCost;
  final int sellingPrice;

  /// Demand over the lead time, from today.
  final List<double> leadWindow;

  /// Demand over the horizon the order covers, from its arrival day.
  final List<double> demandWindow;

  /// Perishables: demand over the shelf life from the arrival day (the waste cap).
  final List<double>? shelfWindow;

  /// Perishables: demand over the next 2 days (branch expiry risk).
  final List<double>? expiryWindow;

  final ExplanationInputs explanation;
}

/// Mock-only fixture `decision_inputs_<branch>.json`, written by `backend/app/mock_inputs.py`:
/// everything a recommendation needs that does not depend on stock, so mock mode can recompute
/// recommendations after counts and approved orders. Simulated data.
class BranchDecisionInputs {
  const BranchDecisionInputs({
    required this.branchId,
    required this.runId,
    required this.asOf,
    required this.horizonDays,
    required this.serviceLevel,
    required this.windowLevels,
    required this.items,
  });

  factory BranchDecisionInputs.fromJson(JsonReader r) {
    if (!r.boolean('is_simulated')) {
      throw FormatException('${r.path}.is_simulated: decision inputs must be simulated data');
    }
    r.string('disclaimer');
    final levels = r.numbers('window_levels');
    final items = r.list('items', ItemDecisionInputs.fromJson);
    for (final item in items) {
      final windows = [item.leadWindow, item.demandWindow, ?item.shelfWindow, ?item.expiryWindow];
      if (windows.any((w) => w.length != levels.length)) {
        throw FormatException('${r.path}: ${item.skuId} windows must match window_levels');
      }
    }
    return BranchDecisionInputs(
      branchId: r.string('branch_id'),
      runId: r.string('run_id'),
      asOf: r.date('as_of'),
      horizonDays: r.integer('horizon_days'),
      serviceLevel: r.number('service_level'),
      windowLevels: levels,
      items: {for (final item in items) item.skuId: item},
    );
  }

  final String branchId;
  final String runId;
  final DateTime asOf;
  final int horizonDays;
  final double serviceLevel;
  final List<double> windowLevels;

  /// By SKU, in SKU order (the order the backend sums branch risk in).
  final Map<String, ItemDecisionInputs> items;
}
