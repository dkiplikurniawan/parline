import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/models/json_reader.dart';

class Quantiles {
  const Quantiles({required this.p10, required this.p50, required this.p90});

  factory Quantiles.fromJson(JsonReader r) =>
      Quantiles(p10: r.number('p10'), p50: r.number('p50'), p90: r.number('p90'));

  final double p10;
  final double p50;
  final double p90;
}

class Reason {
  const Reason({required this.code, required this.params, required this.message});

  factory Reason.fromJson(JsonReader r) =>
      Reason(code: r.string('code'), params: r.raw('params'), message: r.string('message'));

  final String code;
  final Json params;
  final String message;
}

class Explainability {
  const Explainability({
    required this.baselineAvg,
    required this.weekdayLiftPct,
    required this.holidayOrPaydayFlag,
    required this.trendDirection,
    required this.wasteCapApplied,
    required this.topReasons,
  });

  factory Explainability.fromJson(JsonReader r) => Explainability(
    baselineAvg: r.number('baseline_avg'),
    weekdayLiftPct: r.number('weekday_lift_pct'),
    holidayOrPaydayFlag: r.oneOf('holiday_or_payday_flag', const {
      'holiday': 'holiday',
      'payday': 'payday',
      'both': 'both',
      'none': 'none',
    }),
    trendDirection: r.oneOf('trend_direction', const {'up': 'up', 'flat': 'flat', 'down': 'down'}),
    wasteCapApplied: r.boolean('waste_cap_applied'),
    topReasons: r.list('top_reasons', Reason.fromJson),
  );

  final double baselineAvg;
  final double weekdayLiftPct;
  final String holidayOrPaydayFlag;
  final String trendDirection;
  final bool wasteCapApplied;
  final List<Reason> topReasons;
}

class DailyQuantile {
  const DailyQuantile({required this.date, required this.quantiles});

  factory DailyQuantile.fromJson(JsonReader r) =>
      DailyQuantile(date: r.date('date'), quantiles: Quantiles.fromJson(r));

  final DateTime date;
  final Quantiles quantiles;
}

class HistoryPoint {
  const HistoryPoint({required this.date, required this.observedSalesQty, required this.stockout});

  factory HistoryPoint.fromJson(JsonReader r) => HistoryPoint(
    date: r.date('date'),
    observedSalesQty: r.integer('observed_sales_qty'),
    stockout: r.boolean('stockout_flag'),
  );

  final DateTime date;
  final int observedSalesQty;
  final bool stockout;
}

class Recommendation {
  const Recommendation({
    required this.skuId,
    required this.name,
    required this.category,
    required this.isPerishable,
    required this.shelfLifeDays,
    required this.leadTimeDays,
    required this.minOrderQty,
    required this.onHandQty,
    required this.onOrderQty,
    required this.inventoryStatus,
    required this.demand,
    required this.recommendedOrderQty,
    required this.orderValueIdr,
    required this.expectedStockoutCostIdr,
    required this.expectedWasteCostIdr,
    required this.explainability,
    required this.daily,
    required this.history,
  });

  factory Recommendation.fromJson(JsonReader r) {
    final cost = r.object('cost_estimate');
    return Recommendation(
      skuId: r.string('sku_id'),
      name: r.string('name'),
      category: r.string('category'),
      isPerishable: r.boolean('is_perishable'),
      shelfLifeDays: r.integer('shelf_life_days'),
      leadTimeDays: r.integer('lead_time_days'),
      minOrderQty: r.integer('min_order_qty'),
      onHandQty: r.integer('on_hand_qty'),
      onOrderQty: r.integer('on_order_qty'),
      inventoryStatus: r.oneOf('inventory_status', inventoryStatuses),
      demand: Quantiles.fromJson(r.object('demand')),
      recommendedOrderQty: r.integer('recommended_order_qty'),
      orderValueIdr: cost.integer('order_value_idr'),
      expectedStockoutCostIdr: cost.integer('expected_stockout_cost_idr'),
      expectedWasteCostIdr: cost.integer('expected_waste_cost_idr'),
      explainability: Explainability.fromJson(r.object('explainability')),
      daily: r.listOrNull('daily', DailyQuantile.fromJson),
      history: r.listOrNull('history', HistoryPoint.fromJson),
    );
  }

  final String skuId;
  final String name;
  final String category;
  final bool isPerishable;
  final int shelfLifeDays;
  final int leadTimeDays;
  final int minOrderQty;
  final int onHandQty;
  final int onOrderQty;
  final InventoryStatus inventoryStatus;
  final Quantiles demand;
  final int recommendedOrderQty;
  final int orderValueIdr;
  final int expectedStockoutCostIdr;
  final int expectedWasteCostIdr;
  final Explainability explainability;
  final List<DailyQuantile>? daily;
  final List<HistoryPoint>? history;
}

class ModelInfo {
  const ModelInfo({
    required this.modelName,
    required this.runId,
    required this.intervalMethod,
    required this.calibrationStart,
    required this.calibrationEnd,
    required this.backtestCoverageP90Pct,
    required this.backtestWapePct,
    required this.backtestSource,
  });

  factory ModelInfo.fromJson(JsonReader r) {
    final window = r.object('calibration_window');
    final backtest = r.object('backtest');
    return ModelInfo(
      modelName: r.string('model_name'),
      runId: r.string('run_id'),
      intervalMethod: r.string('interval_method'),
      calibrationStart: window.date('start'),
      calibrationEnd: window.date('end'),
      backtestCoverageP90Pct: backtest.numberOrNull('coverage_p90_pct'),
      backtestWapePct: backtest.numberOrNull('wape_pct'),
      backtestSource: backtest.string('source'),
    );
  }

  final String modelName;
  final String runId;
  final String intervalMethod;
  final DateTime calibrationStart;
  final DateTime calibrationEnd;
  final double? backtestCoverageP90Pct;
  final double? backtestWapePct;
  final String backtestSource;
}

class RecommendationsResponse {
  const RecommendationsResponse({
    required this.branchId,
    required this.asOf,
    required this.horizonDays,
    required this.serviceLevel,
    required this.isSimulated,
    required this.model,
    required this.items,
  });

  factory RecommendationsResponse.fromJson(JsonReader r) => RecommendationsResponse(
    branchId: r.string('branch_id'),
    asOf: r.date('as_of'),
    horizonDays: r.integer('horizon_days'),
    serviceLevel: r.number('service_level'),
    isSimulated: r.boolean('is_simulated'),
    model: ModelInfo.fromJson(r.object('model')),
    items: r.list('items', Recommendation.fromJson),
  );

  final String branchId;
  final DateTime asOf;
  final int horizonDays;
  final double serviceLevel;
  final bool isSimulated;
  final ModelInfo model;
  final List<Recommendation> items;
}
