import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/models/decision_inputs.dart';
import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/network/reorder_engine.dart';

import '../helpers.dart';

/// Python's answers (backend/data/reorder.py) for several stock states of every SKU, written by
/// `python -m app.export_fixtures`. The Dart engine must reproduce them.
final _parity = jsonDecode(File('test/fixtures/decision_parity.json').readAsStringSync()) as Json;

BranchDecisionInputs _inputs(String branchId) =>
    BranchDecisionInputs.fromJson(JsonReader.root(readFixture('decision_inputs_$branchId.json')));

Map<String, Json> _inventory(String branchId) => {
  for (final item in (readFixture('inventory_$branchId.json')! as Json)['items']! as List<Object?>)
    (item! as Json)['sku_id']! as String: item as Json,
};

ReorderItem _item(Json stock, ItemDecisionInputs inputs, {int? onHand, int? onOrder}) =>
    ReorderItem(
      isPerishable: stock['is_perishable']! as bool,
      shelfLifeDays: stock['shelf_life_days']! as int,
      leadTimeDays: stock['lead_time_days']! as int,
      minOrderQty: stock['min_order_qty']! as int,
      unitCost: inputs.unitCost,
      sellingPrice: inputs.sellingPrice,
      onHandQty: onHand ?? stock['on_hand_qty']! as int,
      onOrderQty: onOrder ?? stock['on_order_qty']! as int,
    );

void main() {
  final columns = [for (final c in _parity['columns']! as List<Object?>) c! as String];
  final branches = [for (final b in _parity['branches']! as List<Object?>) b! as Json];

  test('the parity file is simulated and covers every branch', () {
    expect(_parity['is_simulated'], isTrue);
    expect(branches.map((b) => b['branch_id']), ['BR01', 'BR02', 'BR03', 'BR04', 'BR05']);
  });

  group('roundHalfEven matches Python round()', () {
    test('ties go to the even neighbour', () {
      expect([0.5, 1.5, 2.5, -0.5, -1.5].map(roundHalfEven), [0, 2, 2, 0, -2]);
    });
    test('everything else rounds to nearest', () {
      expect([0.49999999999999994, 1.2, 2.7, -2.7].map(roundHalfEven), [0, 1, 3, -3]);
    });
  });

  for (final branch in branches) {
    final branchId = branch['branch_id']! as String;
    test('$branchId: quantities, caps, costs and reasons match Python for every stock state', () {
      final inputs = _inputs(branchId);
      final stock = _inventory(branchId);
      final windows = {
        for (final item in inputs.items.values) item.skuId: ItemWindows(inputs.windowLevels, item),
      };
      final cases = branch['cases']! as List<Object?>;
      expect(cases, isNotEmpty);
      for (final row in cases) {
        final c = Map.fromIterables(columns, row! as List<Object?>);
        final sku = c['sku_id']! as String;
        final itemInputs = inputs.items[sku]!;
        final item = _item(
          stock[sku]!,
          itemInputs,
          onHand: c['on_hand_qty']! as int,
          onOrder: c['on_order_qty']! as int,
        );
        final decision = recommendOrder(
          item,
          windows[sku]!,
          horizonDays: inputs.horizonDays,
          serviceLevel: inputs.serviceLevel,
        );
        final where = '$branchId $sku on_hand=${item.onHandQty} on_order=${item.onOrderQty}';
        expect(decision.orderQty, c['recommended_order_qty'], reason: where);
        final cap = c['cap'] as num?;
        expect(decision.cap, cap?.toDouble(), reason: where);
        expect(decision.orderValueIdr, c['order_value_idr'], reason: where);
        expect(decision.expectedStockoutCostIdr, c['expected_stockout_cost_idr'], reason: where);
        expect(decision.expectedWasteCostIdr, c['expected_waste_cost_idr'], reason: where);
        expect(decision.wasteCapApplied, c['waste_cap_applied'], reason: where);

        final explanation = explanationJson(item, decision, itemInputs.explanation, 'en');
        final codes = [
          for (final r in explanation['top_reasons']! as List<Object?>) (r! as Json)['code'],
        ];
        expect(codes, c['reason_codes'], reason: where);

        final expected = [for (final r in c['decision_reasons']! as List<Object?>) r! as Json];
        final actual = decisionReasons(item, decision);
        expect(actual.map((r) => r.code), expected.map((r) => r['code']), reason: where);
        for (var i = 0; i < actual.length; i++) {
          expect(actual[i].params, expected[i]['params'], reason: where);
          final messages = expected[i]['message'] as Json?;
          if (messages == null) continue;
          expect(actual[i].message('en'), messages['en'], reason: where);
          expect(actual[i].message('id'), messages['id'], reason: where);
        }
      }
    });

    test('$branchId: branch risk matches Python as exported and at half stock', () {
      final inputs = _inputs(branchId);
      final stock = _inventory(branchId);
      Iterable<RiskItem> riskItems({required bool half}) sync* {
        for (final item in inputs.items.values) {
          final s = stock[item.skuId]!;
          final onHand = s['on_hand_qty']! as int;
          final expiring = s['expiring_soon_qty']! as int;
          final halfStock = onHand ~/ 2;
          yield RiskItem(
            windows: ItemWindows(inputs.windowLevels, item),
            onHandQty: half ? halfStock : onHand,
            expiringSoonQty: half ? (expiring < halfStock ? expiring : halfStock) : expiring,
            isPerishable: s['is_perishable']! as bool,
            unitCost: item.unitCost,
            sellingPrice: item.sellingPrice,
          );
        }
      }

      final expected = {
        for (final r in branch['branch_risk']! as List<Object?>) (r! as Json)['state']: r as Json,
      };
      for (final (state, half) in [('as_exported', false), ('half_stock', true)]) {
        final risk = branchRisk(riskItems(half: half));
        expect(risk.stockout, expected[state]!['stockout_risk_idr'], reason: '$branchId $state');
        expect(risk.expiry, expected[state]!['expiry_risk_idr'], reason: '$branchId $state');
      }
    });
  }

  test('the exported recommendations are what the engine computes from the exported stock', () {
    for (final branchId in ['BR01', 'BR02', 'BR03', 'BR04', 'BR05']) {
      final inputs = _inputs(branchId);
      final stock = _inventory(branchId);
      final recommendations = readFixture('recommendations_${branchId}_en.json')! as Json;
      for (final rec in (recommendations['items']! as List<Object?>).cast<Json>()) {
        final sku = rec['sku_id']! as String;
        final item = _item(stock[sku]!, inputs.items[sku]!);
        final decision = recommendOrder(
          item,
          ItemWindows(inputs.windowLevels, inputs.items[sku]!),
          horizonDays: inputs.horizonDays,
        );
        expect(decision.orderQty, rec['recommended_order_qty'], reason: '$branchId $sku');
        expect(decision.costEstimate(), rec['cost_estimate'], reason: '$branchId $sku');
        expect(
          explanationJson(item, decision, inputs.items[sku]!.explanation, 'en'),
          rec['explainability'],
          reason: '$branchId $sku',
        );
      }
    }
  });
}
