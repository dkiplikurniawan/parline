import 'dart:math' as math;

import 'package:parline/core/models/decision_inputs.dart';
import 'package:parline/core/models/json_reader.dart';

/// Mock-mode port of the stock-dependent step of `backend/data/reorder.py` (API_CONTRACT §2.2)
/// and of `branch_risk` in `backend/app/services/forecast_service.py`.
///
/// The API recomputes recommendations from current stock on every request. In mock mode the
/// forecast itself stays the exported production run (`decision_inputs_<branch>.json`), and
/// this engine redoes what changes with stock: the order quantity, the cost estimates, the
/// decision reasons of the explanation and the branch risk.
///
/// `test/core/reorder_engine_test.dart` replays `test/fixtures/decision_parity.json`, Python's
/// answers for several stock states of every SKU, so the two implementations stay identical.
/// Order quantities and caps read quantiles at exported levels and match bit for bit. Cost
/// estimates average a 1000-point quantile grid; NumPy may fuse multiply-adds in `np.interp`
/// on some CPUs, so the grid can differ in the last bit (never visible after rounding to IDR
/// in the parity cases).

const defaultServiceLevel = 0.9;
const _gridPoints = 1000;
const _pairwiseBlock = 128;

final List<double> _uGrid = List.unmodifiable([
  for (var i = 0; i < _gridPoints; i++) (i + 0.5) / _gridPoints,
]);

/// Python's `round()` for floats: nearest integer, ties to even.
int roundHalfEven(double value) {
  final floor = value.floorToDouble();
  final fraction = value - floor;
  final base = floor.toInt();
  if (fraction > 0.5) return base + 1;
  if (fraction < 0.5) return base;
  return base.isEven ? base : base + 1;
}

/// NumPy's pairwise summation (`np.add.reduce` on contiguous float64), so means match it.
double _pairwiseSum(List<double> a, int start, int n) {
  if (n < 8) {
    var result = 0.0;
    for (var i = start; i < start + n; i++) {
      result += a[i];
    }
    return result;
  }
  if (n <= _pairwiseBlock) {
    final r = List<double>.generate(8, (j) => a[start + j]);
    var i = 8;
    for (; i < n - (n % 8); i += 8) {
      for (var j = 0; j < 8; j++) {
        r[j] += a[start + i + j];
      }
    }
    var result = ((r[0] + r[1]) + (r[2] + r[3])) + ((r[4] + r[5]) + (r[6] + r[7]));
    for (; i < n; i++) {
      result += a[start + i];
    }
    return result;
  }
  var half = n ~/ 2;
  half -= half % 8;
  return _pairwiseSum(a, start, half) + _pairwiseSum(a, start + half, n - half);
}

double _mean(List<double> values) => (0.0 + _pairwiseSum(values, 0, values.length)) / values.length;

/// Piecewise-linear quantile function through calibrated quantiles of a window total
/// (`DemandDistribution` in reorder.py), linearly extrapolated beyond the outer levels.
class DemandDistribution {
  DemandDistribution(List<double> levels, List<double> values)
    : levels = List.unmodifiable(levels),
      values = List.unmodifiable(values) {
    if (levels.length != values.length || levels.length < 2) {
      throw ArgumentError('levels and values must have the same length (>= 2)');
    }
    for (var i = 1; i < values.length; i++) {
      if (values[i] - values[i - 1] < -1e-9) {
        throw ArgumentError('quantile values must be non-decreasing');
      }
    }
  }

  final List<double> levels;
  final List<double> values;

  late final List<double> _grid = [for (final u in _uGrid) _quantileAt(u)];

  /// `np.interp` for one point inside [levels.first, levels.last].
  double _interp(double u) {
    final last = levels.length - 1;
    if (u >= levels[last]) return values[last];
    var j = 0;
    while (levels[j + 1] <= u) {
      j++;
    }
    if (levels[j] == u) return values[j];
    final slope = (values[j + 1] - values[j]) / (levels[j + 1] - levels[j]);
    return slope * (u - levels[j]) + values[j];
  }

