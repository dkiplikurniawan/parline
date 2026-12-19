import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/network/mock_backend.dart';

import '../helpers.dart';

const staffToken = 'Bearer demo-mock-token-staff';
const managerToken = 'Bearer demo-mock-token-manager';

void main() {
  late MockBackend backend;
  var clock = DateTime.utc(2026, 12, 1, 7, 30);

  setUp(() {
    clock = DateTime.utc(2026, 12, 1, 7, 30);
    backend = MockBackend(const FileFixtureSource(), clock: () => clock);
  });

  Future<MockResponse> call(
    String method,
    String path, {
    String? token,
    Object? body,
    Map<String, Object?> query = const {},
    String language = 'en',
  }) => backend.handle(
    MockRequest(
      method: method,
      path: path,
      body: body,
      query: query,
      headers: {'Authorization': ?token, 'Accept-Language': language},
    ),
  );

  Json event(String id, String sku, int qty, int version, {Json extra = const {}}) => {
    'client_event_id': id,
    'branch_id': 'BR01',
    'sku_id': sku,
    'counted_qty': qty,
    'base_version': version,
    'counted_at': '2026-12-01T07:29:00Z',
    'note': null,
    'resolution': null,
    'supersedes_client_event_id': null,
    ...extra,
  };

  String uuid(int n) => '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

  Json firstResult(MockResponse r) => (r.body['results']! as List<Object?>).first! as Json;

  group('auth', () {
    test('demo login succeeds with the demo password and fails otherwise', () async {
      final ok = await call(
        'POST',
        '/api/v1/auth/login',
        body: {'username': 'staff.central', 'password': demoPassword},
      );
      expect(ok.statusCode, 200);
      expect(ok.body['access_token'], 'demo-mock-token-staff');

      final bad = await call(
        'POST',
        '/api/v1/auth/login',
        body: {'username': 'staff.central', 'password': 'wrong'},
        language: 'id',
      );
      expect(bad.statusCode, 401);
      final error = bad.body['error']! as Json;
      expect(error['code'], 'INVALID_CREDENTIALS');
      expect(error['message'], 'Nama pengguna atau kata sandi salah.');
    });

    test('requests without a token get UNAUTHORIZED', () async {
      final r = await call('GET', '/api/v1/branches');
      expect(r.statusCode, 401);
      expect((r.body['error']! as Json)['code'], 'UNAUTHORIZED');
    });

    test('a supplied safe X-Request-ID is echoed in errors', () async {
      final r = await backend.handle(
        const MockRequest(
          method: 'GET',
          path: '/api/v1/branches',
          headers: {'X-Request-ID': 'abc-123'},
        ),
      );
      expect((r.body['error']! as Json)['request_id'], 'abc-123');
    });
  });

  group('access rules', () {
    test('staff see only their branch; managers see the area', () async {
      final staff = await call('GET', '/api/v1/branches', token: staffToken);
      expect(staff.body['items']! as List<Object?>, hasLength(1));
      final manager = await call('GET', '/api/v1/branches', token: managerToken);
      expect(manager.body['items']! as List<Object?>, hasLength(5));
      final denied = await call('GET', '/api/v1/branches/BR02/inventory', token: staffToken);
      expect(denied.statusCode, 403);
      final unknown = await call('GET', '/api/v1/branches/BR99/inventory', token: managerToken);
      expect(unknown.statusCode, 404);
    });

    test('staff cannot create or decide purchase orders', () async {
      final create = await call(
        'POST',
        '/api/v1/purchase-orders',
        token: staffToken,
        body: {'branch_id': 'BR01'},
      );
      expect(create.statusCode, 403);
      expect((create.body['error']! as Json)['code'], 'FORBIDDEN_ROLE');
    });

    test('staff KPIs are scoped to their own branch', () async {
      final r = await call('GET', '/api/v1/analytics/kpis', token: staffToken);
      expect((r.body['window']! as Json)['branch_id'], 'BR01');
    });
  });

  group('inventory', () {
    test('filters, barcode lookup and urgency order match the server rules', () async {
      final all = await call(
        'GET',
        '/api/v1/branches/BR01/inventory',
        token: staffToken,
        query: {'page_size': 100},
      );
      final items = all.body['items']! as List<Object?>;
      expect(all.body['total'], 50);
      final ranks = [
        for (final i in items)
          const [
            'critical',
            'low',
            'overstock',
            'healthy',
          ].indexOf((i! as Json)['status']! as String),
      ];
      expect(ranks, orderedEquals([...ranks]..sort()));

      final critical = await call(
        'GET',
        '/api/v1/branches/BR01/inventory',
        token: staffToken,
        query: {
          'status': ['critical'],
        },
      );
      for (final i in critical.body['items']! as List<Object?>) {
        expect((i! as Json)['status'], 'critical');
      }

      final scan = await call(
        'GET',
        '/api/v1/branches/BR01/inventory',
        token: staffToken,
        query: {'barcode': '2000000000053'},
      );
      expect(((scan.body['items']! as List<Object?>).single! as Json)['sku_id'], 'SKU005');
    });
  });

  group('stock-count batch (API_CONTRACT §2.3)', () {
    test('accept, then replay is a duplicate and is not applied twice', () async {
      final body = {
        'device_id': 'device-test',
        'events': [event(uuid(1), 'SKU001', 20, 1)],
      };
      final first = await call('POST', '/api/v1/stock-counts/batch', token: staffToken, body: body);
      expect(firstResult(first)['status'], 'accepted');
      final snapshot = firstResult(first)['server_snapshot']! as Json;
      expect(snapshot['on_hand_qty'], 20);
      expect(snapshot['version'], 2);
      expect(snapshot['updated_by'], 'staff.central');

      final replay = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: body,
      );
      expect(firstResult(replay)['status'], 'duplicate');
      expect(firstResult(replay)['original_status'], 'accepted');
      expect((firstResult(replay)['server_snapshot']! as Json)['version'], 2);
    });

    test('a stale base version is a conflict with the server snapshot', () async {
      await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(1), 'SKU001', 20, 1)],
        },
      );
      final stale = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(2), 'SKU001', 15, 1)],
        },
      );
      final result = firstResult(stale);
      expect(result['status'], 'conflict');
      expect(result['your_counted_qty'], 15);
      expect((result['server_snapshot']! as Json)['on_hand_qty'], 20);
    });

    test('the demo SKU meets a simulated remote recount, then keep-mine wins', () async {
      final first = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(3), mockConflictSkuId, 7, 1)],
        },
      );
      final conflict = firstResult(first);
      expect(conflict['status'], 'conflict');
      final server = conflict['server_snapshot']! as Json;
      expect(server['on_hand_qty'], mockConflictRemoteQty);
      expect(server['updated_by'], 'manager.area1');

      final keep = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [
            event(
              uuid(4),
              mockConflictSkuId,
              7,
              server['version']! as int,
              extra: {'resolution': 'keep_mine', 'supersedes_client_event_id': uuid(3)},
            ),
          ],
        },
      );
      expect(firstResult(keep)['status'], 'accepted');
      expect((firstResult(keep)['server_snapshot']! as Json)['on_hand_qty'], 7);
    });

    test('invalid batches are rejected as a whole', () async {
      final tooLarge = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [for (var i = 0; i < 101; i++) event(uuid(100 + i), 'SKU001', 1, 1)],
        },
      );
      expect((tooLarge.body['error']! as Json)['code'], 'BATCH_TOO_LARGE');
      final unknownSku = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(9), 'SKU999', 1, 1)],
        },
      );
      expect(unknownSku.statusCode, 422);
      final otherBranch = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [
            {...event(uuid(10), 'SKU001', 1, 1), 'branch_id': 'BR02'},
          ],
        },
      );
      expect(otherBranch.statusCode, 403);
    });

    test('a count recomputes the server status', () async {
      final r = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(11), 'SKU001', 0, 1)],
        },
      );
      expect(firstResult(r)['status'], 'accepted');
      final page = await call(
        'GET',
        '/api/v1/branches/BR01/inventory',
        token: staffToken,
        query: {'q': 'SKU001'},
      );
      final item = (page.body['items']! as List<Object?>).single! as Json;
      expect(item['status'], 'critical');
      expect(item['status_reason_code'], 'OUT_OF_STOCK');
      expect(item['earliest_expiry_date'], isNull);
    });
  });

  group('purchase orders', () {
    test('draft lifecycle: create, conflict on second draft, approve, then 409', () async {
      final create = await call(
        'POST',
        '/api/v1/purchase-orders',
        token: managerToken,
        body: {'branch_id': 'BR02'},
      );
      expect(create.statusCode, 201);
      expect(create.body['status'], 'draft');
      final poId = create.body['po_id']! as int;

      final again = await call(
        'POST',
        '/api/v1/purchase-orders',
        token: managerToken,
        body: {'branch_id': 'BR02'},
      );
      expect(again.statusCode, 409);
      expect((again.body['error']! as Json)['code'], 'DRAFT_ALREADY_EXISTS');

      final approve = await call(
        'POST',
        '/api/v1/purchase-orders/$poId/decision',
        token: managerToken,
        body: {'decision': 'approve'},
      );
      expect(approve.statusCode, 200);
      expect(approve.body['status'], 'approved');
      expect(approve.body['total_approved_value_idr'], approve.body['total_recommended_value_idr']);

      final twice = await call(
        'POST',
        '/api/v1/purchase-orders/$poId/decision',
        token: managerToken,
        body: {'decision': 'approve'},
      );
      expect(twice.statusCode, 409);
      expect((twice.body['error']! as Json)['code'], 'PO_NOT_DRAFT');
    });

    test('modify needs a reason and a real change; reject needs a reason', () async {
      final detail = await call('GET', '/api/v1/purchase-orders/1001', token: managerToken);
      final item = (detail.body['items']! as List<Object?>).first! as Json;
      final itemId = item['po_item_id']! as int;
      final recommended = item['recommended_qty']! as int;

      final noReason = await call(
        'POST',
        '/api/v1/purchase-orders/1001/decision',
        token: managerToken,
        body: {
          'decision': 'modify',
          'items': [
            {'po_item_id': itemId, 'approved_qty': recommended + 6},
          ],
        },
      );
      expect((noReason.body['error']! as Json)['code'], 'OVERRIDE_REASON_REQUIRED');

      final unchanged = await call(
        'POST',
        '/api/v1/purchase-orders/1001/decision',
        token: managerToken,
        body: {
          'decision': 'modify',
          'override_reason': 'Planned promotion',
          'items': [
            {'po_item_id': itemId, 'approved_qty': recommended},
          ],
        },
      );
      expect((unchanged.body['error']! as Json)['code'], 'MODIFY_WITHOUT_CHANGES');

      final rejectBlank = await call(
        'POST',
        '/api/v1/purchase-orders/1001/decision',
        token: managerToken,
        body: {'decision': 'reject', 'override_reason': '  '},
      );
      expect((rejectBlank.body['error']! as Json)['code'], 'OVERRIDE_REASON_REQUIRED');

      final modified = await call(
        'POST',
        '/api/v1/purchase-orders/1001/decision',
        token: managerToken,
        body: {
          'decision': 'modify',
          'override_reason': 'Planned promotion',
          'items': [
            {'po_item_id': itemId, 'approved_qty': recommended + 600},
          ],
        },
      );
      expect(modified.statusCode, 200);
      expect(modified.body['decision'], 'modify');
      expect(modified.body['decision_reason'], 'Planned promotion');
      final changed = (modified.body['items']! as List<Object?>)
          .map((i) => i! as Json)
          .firstWhere((i) => i['po_item_id'] == itemId);
      expect(changed['approved_qty'], recommended + 600);
      expect(changed['override_reason'], 'Planned promotion');
      final warnings = modified.body['warnings']! as List<Object?>;
      expect(warnings.map((w) => (w! as Json)['code']), contains('ABOVE_SHELF_LIFE_CAP'));
    });

    test('decided purchase orders are listed with the drafts, newest first', () async {
      final list = await call('GET', '/api/v1/purchase-orders', token: managerToken);
      final ids = [for (final po in list.body['items']! as List<Object?>) (po! as Json)['po_id']];
      expect(ids, [1002, 1001]);
    });
  });

  test('recommendations honour the language and omit chart series unless asked', () async {
    final english = await call(
      'GET',
      '/api/v1/forecasts/recommendations',
      token: managerToken,
      query: {'branch_id': 'BR01'},
    );
    final first = (english.body['items']! as List<Object?>).first! as Json;
    expect(first['daily'], isNull);
    expect(first['history'], isNull);

    final indonesian = await call(
      'GET',
      '/api/v1/forecasts/recommendations',
      token: managerToken,
      query: {'branch_id': 'BR01', 'sku_id': 'SKU001', 'include_daily': true},
      language: 'id',
    );
    final item = (indonesian.body['items']! as List<Object?>).single! as Json;
    expect(item['daily'], isNotNull);
    final reasons = (item['explainability']! as Json)['top_reasons']! as List<Object?>;
    final english1 = (english.body['items']! as List<Object?>)
        .map((i) => i! as Json)
        .firstWhere((i) => i['sku_id'] == 'SKU001');
    final englishReasons = (english1['explainability']! as Json)['top_reasons']! as List<Object?>;
    expect((reasons.first! as Json)['message'], isNot((englishReasons.first! as Json)['message']));

    final otherLevel = await call(
      'GET',
      '/api/v1/forecasts/recommendations',
      token: managerToken,
      query: {'branch_id': 'BR01', 'service_level': '0.95'},
    );
    expect(otherLevel.statusCode, 422);
  });

  group('recommendations follow stock, as on the server', () {
    Future<Json> recommendation(String branchId, String skuId, {String language = 'en'}) async {
      final r = await call(
        'GET',
        '/api/v1/forecasts/recommendations',
        token: managerToken,
        query: {'branch_id': branchId, 'sku_id': skuId},
        language: language,
      );
      expect(r.statusCode, 200);
      return (r.body['items']! as List<Object?>).single! as Json;
    }

    Json firstReason(Json rec) =>
        ((rec['explainability']! as Json)['top_reasons']! as List<Object?>).first! as Json;

    Future<Json> branchSummary(String branchId) async {
      final r = await call('GET', '/api/v1/branches', token: managerToken);
      return (r.body['items']! as List<Object?>)
          .map((b) => b! as Json)
          .firstWhere((b) => b['branch_id'] == branchId);
    }

    test('before any change the mock serves exactly the exported recommendation', () async {
      final exported = (readFixture('recommendations_BR01_en.json')! as Json)['items']!;
      final fromFile = (exported as List<Object?>)
          .map((i) => i! as Json)
          .firstWhere((i) => i['sku_id'] == 'SKU001');
      final live = await recommendation('BR01', 'SKU001');
      expect(live['recommended_order_qty'], fromFile['recommended_order_qty']);
      expect(live['cost_estimate'], fromFile['cost_estimate']);
      expect(live['explainability'], fromFile['explainability']);
    });

    test('a count changes the quantity, the cost estimate and the reasons', () async {
      final before = await recommendation('BR01', 'SKU001');
      expect(before['recommended_order_qty'], greaterThan(0));

      final r = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(21), 'SKU001', 1000, 1)],
        },
      );
      expect(firstResult(r)['status'], 'accepted');

      final after = await recommendation('BR01', 'SKU001');
      expect(after['on_hand_qty'], 1000);
      expect(after['recommended_order_qty'], 0);
      expect((after['cost_estimate']! as Json)['order_value_idr'], 0);
      expect(after['inventory_status'], isNot(before['inventory_status']));
      final reason = firstReason(after);
      expect(reason['code'], 'ON_HAND_COVERS');
      expect((reason['params']! as Json)['position_qty'], 1000);
      final indonesian = firstReason(await recommendation('BR01', 'SKU001', language: 'id'));
      expect(indonesian['message'], startsWith('Stok di toko dan yang sedang dipesan (1000)'));
    });

    test('an approved order is on order, so the next recommendation drops', () async {
      final draft = await call(
        'POST',
        '/api/v1/purchase-orders',
        token: managerToken,
        body: {'branch_id': 'BR02'},
      );
      expect(draft.statusCode, 201);
      final lines = [for (final i in draft.body['items']! as List<Object?>) i! as Json];
      final before = {
        for (final line in lines)
          line['sku_id']! as String: await recommendation('BR02', line['sku_id']! as String),
      };
      final approve = await call(
        'POST',
        '/api/v1/purchase-orders/${draft.body['po_id']}/decision',
        token: managerToken,
        body: {'decision': 'approve'},
      );
      expect(approve.statusCode, 200);
      expect(approve.body['warnings'], isEmpty, reason: 'recommended quantities respect the cap');

      var lower = 0;
      for (final line in lines) {
        final sku = line['sku_id']! as String;
        final after = await recommendation('BR02', sku);
        expect(
          after['on_order_qty'],
          (before[sku]!['on_order_qty']! as int) + (line['recommended_qty']! as int),
        );
        expect(
          after['recommended_order_qty'],
          lessThanOrEqualTo(before[sku]!['recommended_order_qty']! as int),
        );
        if ((after['recommended_order_qty']! as int) <
            (before[sku]!['recommended_order_qty']! as int)) {
          lower++;
        }
      }
      expect(lower, lines.length, reason: 'every ordered SKU now needs less');
    });

    test('branch risk is recomputed from the counted stock', () async {
      final exported = (readFixture('branches.json')! as Json)['items']! as List<Object?>;
      final fromFile = exported.map((b) => b! as Json).firstWhere((b) => b['branch_id'] == 'BR01');
      final before = await branchSummary('BR01');
      expect(before['risk'], fromFile['risk']);

      final r = await call(
        'POST',
        '/api/v1/stock-counts/batch',
        token: staffToken,
        body: {
          'events': [event(uuid(22), 'SKU020', 500, 1)],
        },
      );
      expect(firstResult(r)['status'], 'accepted');
      final after = await branchSummary('BR01');
      expect(
        (after['risk']! as Json)['stockout_risk_idr'],
        lessThan((before['risk']! as Json)['stockout_risk_idr']! as int),
      );
    });
  });
}
