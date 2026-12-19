import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/models/analytics.dart';
import 'package:parline/core/models/auth.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/models/decision_inputs.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/models/recommendation.dart';

import '../helpers.dart';

/// Every fixture exported by `python -m app.export_fixtures` must parse with the app's strict
/// DTOs, so a backend contract change fails here instead of rendering wrong numbers.
void main() {
  final parsers = <String, Object Function(JsonReader)>{
    'LoginResponse': LoginResult.fromJson,
    'HealthResponse': HealthResponse.fromJson,
    'BranchListResponse': BranchList.fromJson,
    'InventoryPage': InventoryPage.fromJson,
    'RecommendationsResponse': RecommendationsResponse.fromJson,
    'KpiResponse': KpiResponse.fromJson,
    'PurchaseOrderDetail': PurchaseOrderDetail.fromJson,
    'PurchaseOrderPage': PurchaseOrderPage.fromJson,
    'ErrorResponse': ApiErrorBody.fromJson,
    // Mock-only (no endpoint): stock-independent inputs for recomputing recommendations.
    'MockDecisionInputs': BranchDecisionInputs.fromJson,
  };
  final index = JsonReader.root(readFixture('index.json'));
  final files = index.list('files', (r) => r.json);

  test('index marks the fixtures as simulated and lists every schema the app parses', () {
    expect(index.boolean('is_simulated'), isTrue);
    expect(files, isNotEmpty);
    final schemas = {for (final f in files) f['schema']};
    expect(schemas, containsAll(parsers.keys));
  });

  for (final file in files) {
    final name = file['file']! as String;
    final schema = file['schema']! as String;
    test('$name parses as $schema', () {
      final parser = parsers[schema];
      expect(parser, isNotNull, reason: 'no parser for $schema');
      expect(() => parser!(JsonReader.root(readFixture(name))), returnsNormally);
    });
  }

  test('fixture tokens are mock tokens, never JWTs', () {
    for (final file in files.where((f) => f['schema'] == 'LoginResponse')) {
      final login = LoginResult.fromJson(JsonReader.root(readFixture(file['file']! as String)));
      expect(login.accessToken, startsWith('demo-mock-token-'));
      expect(login.user.isDemo, isTrue);
    }
  });

  test('recommendations carry daily quantiles, history and simulated provenance', () {
    final response = RecommendationsResponse.fromJson(
      JsonReader.root(readFixture('recommendations_BR01_en.json')),
    );
    expect(response.isSimulated, isTrue);
    expect(response.items, isNotEmpty);
    for (final item in response.items) {
      expect(item.daily, isNotNull);
      expect(item.history, hasLength(28));
      expect(item.demand.p10, lessThanOrEqualTo(item.demand.p50));
      expect(item.demand.p50, lessThanOrEqualTo(item.demand.p90));
    }
  });

  test('decision inputs cover every SKU of their branch with matching windows', () {
    for (final file in files.where((f) => f['schema'] == 'MockDecisionInputs')) {
      final branchId = file['branch_id']! as String;
      final inputs = BranchDecisionInputs.fromJson(
        JsonReader.root(readFixture(file['file']! as String)),
      );
      final inventory = InventoryPage.fromJson(
        JsonReader.root(readFixture('inventory_$branchId.json')),
      );
      expect(inputs.branchId, branchId);
      expect(inputs.horizonDays, 7);
      expect(inputs.serviceLevel, 0.9);
      expect(inputs.items.keys.toSet(), inventory.items.map((i) => i.skuId).toSet());
      expect(inputs.items.keys.toList(), [...inputs.items.keys]..sort(), reason: 'SKU order');
    }
  });

  test('the strict reader rejects a missing field and a non-UTC timestamp', () {
    final login = readFixture('login_branch_staff.json')! as Json;
    final missing = {...login}..remove('expires_in');
    expect(() => LoginResult.fromJson(JsonReader.root(missing)), throwsFormatException);
    final inventory = readFixture('inventory_BR01.json')! as Json;
    final items = [...(inventory['items']! as List<Object?>)];
    items[0] = {...(items[0]! as Json), 'updated_at': '2026-11-30T15:00:00'};
    expect(
      () => InventoryPage.fromJson(JsonReader.root({...inventory, 'items': items})),
      throwsFormatException,
    );
  });
}