  double _quantileAt(double u) {
    final last = levels.length - 1;
    double out;
    if (u < levels[0]) {
      final slopeLow = (values[1] - values[0]) / (levels[1] - levels[0]);
      out = values[0] - slopeLow * (levels[0] - u);
    } else if (u > levels[last]) {
      final slopeHigh = (values[last] - values[last - 1]) / (levels[last] - levels[last - 1]);
      out = values[last] + slopeHigh * (u - levels[last]);
    } else {
      out = _interp(u);
    }
    return out < 0 ? 0.0 : out;
  }

  double quantile(double level) => _quantileAt(level);

  /// E[max(D - stock, 0)]: expected unmet demand.
  double expectedShortfall(double stock) =>
      _mean([for (final d in _grid) d - stock < 0 ? 0.0 : d - stock]);

  /// E[max(stock - D, 0)]: expected unsold units.
  double expectedLeftover(double stock) =>
      _mean([for (final d in _grid) stock - d < 0 ? 0.0 : stock - d]);
}

/// The windows one SKU's decisions read, built once from its decision inputs.
class ItemWindows {
  ItemWindows(List<double> levels, ItemDecisionInputs inputs)
    : lead = DemandDistribution(levels, inputs.leadWindow),
      demand = DemandDistribution(levels, inputs.demandWindow),
      shelf = inputs.shelfWindow == null ? null : DemandDistribution(levels, inputs.shelfWindow!),
      expiry = inputs.expiryWindow == null
          ? null
          : DemandDistribution(levels, inputs.expiryWindow!);

  final DemandDistribution lead;
  final DemandDistribution demand;
  final DemandDistribution? shelf;
  final DemandDistribution? expiry;
}

/// `ItemState` in reorder.py: the SKU rules plus the stock the decision starts from.
class ReorderItem {
  const ReorderItem({
    required this.isPerishable,
    required this.shelfLifeDays,
    required this.leadTimeDays,
    required this.minOrderQty,
    required this.unitCost,
    required this.sellingPrice,
    required this.onHandQty,
    required this.onOrderQty,
  });

  final bool isPerishable;
  final int shelfLifeDays;
  final int leadTimeDays;
  final int minOrderQty;
  final int unitCost;
  final int sellingPrice;
  final int onHandQty;
  final int onOrderQty;
}

class ReorderDecision {
  const ReorderDecision({
    required this.horizonDays,
    required this.serviceLevel,
    required this.projectedStock,
    required this.need,
    required this.rawQty,
    required this.cap,
    required this.cappedUnits,
    required this.orderQty,
    required this.wasteCapApplied,
    required this.roundedDownForCap,
    required this.expectedStockoutCostIdr,
    required this.expectedWasteCostIdr,
    required this.orderValueIdr,
  });

  final int horizonDays;
  final double serviceLevel;
  final double projectedStock;
  final double need;
  final double rawQty;

  /// Shelf-life cap in units (perishables only).
  final double? cap;
  final int cappedUnits;
  final int orderQty;
  final bool wasteCapApplied;
  final bool roundedDownForCap;
  final int expectedStockoutCostIdr;
  final int expectedWasteCostIdr;
  final int orderValueIdr;

  bool get moqChangedQty => orderQty != cappedUnits;

  Json costEstimate() => {
    'order_value_idr': orderValueIdr,
    'expected_stockout_cost_idr': expectedStockoutCostIdr,
    'expected_waste_cost_idr': expectedWasteCostIdr,
  };
}

/// `recommend_order` for an order decided today (decision offset 1), with costs.
ReorderDecision recommendOrder(
  ReorderItem item,
  ItemWindows windows, {
  required int horizonDays,
  double serviceLevel = defaultServiceLevel,
}) {
  if (item.minOrderQty < 1) throw ArgumentError('min_order_qty must be >= 1');
  if (item.leadTimeDays < 1) throw ArgumentError('the mock engine needs lead_time_days >= 1');
  final leadP50 = windows.lead.quantile(0.5);
  final projected = math.max(0.0, item.onHandQty + item.onOrderQty - leadP50);
  final need = windows.demand.quantile(serviceLevel);
  final raw = math.max(0.0, need - projected);

  double? cap;
  var qty = raw;
  final shelf = item.isPerishable ? windows.shelf : null;
  if (item.isPerishable) {
    if (shelf == null) throw StateError('perishable SKU without a shelf-life window');
    cap = math.max(0.0, shelf.quantile(0.5) - projected);
    qty = math.min(raw, cap);
  }
  final wasteCapApplied = cap != null && raw > cap + 1e-9;

  var units = (qty + 0.5).floor();
  if (cap != null) units = math.min(units, (cap + 1e-9).floor());
  final moq = item.minOrderQty;
  var order = units <= 0 ? 0 : (units / moq).ceil() * moq;
  var roundedDown = false;
  if (cap != null && order > cap + 1e-9) {
    order = (cap / moq + 1e-9).floor() * moq;
    roundedDown = true;
  }

  final position = projected + order;
  final margin = item.sellingPrice - item.unitCost;
  // A perishable order only serves its shelf life: when H > S its stockout risk is measured over
  // the S-day window (later days are served by later deliveries).
  final served = shelf != null && item.shelfLifeDays < horizonDays ? shelf : windows.demand;
  return ReorderDecision(
    horizonDays: horizonDays,
    serviceLevel: serviceLevel,
    projectedStock: projected,
    need: need,
    rawQty: raw,
    cap: cap,
    cappedUnits: math.max(units, 0),
    orderQty: order,
    wasteCapApplied: wasteCapApplied,
    roundedDownForCap: roundedDown,
    expectedStockoutCostIdr: roundHalfEven(served.expectedShortfall(position) * margin),
    expectedWasteCostIdr: shelf == null
        ? 0
        : roundHalfEven(shelf.expectedLeftover(position) * item.unitCost),
    orderValueIdr: order * item.unitCost,
  );
}

/// Server-localised messages of the decision reasons (reorder.py `MESSAGES`).
const _decisionMessages = <String, Map<String, String>>{
  'en': {
    'ON_HAND_COVERS':
        'Stock on hand and on order ({position_qty}) already covers the expected need of '
        '{need_qty}, so no order is needed.',
    'WASTE_CAP':
        'Capped at {capped_qty} so stock sells before its {shelf_life_days}-day shelf '
        'life ends.',
    'MOQ_ROUNDING_UP':
        'Rounded up from {from_qty} to {order_qty} to match the minimum order of '
        '{min_order_qty}.',
    'MOQ_ROUNDING_DOWN':
        'Rounded down from {from_qty} to {order_qty}: another minimum order of '
        '{min_order_qty} would break the shelf-life cap.',
  },
  'id': {
    'ON_HAND_COVERS':
        'Stok di toko dan yang sedang dipesan ({position_qty}) sudah menutup perkiraan '
        'kebutuhan {need_qty}, jadi tidak perlu memesan.',
    'WASTE_CAP':
        'Dibatasi {capped_qty} agar stok terjual sebelum masa simpan '
        '{shelf_life_days} hari berakhir.',
    'MOQ_ROUNDING_UP':
        'Dibulatkan naik dari {from_qty} ke {order_qty} sesuai minimum order '
        '{min_order_qty}.',
    'MOQ_ROUNDING_DOWN':
        'Dibulatkan turun dari {from_qty} ke {order_qty}: tambahan satu minimum order '
        '{min_order_qty} akan melewati batas masa simpan.',
  },
};

/// One decision reason, before it is rendered for a language.
class DecisionReason {
  const DecisionReason(this.code, this.messageKey, this.params);

  final String code;
  final String messageKey;

  /// Whole numbers only, so the text is the same digits in both languages.
  final Map<String, int> params;

  String message(String language) {
    final template = (_decisionMessages[language] ?? _decisionMessages['en']!)[messageKey]!;
    return template.replaceAllMapped(
      RegExp(r'\{(\w+)\}'),
      (m) => '${params[m[1]] ?? (throw StateError('missing ${m[1]} for $messageKey'))}',
    );
  }

  Json toJson(String language) => {'code': code, 'params': params, 'message': message(language)};
}

/// `decision_reasons` in reorder.py: reasons that come from the decision itself, in contract
/// order (ON_HAND_COVERS, WASTE_CAP, MOQ_ROUNDING).
List<DecisionReason> decisionReasons(ReorderItem item, ReorderDecision decision) {
  final reasons = <DecisionReason>[];
  if (decision.orderQty == 0 && decision.rawQty <= 0) {
    reasons.add(
      DecisionReason('ON_HAND_COVERS', 'ON_HAND_COVERS', {
        'position_qty': item.onHandQty + item.onOrderQty,
        'need_qty': roundHalfEven(decision.need),
      }),
    );
  }
  if (decision.wasteCapApplied) {
    reasons.add(
      DecisionReason('WASTE_CAP', 'WASTE_CAP', {
        'uncapped_qty': roundHalfEven(decision.rawQty),
        'capped_qty': decision.orderQty,
        'shelf_life_days': item.shelfLifeDays,
      }),
    );
  }
  if (decision.moqChangedQty && decision.cappedUnits > 0) {
    final delta = (decision.orderQty - decision.cappedUnits).abs();
    if (decision.roundedDownForCap || delta >= math.max(1.0, 0.25 * decision.cappedUnits)) {
      reasons.add(
        DecisionReason(
          'MOQ_ROUNDING',
          decision.roundedDownForCap ? 'MOQ_ROUNDING_DOWN' : 'MOQ_ROUNDING_UP',
          {
            'from_qty': decision.cappedUnits,
            'order_qty': decision.orderQty,
            'min_order_qty': item.minOrderQty,
          },
        ),
      );
    }
  }
  return reasons;
}

/// The explainability object of API_CONTRACT §3.6: decision reasons first, then the exported
/// demand drivers by impact (or the baseline when neither applies), at most 3.
Json explanationJson(
  ReorderItem item,
  ReorderDecision decision,
  ExplanationInputs inputs,
  String language,
) {
  final reasons = <Json>[
    for (final reason in decisionReasons(item, decision)) reason.toJson(language),
    for (final driver in inputs.drivers)
      {'code': driver.code, 'params': driver.params, 'message': driver.message(language)},
  ];
  if (reasons.isEmpty) {
    final baseline = inputs.baselineReason;
    reasons.add({
      'code': baseline.code,
      'params': baseline.params,
      'message': baseline.message(language),
    });
  }
  return {
    'baseline_avg': inputs.baselineAvg,
    'weekday_lift_pct': inputs.weekdayLiftPct,
    'holiday_or_payday_flag': inputs.holidayOrPaydayFlag,
    'trend_direction': inputs.trendDirection,
    'waste_cap_applied': decision.wasteCapApplied,
    'top_reasons': reasons.take(3).toList(),
  };
}

/// One SKU's stock for the branch risk sum.
class RiskItem {
  const RiskItem({
    required this.windows,
    required this.onHandQty,
    required this.expiringSoonQty,
    required this.isPerishable,
    required this.unitCost,
    required this.sellingPrice,
  });

  final ItemWindows windows;
  final int onHandQty;
  final int expiringSoonQty;
  final bool isPerishable;
  final int unitCost;
  final int sellingPrice;
}

/// `branch_risk`: expected lost margin over each SKU's lead time from current stock, and the
/// expected waste cost of units expiring within 48 h. Items must come in SKU order.
({int stockout, int expiry}) branchRisk(Iterable<RiskItem> items) {
  var stockout = 0.0;
  var expiry = 0.0;
  for (final item in items) {
    final margin = item.sellingPrice - item.unitCost;
    stockout += item.windows.lead.expectedShortfall(item.onHandQty.toDouble()) * margin;
    final twoDays = item.windows.expiry;
    if (item.isPerishable && item.expiringSoonQty > 0) {
      if (twoDays == null) throw StateError('perishable SKU without an expiry window');
      expiry += twoDays.expectedLeftover(item.expiringSoonQty.toDouble()) * item.unitCost;
    }
  }
  return (stockout: roundHalfEven(stockout), expiry: roundHalfEven(expiry));
}
