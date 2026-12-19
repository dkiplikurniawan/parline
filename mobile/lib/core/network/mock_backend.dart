import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:parline/core/models/decision_inputs.dart';
import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/network/reorder_engine.dart';

/// Password of the public demo accounts (the backend default when DEMO_USER_PASSWORD is unset).
const demoPassword = 'parline-demo';

/// The SKU whose first upload meets a simulated recount from another device (mock mode only),
/// so the conflict flow of UX_SPEC S11 can be demonstrated without a second phone.
const mockConflictBranchId = 'BR01';
const mockConflictSkuId = 'SKU005';
const mockConflictRemoteQty = 4;

/// Loads one exported fixture (`mobile/assets/fixtures/*.json`).
abstract interface class FixtureSource {
  Future<Object?> load(String file);
}

class AssetFixtureSource implements FixtureSource {
  const AssetFixtureSource();

  /// Decodes on the calling isolate (`loadString` would hand large files to `compute`).
  @override
  Future<Object?> load(String file) async {
    final bytes = await rootBundle.load('assets/fixtures/$file');
    return jsonDecode(
      utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)),
    );
  }
}

class MockRequest {
  const MockRequest({
    required this.method,
    required this.path,
    this.query = const {},
    this.body,
    this.headers = const {},
  });

  final String method;
  final String path;
  final Map<String, Object?> query;
  final Object? body;
  final Map<String, Object?> headers;
}

class MockResponse {
  const MockResponse(this.statusCode, this.body, this.requestId);

  final int statusCode;
  final Json body;
  final String requestId;
}

class _MockError implements Exception {
  const _MockError(this.status, this.code, [this.details = const []]);

  final int status;
  final String code;
  final List<Json> details;
}

/// Mirrors backend/app/i18n.py so mock errors read exactly like server errors.
const _errorMessages = <String, Map<String, String>>{
  'en': {
    'INVALID_CREDENTIALS': 'Username or password is incorrect.',
    'UNAUTHORIZED': 'Sign in again: the session is missing, invalid or expired.',
    'FORBIDDEN_ROLE': 'Your role cannot perform this action.',
    'BRANCH_ACCESS_DENIED': 'You are not assigned to this branch.',
    'NOT_FOUND': 'The requested item was not found.',
    'PO_NOT_DRAFT': 'This purchase order has already been decided.',
    'DRAFT_ALREADY_EXISTS': 'This branch already has an open draft purchase order.',
    'VALIDATION_ERROR': 'Some fields are missing or invalid.',
    'OVERRIDE_REASON_REQUIRED':
        'Add a reason (3-500 characters) before modifying or rejecting this purchase order.',
    'MODIFY_WITHOUT_CHANGES': 'No quantity was changed. Use approve instead.',
    'NOTHING_TO_ORDER': 'No item needs ordering right now, so no draft was created.',
    'BATCH_TOO_LARGE': 'Send at most 100 stock counts per batch.',
    'INTERNAL_ERROR': 'Something went wrong on the server. Quote the request ID if you report it.',
    'ABOVE_SHELF_LIFE_CAP': 'Approved quantity exceeds expected sell-through before expiry.',
  },
  'id': {
    'INVALID_CREDENTIALS': 'Nama pengguna atau kata sandi salah.',
    'UNAUTHORIZED': 'Silakan masuk lagi: sesi tidak ada, tidak valid, atau kedaluwarsa.',
    'FORBIDDEN_ROLE': 'Peran Anda tidak dapat melakukan tindakan ini.',
    'BRANCH_ACCESS_DENIED': 'Anda tidak ditugaskan di cabang ini.',
    'NOT_FOUND': 'Data yang diminta tidak ditemukan.',
    'PO_NOT_DRAFT': 'Purchase order ini sudah diputuskan.',
    'DRAFT_ALREADY_EXISTS': 'Cabang ini sudah memiliki draf purchase order yang terbuka.',
    'VALIDATION_ERROR': 'Ada kolom yang kosong atau tidak valid.',
    'OVERRIDE_REASON_REQUIRED':
        'Tambahkan alasan (3-500 karakter) sebelum mengubah atau menolak purchase order ini.',
    'MODIFY_WITHOUT_CHANGES': 'Tidak ada jumlah yang diubah. Gunakan setujui.',
    'NOTHING_TO_ORDER': 'Tidak ada barang yang perlu dipesan saat ini, jadi draf tidak dibuat.',
    'BATCH_TOO_LARGE': 'Kirim maksimal 100 hitungan stok per batch.',
    'INTERNAL_ERROR': 'Terjadi kesalahan di server. Sebutkan request ID saat melapor.',
    'ABOVE_SHELF_LIFE_CAP':
        'Jumlah yang disetujui melebihi perkiraan penjualan sebelum kedaluwarsa.',
  },
};

String _message(String code, String language) =>
    _errorMessages[language]?[code] ?? _errorMessages['en']![code] ?? code;

const _maxBatchEvents = 100;
const _reasonMin = 3;
const _reasonMax = 500;
const _minDailyDemand = 0.1;
const _excessCoverDays = 45.0;
const _expiringSoonDays = 2;
const _statusOrder = {'critical': 0, 'low': 1, 'overstock': 2, 'healthy': 3};
final _requestIdPattern = RegExp(r'^[A-Za-z0-9._:-]{1,128}$');
final _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

Json _copy(Object? value) => jsonDecode(jsonEncode(value)) as Json;

List<Json> _jsonList(Object? value) => [for (final item in value! as List<Object?>) item! as Json];

/// `2026-12-01T00:30:00Z`, the API's timestamp format.
String _iso(DateTime value) {
  final text = value.toUtc().toIso8601String();
  final dot = text.indexOf('.');
  return dot == -1 ? text : '${text.substring(0, dot)}Z';
}

class _StoredEvent {
  const _StoredEvent(this.status, this.branchId, this.skuId);

  final String status;
  final String branchId;
  final String skuId;
}

class _MockPoItem {
  _MockPoItem({
    required this.data,
    required this.explainability,
    required this.cap,
    required this.unitCost,
  });

  /// Item fields except `explainability`, which is stored per language.
  final Json data;
  final Map<String, Json> explainability;

  /// The shelf-life cap at draft time (perishables), as the server stores it.
  final double? cap;
  final int unitCost;

  int get id => data['po_item_id']! as int;

  int get recommended => data['recommended_qty']! as int;

  Json toJson(String language) => {
    ...data,
    'explainability': explainability[language] ?? explainability['en'],
  };
}

class _MockPo {
  _MockPo({required this.summary, required this.items});

  final Json summary;
  final List<_MockPoItem> items;
  String? decisionReason;

  int get id => summary['po_id']! as int;

  String get branchId => summary['branch_id']! as String;

  String get status => summary['status']! as String;

  Json summaryJson() {
    final recommended = items.fold<int>(0, (sum, i) => sum + i.recommended * i.unitCost);
    int? approved;
    if (status == 'approved') {
      approved = items.fold<int>(
        0,
        (sum, i) => sum + ((i.data['approved_qty'] as int?) ?? 0) * i.unitCost,
      );
    } else if (status == 'rejected') {
      approved = 0;
    }
    return {
      ...summary,
      'item_count': items.length,
      'total_recommended_value_idr': recommended,
      'total_approved_value_idr': approved,
    };
  }

  Json detailJson(String language) => {
    ...summaryJson(),
    'decision_reason': status == 'draft' ? null : decisionReason,
    'items': [for (final item in items) item.toJson(language)],
    'warnings': <Json>[],
  };
}

/// In-process stand-in for the ParLine API, built from the exported fixtures.
///
/// It applies the same rules as the server for what the app can change: idempotent stock-count
/// batches with optimistic versions (API_CONTRACT §2.3), server-computed inventory status (§2.1),
/// and the purchase-order lifecycle (§3.7-§3.10). Forecasts are the exported production run at
/// `horizon_days=7` and `service_level=0.9` (other settings need the live API), but everything
/// that depends on stock is recomputed like the server does: recommended quantities, cost
/// estimates, decision reasons, shelf-life caps and branch risk ([recommendOrder]).
class MockBackend {
  MockBackend(this._fixtures, {DateTime Function()? clock, this.simulateRemoteRecount = true})
    : _clock = clock ?? DateTime.now;

  final FixtureSource _fixtures;
  final DateTime Function() _clock;
  final bool simulateRemoteRecount;

  Future<void>? _loading;
  final Map<String, Json> _logins = {};
  final Map<String, Json> _usersByToken = {};
  late Json _health;
  late Json _branches;
  final Map<String, List<Json>> _inventory = {};
  final Map<String, Json> _inventoryMeta = {};
  final Map<String, ({String source, String? updatedBy})> _snapshotInfo = {};
  final Map<String, DateTime> _lastAcceptedReceipt = {};
  final Map<String, _StoredEvent> _events = {};
  final Map<String, Json> _kpis = {};
  final Map<String, Json> _recommendations = {};
  final Map<String, BranchDecisionInputs> _decisionInputs = {};
  final Map<String, Map<String, ItemWindows>> _windows = {};
  final Map<int, _MockPo> _pos = {};
  late int _nextPoId;
  late int _nextPoItemId;
  bool _remoteRecountDone = false;
  int _requestCounter = 0;

  DateTime _now() {
    final now = _clock().toUtc();
    return DateTime.utc(now.year, now.month, now.day, now.hour, now.minute, now.second);
  }

  Future<void> _ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    final index = JsonReader.root(await _fixtures.load('index.json'));
    final files = index.list('files', (r) => r.json);
    Future<Json> load(String file) async => _copy(await _fixtures.load(file));

    for (final file in files.where((f) => f['schema'] == 'LoginResponse')) {
      final body = await load(file['file']! as String);
      final user = body['user']! as Json;
      _logins[user['username']! as String] = body;
      _usersByToken[body['access_token']! as String] = user;
    }
    _health = await load('health.json');
    _branches = await load('branches.json');
    for (final branch in _jsonList(_branches['items'])) {
      final branchId = branch['branch_id']! as String;
      final page = await load('inventory_$branchId.json');
      _inventory[branchId] = _jsonList(page['items']);
      _inventoryMeta[branchId] = page['meta']! as Json;
      _kpis[branchId] = await load('kpis_$branchId.json');
      for (final language in const ['en', 'id']) {
        _recommendations['$branchId:$language'] = await load(
          'recommendations_${branchId}_$language.json',
        );
      }
      final inputs = BranchDecisionInputs.fromJson(
        JsonReader.root(await load('decision_inputs_$branchId.json')),
      );
      final runId = (_recommendations['$branchId:en']!['model']! as Json)['run_id'];
      if (inputs.runId != runId) {
        throw StateError(
          'decision_inputs_$branchId.json is from ${inputs.runId}, recommendations from $runId: '
          'rerun python -m app.export_fixtures',
        );
      }
      _decisionInputs[branchId] = inputs;
      _windows[branchId] = {
        for (final item in inputs.items.values) item.skuId: ItemWindows(inputs.windowLevels, item),
      };
    }
    _kpis['*'] = await load('kpis_all.json');

    final poFiles = files.where((f) => f['schema'] == 'PurchaseOrderDetail');
    final byId = <int, Map<String, Json>>{};
    for (final file in poFiles) {
      final name = file['file']! as String;
      final match = RegExp(r'purchase_order_(\d+)_(en|id)\.json').firstMatch(name)!;
      (byId[int.parse(match[1]!)] ??= {})[match[2]!] = await load(name);
    }
    var maxItemId = 0;
    for (final MapEntry(key: poId, value: languages) in byId.entries) {
      final english = languages['en']!;
      final indonesian = languages['id'] ?? english;
      final idItems = {
        for (final item in _jsonList(indonesian['items'])) item['po_item_id']! as int: item,
      };
      final branchId = english['branch_id']! as String;
      final items = <_MockPoItem>[];
      for (final item in _jsonList(english['items'])) {
        final itemId = item['po_item_id']! as int;
        if (itemId > maxItemId) maxItemId = itemId;
        final explainEn = item.remove('explainability')! as Json;
        final skuId = item['sku_id']! as String;
        // The export drafted these on the exported stock, before any count or approval.
        final atDraft = _decision(branchId, skuId, onHand: item['on_hand_at_draft']! as int);
        items.add(
          _MockPoItem(
            data: item,
            explainability: {
              'en': explainEn,
              'id': (idItems[itemId]?['explainability'] as Json?) ?? explainEn,
            },
            cap: atDraft.decision.cap,
            unitCost: item['unit_cost_idr']! as int,
          ),
        );
      }
      final summary = Map<String, Object?>.of(english)
        ..remove('items')
        ..remove('warnings');
      final reason = summary.remove('decision_reason') as String?;
      _pos[poId] = _MockPo(summary: summary, items: items)..decisionReason = reason;
    }
    _nextPoId = byId.keys.fold(1000, (a, b) => a > b ? a : b) + 1;
    _nextPoItemId = maxItemId + 1;
  }

  /// Handles one request the way the API would: 2xx body or the error envelope.
  Future<MockResponse> handle(MockRequest request) async {
    await _ensureLoaded();
    final language = _language(request.headers['Accept-Language']);
    final suppliedId = request.headers['X-Request-ID'];
    final requestId = suppliedId is String && _requestIdPattern.hasMatch(suppliedId)
        ? suppliedId
        : 'mock-${++_requestCounter}';
    try {
      final (status, body) = _route(request, language);
      return MockResponse(status, body, requestId);
    } on _MockError catch (error) {
      return MockResponse(error.status, {
        'error': {
          'code': error.code,
          'message': _message(error.code, language),
          'details': error.details,
          'request_id': requestId,
        },
      }, requestId);
    }
  }

  static String _language(Object? header) {
    if (header is! String) return 'en';
    final first = header.split(',').first.trim().toLowerCase();
    return first.startsWith('id') ? 'id' : 'en';
  }

  (int, Json) _route(MockRequest r, String language) {
    final path = r.path.split('?').first;
    final method = r.method.toUpperCase();
    if (method == 'GET' && path == '/health') return (200, _copy(_health));
    if (method == 'POST' && path == '/api/v1/auth/login') return (200, _login(r.body));

    final user = _authenticate(r.headers['Authorization']);
    if (method == 'GET' && path == '/api/v1/auth/me') return (200, _copy(user));
    if (method == 'GET' && path == '/api/v1/branches') return (200, _branchOverview(user));
    final inventory = RegExp(r'^/api/v1/branches/([^/]+)/inventory$').firstMatch(path);
    if (method == 'GET' && inventory != null) {
      return (200, _inventoryPage(user, inventory[1]!, r.query));
    }
    if (method == 'POST' && path == '/api/v1/stock-counts/batch') {
      return (200, _batch(user, r.body));
    }
    if (method == 'GET' && path == '/api/v1/forecasts/recommendations') {
      return (200, _recommendationsFor(user, r.query, language));
    }
    if (path == '/api/v1/purchase-orders') {
      if (method == 'POST') return (201, _createPo(user, r.body, language));
      if (method == 'GET') return (200, _listPos(user, r.query));
    }
    final po = RegExp(r'^/api/v1/purchase-orders/(\d+)(/decision)?$').firstMatch(path);
    if (po != null) {
      final poId = int.parse(po[1]!);
      if (method == 'GET' && po[2] == null) return (200, _poDetail(user, poId, language));
      if (method == 'POST' && po[2] != null) return (200, _decide(user, poId, r.body, language));
    }
    if (method == 'GET' && path == '/api/v1/analytics/kpis') return (200, _kpisFor(user, r.query));
    throw const _MockError(404, 'NOT_FOUND', [
      {'field': 'path', 'issue': 'unknown endpoint'},
    ]);
  }

  // ---------------------------------------------------------------------------------------------
  // Auth and access
  // ---------------------------------------------------------------------------------------------
  Json _login(Object? body) {
    if (body is! Map<String, Object?> ||
        body['username'] is! String ||
        body['password'] is! String) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'body', 'issue': 'username and password are required'},
      ]);
    }
    final login = _logins[(body['username']! as String).trim()];
    if (login == null || body['password'] != demoPassword) {
      throw const _MockError(401, 'INVALID_CREDENTIALS');
    }
    return _copy(login);
  }

  Json _authenticate(Object? header) {
    if (header is String && header.startsWith('Bearer ')) {
      final user = _usersByToken[header.substring(7)];
      if (user != null) return user;
    }
    throw const _MockError(401, 'UNAUTHORIZED');
  }

  bool _isManager(Json user) => user['role'] == 'area_manager';

  List<String> _visible(Json user) {
    if (!_isManager(user)) {
      final branchId = user['branch_id'] as String?;
      return branchId == null ? const [] : [branchId];
    }
    return [for (final b in _jsonList(_branches['items'])) b['branch_id']! as String]..sort();
  }

  void _ensureBranchAccess(Json user, String branchId) {
    if (!_inventory.containsKey(branchId)) {
      throw const _MockError(404, 'NOT_FOUND', [
        {'field': 'branch_id', 'issue': 'unknown branch'},
      ]);
    }
    if (!_visible(user).contains(branchId)) throw const _MockError(403, 'BRANCH_ACCESS_DENIED');
  }

  void _ensureManager(Json user) {
    if (!_isManager(user)) throw const _MockError(403, 'FORBIDDEN_ROLE');
  }

  // ---------------------------------------------------------------------------------------------
  // Inventory status (API_CONTRACT §2.1) and branch overview (§3.3)
  // ---------------------------------------------------------------------------------------------
  static void _recomputeStatus(Json item) {
    final demand = (item['avg_daily_demand_p50']! as num).toDouble();
    final onHand = item['on_hand_qty']! as int;
    final cover = onHand / (demand > _minDailyDemand ? demand : _minDailyDemand);
    final perishable = item['is_perishable']! as bool;
    final lead = item['lead_time_days']! as int;
    final safety = perishable ? 1 : 3;
    final (String status, String reason, double days) = switch (()) {
      _ when onHand == 0 => ('critical', 'OUT_OF_STOCK', 0.0),
      _ when cover < lead => ('critical', 'COVER_BELOW_LEAD_TIME', cover),
      _ when cover < lead + safety => ('low', 'COVER_BELOW_SAFETY', cover),
      _ when perishable && onHand > demand * (item['shelf_life_days']! as int) => (
        'overstock',
        'SELL_THROUGH_EXCEEDS_SHELF_LIFE',
        cover,
      ),
      _ when perishable && (item['expiring_soon_qty']! as int) > demand * _expiringSoonDays => (
        'overstock',
        'EXPIRING_SOON',
        cover,
      ),
      _ when !perishable && cover > _excessCoverDays => ('overstock', 'EXCESS_COVER', cover),
      _ => ('healthy', 'OK', cover),
    };
    item
      ..['status'] = status
      ..['status_reason_code'] = reason
      ..['days_of_cover'] = (days * 10).roundToDouble() / 10;
  }

  /// Stockout and expiry risk of a branch from its current stock (API_CONTRACT §3.3).
  Json _branchRisk(String branchId) {
    final inputs = _decisionInputs[branchId]!;
    final risk = branchRisk([
      // SKU order, like the server's sum.
      for (final item in inputs.items.values) _riskItem(branchId, item),
    ]);
    final worst = risk.stockout > risk.expiry ? risk.stockout : risk.expiry;
    return {
      'stockout_risk_idr': risk.stockout,
      'expiry_risk_idr': risk.expiry,
      'primary_risk': worst <= 0 ? 'none' : (risk.stockout >= risk.expiry ? 'stockout' : 'expiry'),
    };
  }

  RiskItem _riskItem(String branchId, ItemDecisionInputs item) {
    final stock =
        _item(branchId, item.skuId) ?? (throw StateError('no stock for $branchId/${item.skuId}'));
    return RiskItem(
      windows: _windows[branchId]![item.skuId]!,
      onHandQty: stock['on_hand_qty']! as int,
      expiringSoonQty: stock['expiring_soon_qty']! as int,
      isPerishable: stock['is_perishable']! as bool,
      unitCost: item.unitCost,
      sellingPrice: item.sellingPrice,
    );
  }

  Json _branchOverview(Json user) {
    final visible = _visible(user);
    final summaries = <Json>[];
    for (final branch in _jsonList(_branches['items'])) {
      final branchId = branch['branch_id']! as String;
      if (!visible.contains(branchId)) continue;
      final items = _inventory[branchId]!;
      int count(String status) => items.where((i) => i['status'] == status).length;
      final summary = _copy(branch);
      summary['exceptions'] = {
        'critical': count('critical'),
        'low': count('low'),
        'overstock': count('overstock'),
        'expiring_soon_skus': items
            .where((i) => i['is_perishable'] == true && (i['expiring_soon_qty']! as int) > 0)
            .length,
      };
      summary['open_po_drafts'] = _pos.values
          .where((po) => po.branchId == branchId && po.status == 'draft')
          .length;
      final lastCount = _lastAcceptedReceipt[branchId];
      if (lastCount != null) summary['last_count_at'] = _iso(lastCount);
      summary['risk'] = _branchRisk(branchId);
      summaries.add(summary);
    }
    int atRisk(Json s) {
      final risk = s['risk']! as Json;
      final stockout = risk['stockout_risk_idr']! as int;
      final expiry = risk['expiry_risk_idr']! as int;
      return stockout > expiry ? stockout : expiry;
    }

    summaries.sort((a, b) {
      final byRisk = atRisk(b).compareTo(atRisk(a));
      return byRisk != 0
          ? byRisk
          : (a['branch_id']! as String).compareTo(b['branch_id']! as String);
    });
    return {'as_of': _branches['as_of'], 'items': summaries};
  }

  Json _inventoryPage(Json user, String branchId, Map<String, Object?> query) {
    _ensureBranchAccess(user, branchId);
    final page = _queryInt(query, 'page', 1, min: 1);
    final pageSize = _queryInt(query, 'page_size', 25, min: 1, max: 100);
    final rows = [for (final item in _inventory[branchId]!) _copy(item)];
    final counts = {'critical': 0, 'low': 0, 'healthy': 0, 'overstock': 0};
    for (final row in rows) {
      final status = row['status']! as String;
      counts[status] = counts[status]! + 1;
    }
    final barcode = query['barcode'];
    var selected = rows;
    if (barcode is String) {
      if (!RegExp(r'^\d{13}$').hasMatch(barcode)) {
        throw const _MockError(422, 'VALIDATION_ERROR', [
          {'field': 'barcode', 'issue': 'must be 13 digits'},
        ]);
      }
      selected = rows.where((r) => r['barcode'] == barcode).toList();
    } else {
      final q = query['q'];
      if (q is String && q.trim().isNotEmpty) {
        final needle = q.trim().toLowerCase();
        selected = selected
            .where(
              (r) =>
                  (r['name']! as String).toLowerCase().contains(needle) ||
                  (r['sku_id']! as String).toLowerCase().contains(needle),
            )
            .toList();
      }
      final statuses = _queryList(query, 'status');
      if (statuses.isNotEmpty) {
        selected = selected.where((r) => statuses.contains(r['status'])).toList();
      }
      final category = query['category'];
      if (category is String) selected = selected.where((r) => r['category'] == category).toList();
      final perishable = query['perishable'];
      if (perishable != null) {
        final wanted = perishable == true || perishable == 'true';
        selected = selected.where((r) => r['is_perishable'] == wanted).toList();
      }
    }
    int bySku(Json a, Json b) => (a['sku_id']! as String).compareTo(b['sku_id']! as String);
    double cover(Json r) => (r['days_of_cover']! as num).toDouble();
    switch (query['sort']) {
      case 'name':
        selected.sort((a, b) {
          final byName = (a['name']! as String).toLowerCase().compareTo(
            (b['name']! as String).toLowerCase(),
          );
          return byName != 0 ? byName : bySku(a, b);
        });
      case 'days_of_cover':
        selected.sort((a, b) {
          final byCover = cover(a).compareTo(cover(b));
          return byCover != 0 ? byCover : bySku(a, b);
        });
      default:
        selected.sort((a, b) {
          final byStatus = _statusOrder[a['status']]!.compareTo(_statusOrder[b['status']]!);
          if (byStatus != 0) return byStatus;
          final byCover = cover(a).compareTo(cover(b));
          return byCover != 0 ? byCover : bySku(a, b);
        });
    }
    final start = (page - 1) * pageSize;
    return {
      'items': selected.skip(start).take(pageSize).toList(),
      'page': page,
      'page_size': pageSize,
      'total': selected.length,
      'has_next': start + pageSize < selected.length,
      'meta': {..._inventoryMeta[branchId]!, 'status_counts': counts},
    };
  }

  // ---------------------------------------------------------------------------------------------
  // Stock counts (§3.5, sync rules §2.3)
  // ---------------------------------------------------------------------------------------------
  Json? _item(String branchId, String skuId) {
    for (final item in _inventory[branchId] ?? const <Json>[]) {
      if (item['sku_id'] == skuId) return item;
    }
    return null;
  }

  Json _snapshot(String branchId, String skuId) {
    final item = _item(branchId, skuId)!;
    final info = _snapshotInfo['$branchId:$skuId'];
    return {
      'on_hand_qty': item['on_hand_qty'],
      'version': item['version'],
      'updated_at': item['updated_at'],
      'updated_by': info?.updatedBy,
      'source': info?.source ?? 'simulation',
    };
  }

  void _applyCount(Json item, String key, int countedQty, String username, DateTime now) {
    final decrease = (item['on_hand_qty']! as int) - countedQty;
    var expiring = item['expiring_soon_qty']! as int;
    if (decrease > 0) expiring = expiring - decrease < 0 ? 0 : expiring - decrease;
    if (expiring > countedQty) expiring = countedQty;
    item
      ..['on_hand_qty'] = countedQty
      ..['version'] = (item['version']! as int) + 1
      ..['expiring_soon_qty'] = expiring
      ..['updated_at'] = _iso(now);
    if (countedQty == 0) item['earliest_expiry_date'] = null;
    _snapshotInfo[key] = (source: 'stock_count', updatedBy: username);
    _recomputeStatus(item);
  }

  Json _batch(Json user, Object? body) {
    if (body is! Map<String, Object?> || body['events'] is! List<Object?>) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'events', 'issue': 'required'},
      ]);
    }
    final rawEvents = body['events']! as List<Object?>;
    if (rawEvents.length > _maxBatchEvents) {
      throw const _MockError(422, 'BATCH_TOO_LARGE', [
        {'field': 'events', 'issue': 'at most $_maxBatchEvents events per batch'},
      ]);
    }
    if (rawEvents.isEmpty) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'events', 'issue': 'at least 1 event'},
      ]);
    }
    final problems = <Json>[];
    final events = <Json>[];
    for (var i = 0; i < rawEvents.length; i++) {
      final event = rawEvents[i];
      if (event is! Map<String, Object?>) {
        problems.add({'field': 'events.$i', 'issue': 'must be an object'});
        continue;
      }
      final id = event['client_event_id'];
      final qty = event['counted_qty'];
      final version = event['base_version'];
      final countedAt = event['counted_at'];
      final resolution = event['resolution'];
      final supersedes = event['supersedes_client_event_id'];
      if (id is! String || !_uuidPattern.hasMatch(id)) {
        problems.add({'field': 'events.$i.client_event_id', 'issue': 'must be a UUID'});
      }
      if (qty is! int || qty < 0 || qty > 1000000) {
        problems.add({'field': 'events.$i.counted_qty', 'issue': 'must be 0-1000000'});
      }
      if (version is! int || version < 1) {
        problems.add({'field': 'events.$i.base_version', 'issue': 'must be >= 1'});
      }
      if (countedAt is! String || DateTime.tryParse(countedAt) == null) {
        problems.add({'field': 'events.$i.counted_at', 'issue': 'must be an ISO-8601 time'});
      }
      if ((resolution == null) != (supersedes == null) ||
          (resolution != null && resolution != 'keep_mine')) {
        problems.add({
          'field': 'events.$i.resolution',
          'issue': "resolution 'keep_mine' and supersedes_client_event_id must be sent together",
        });
      }
      final branchId = event['branch_id'];
      final skuId = event['sku_id'];
      if (branchId is! String || !_inventory.containsKey(branchId)) {
        problems.add({'field': 'events.$i.branch_id', 'issue': 'unknown branch'});
      } else if (skuId is! String || _item(branchId, skuId) == null) {
        problems.add({'field': 'events.$i.sku_id', 'issue': 'unknown SKU'});
      }
      events.add(event);
    }
    if (problems.isNotEmpty) throw _MockError(422, 'VALIDATION_ERROR', problems);
    final allowed = _visible(user);
    if (events.any((e) => !allowed.contains(e['branch_id']))) {
      throw const _MockError(403, 'BRANCH_ACCESS_DENIED');
    }

    final username = user['username']! as String;
    final results = <Json>[];
    for (final event in events) {
      results.add(_applyEvent(event, username));
    }
    final summary = {'accepted': 0, 'duplicate': 0, 'conflict': 0};
    for (final result in results) {
      final status = result['status']! as String;
      summary[status] = summary[status]! + 1;
    }
    return {'results': results, 'summary': summary};
  }

  Json _applyEvent(Json event, String username) {
    final id = event['client_event_id']! as String;
    final now = _now();
    final stored = _events[id];
    if (stored != null) {
      return {
        'client_event_id': id,
        'status': 'duplicate',
        'sku_id': stored.skuId,
        'original_status': stored.status,
        'your_counted_qty': null,
        'your_base_version': null,
        'server_snapshot': _snapshot(stored.branchId, stored.skuId),
      };
    }
    final branchId = event['branch_id']! as String;
    final skuId = event['sku_id']! as String;
    final key = '$branchId:$skuId';
    final item = _item(branchId, skuId)!;
    if (simulateRemoteRecount &&
        !_remoteRecountDone &&
        branchId == mockConflictBranchId &&
        skuId == mockConflictSkuId) {
      _remoteRecountDone = true;
      _applyCount(item, key, mockConflictRemoteQty, 'manager.area1', now);
    }
    final countedQty = event['counted_qty']! as int;
    final baseVersion = event['base_version']! as int;
    if (baseVersion != item['version']) {
      _events[id] = _StoredEvent('conflict', branchId, skuId);
      return {
        'client_event_id': id,
        'status': 'conflict',
        'sku_id': skuId,
        'original_status': null,
        'your_counted_qty': countedQty,
        'your_base_version': baseVersion,
        'server_snapshot': _snapshot(branchId, skuId),
      };
    }
    _applyCount(item, key, countedQty, username, now);
    final countedAt = DateTime.parse(event['counted_at']! as String).toUtc();
    final previous = item['last_counted_at'] as String?;
    if (previous == null || DateTime.parse(previous).isBefore(countedAt)) {
      item['last_counted_at'] = _iso(countedAt);
    }
    _lastAcceptedReceipt[branchId] = now;
    _events[id] = _StoredEvent('accepted', branchId, skuId);
    return {
      'client_event_id': id,
      'status': 'accepted',
      'sku_id': skuId,
      'original_status': null,
      'your_counted_qty': null,
      'your_base_version': null,
      'server_snapshot': _snapshot(branchId, skuId),
    };
  }

  // ---------------------------------------------------------------------------------------------
  // Forecasts (§3.6)
  // ---------------------------------------------------------------------------------------------
  void _checkExportedSettings(int horizonDays, double serviceLevel) {
    if (horizonDays != 7 || (serviceLevel - 0.9).abs() > 1e-9) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {
          'field': 'horizon_days',
          'issue': 'mock mode serves the exported run (horizon_days=7, service_level=0.9) only',
        },
      ]);
    }
  }

  /// The recommendation of one SKU for the branch's current stock (counts and approved orders
  /// included), computed the way the server does.
  ({ReorderItem item, ReorderDecision decision}) _decision(
    String branchId,
    String skuId, {
    int? onHand,
    int? onOrder,
  }) {
    final stock = _item(branchId, skuId);
    final inputs = _decisionInputs[branchId];
    final itemInputs = inputs?.items[skuId];
    final windows = _windows[branchId]?[skuId];
    if (stock == null || inputs == null || itemInputs == null || windows == null) {
      throw StateError('no decision inputs for $branchId/$skuId');
    }
    final item = ReorderItem(
      isPerishable: stock['is_perishable']! as bool,
      shelfLifeDays: stock['shelf_life_days']! as int,
      leadTimeDays: stock['lead_time_days']! as int,
      minOrderQty: stock['min_order_qty']! as int,
      unitCost: itemInputs.unitCost,
      sellingPrice: itemInputs.sellingPrice,
      onHandQty: onHand ?? stock['on_hand_qty']! as int,
      onOrderQty: onOrder ?? stock['on_order_qty']! as int,
    );
    final decision = recommendOrder(
      item,
      windows,
      horizonDays: inputs.horizonDays,
      serviceLevel: inputs.serviceLevel,
    );
    return (item: item, decision: decision);
  }

  /// The exported recommendations of a branch with every stock-dependent field recomputed, in
  /// the server's order (status, then SKU).
  List<Json> _liveRecommendations(String branchId, String language) {
    final items = <Json>[];
    for (final exported in _jsonList(_recommendations['$branchId:$language']!['items'])) {
      final skuId = exported['sku_id']! as String;
      final (:item, :decision) = _decision(branchId, skuId);
      final explanation = _decisionInputs[branchId]!.items[skuId]!.explanation;
      items.add({
        ...exported,
        'on_hand_qty': item.onHandQty,
        'on_order_qty': item.onOrderQty,
        'inventory_status': _item(branchId, skuId)!['status'],
        'recommended_order_qty': decision.orderQty,
        'cost_estimate': decision.costEstimate(),
        'explainability': explanationJson(item, decision, explanation, language),
      });
    }
    int byStatus(Json r) => _statusOrder[r['inventory_status']]!;
    return items..sort((a, b) {
      final order = byStatus(a).compareTo(byStatus(b));
      return order != 0 ? order : (a['sku_id']! as String).compareTo(b['sku_id']! as String);
    });
  }

  Json _recommendationsFor(Json user, Map<String, Object?> query, String language) {
    final branchId = query['branch_id'];
    if (branchId is! String || branchId.isEmpty) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'branch_id', 'issue': 'required'},
      ]);
    }
    _ensureBranchAccess(user, branchId);
    _checkExportedSettings(
      _queryInt(query, 'horizon_days', 7, min: 1, max: 14),
      _queryDouble(query, 'service_level', 0.9),
    );
    final response = _copy(_recommendations['$branchId:$language']);
    var items = _liveRecommendations(branchId, language);
    final skuId = query['sku_id'];
    if (skuId is String) {
      items = items.where((i) => i['sku_id'] == skuId).toList();
      if (items.isEmpty) {
        throw _MockError(404, 'NOT_FOUND', [
          {'field': 'sku_id', 'issue': skuId},
        ]);
      }
    }
    final statuses = _queryList(query, 'status');
    if (statuses.isNotEmpty) {
      items = items.where((i) => statuses.contains(i['inventory_status'])).toList();
    }
    final daily = _queryBool(query, 'include_daily');
    final history = _queryBool(query, 'include_history');
    for (final item in items) {
      if (!daily) item['daily'] = null;
      if (!history) item['history'] = null;
    }
    response['items'] = items;
    return response;
  }

  // ---------------------------------------------------------------------------------------------
  // Purchase orders (§3.7-§3.10)
  // ---------------------------------------------------------------------------------------------
  _MockPo _findPo(Json user, int poId) {
    final po = _pos[poId];
    if (po == null) {
      throw const _MockError(404, 'NOT_FOUND', [
        {'field': 'po_id', 'issue': 'unknown purchase order'},
      ]);
    }
    if (!_visible(user).contains(po.branchId)) throw const _MockError(403, 'BRANCH_ACCESS_DENIED');
    return po;
  }

  Json _poDetail(Json user, int poId, String language) => _findPo(user, poId).detailJson(language);

  Json _listPos(Json user, Map<String, Object?> query) {
    final page = _queryInt(query, 'page', 1, min: 1);
    final pageSize = _queryInt(query, 'page_size', 25, min: 1, max: 100);
    final branchId = query['branch_id'];
    final List<String> branches;
    if (branchId is String) {
      _ensureBranchAccess(user, branchId);
      branches = [branchId];
    } else {
      branches = _visible(user);
    }
    final status = query['status'];
    final selected =
        _pos.values
            .where((po) => branches.contains(po.branchId))
            .where((po) => status is! String || po.status == status)
            .toList()
          ..sort((a, b) {
            final byTime = (b.summary['created_at']! as String).compareTo(
              a.summary['created_at']! as String,
            );
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          });
    final start = (page - 1) * pageSize;
    return {
      'items': [for (final po in selected.skip(start).take(pageSize)) po.summaryJson()],
      'page': page,
      'page_size': pageSize,
      'total': selected.length,
      'has_next': page * pageSize < selected.length,
    };
  }

  Json _createPo(Json user, Object? body, String language) {
    _ensureManager(user);
    if (body is! Map<String, Object?> || body['branch_id'] is! String) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'branch_id', 'issue': 'required'},
      ]);
    }
    final branchId = body['branch_id']! as String;
    _ensureBranchAccess(user, branchId);
    for (final po in _pos.values) {
      if (po.branchId == branchId && po.status == 'draft') {
        throw _MockError(409, 'DRAFT_ALREADY_EXISTS', [
          {'po_id': po.id},
        ]);
      }
    }
    final horizon = body['horizon_days'] ?? 7;
    final level = body['service_level'] ?? 0.9;
    if (horizon is! int || level is! num) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'horizon_days', 'issue': 'must be numbers'},
      ]);
    }
    _checkExportedSettings(horizon, level.toDouble());
    final requested = body['sku_ids'] is List<Object?>
        ? {for (final s in body['sku_ids']! as List<Object?>) s}
        : null;
    final english = _liveRecommendations(branchId, 'en');
    final indonesian = {
      for (final item in _liveRecommendations(branchId, 'id')) item['sku_id']! as String: item,
    };
    final known = {for (final i in english) i['sku_id']};
    if (requested != null) {
      final unknown = requested.difference(known).toList();
      if (unknown.isNotEmpty) {
        throw _MockError(404, 'NOT_FOUND', [
          for (final sku in unknown) {'field': 'sku_id', 'issue': sku},
        ]);
      }
    }
    final chosen =
        english
            .where((i) => requested == null || requested.contains(i['sku_id']))
            .where((i) => (i['recommended_order_qty']! as int) > 0)
            .toList()
          ..sort((a, b) => (a['sku_id']! as String).compareTo(b['sku_id']! as String));
    if (chosen.isEmpty) throw const _MockError(422, 'NOTHING_TO_ORDER');

    final poId = _nextPoId++;
    final items = <_MockPoItem>[];
    for (final rec in chosen) {
      final skuId = rec['sku_id']! as String;
      final qty = rec['recommended_order_qty']! as int;
      final unitCost = _decisionInputs[branchId]!.items[skuId]!.unitCost;
      final explainEn = _copy(rec['explainability']);
      final explainId = _copy(indonesian[rec['sku_id']]?['explainability'] ?? explainEn);
      items.add(
        _MockPoItem(
          data: {
            'po_item_id': _nextPoItemId++,
            'sku_id': rec['sku_id'],
            'name': rec['name'],
            'is_perishable': rec['is_perishable'],
            'recommended_qty': qty,
            'approved_qty': null,
            'override_reason': null,
            'unit_cost_idr': unitCost,
            'demand': _copy(rec['demand']),
            'on_hand_at_draft': rec['on_hand_qty'],
            'waste_cap_applied': explainEn['waste_cap_applied'],
          },
          explainability: {'en': explainEn, 'id': explainId},
          cap: _decision(branchId, skuId).decision.cap,
          unitCost: unitCost,
        ),
      );
    }
    final model = _recommendations['$branchId:en']!['model']! as Json;
    _pos[poId] = _MockPo(
      summary: {
        'po_id': poId,
        'branch_id': branchId,
        'status': 'draft',
        'decision': null,
        'horizon_days': horizon,
        'service_level': level.toDouble(),
        'forecast_run_id': model['run_id'],
        'created_by': user['username'],
        'created_at': _iso(_now()),
        'decided_by': null,
        'decided_at': null,
      },
      items: items,
    );
    return _pos[poId]!.detailJson(language);
  }

  String _checkReason(Object? value, String field) {
    final reason = value is String ? value.trim() : '';
    if (reason.length < _reasonMin) {
      throw _MockError(422, 'OVERRIDE_REASON_REQUIRED', [
        {'field': field, 'issue': 'must be $_reasonMin-$_reasonMax characters'},
      ]);
    }
    if (reason.length > _reasonMax) {
      throw _MockError(422, 'VALIDATION_ERROR', [
        {'field': field, 'issue': 'at most $_reasonMax characters'},
      ]);
    }
    return reason;
  }

  Json _decide(Json user, int poId, Object? body, String language) {
    _ensureManager(user);
    if (body is! Map<String, Object?> ||
        !const {'approve', 'modify', 'reject'}.contains(body['decision'])) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'decision', 'issue': 'approve, modify or reject'},
      ]);
    }
    final po = _findPo(user, poId);
    if (po.status != 'draft') throw const _MockError(409, 'PO_NOT_DRAFT');
    final decision = body['decision']! as String;
    final changes = body['items'];
    final recommended = {for (final item in po.items) item.id: item.recommended};

    String? reason;
    var approved = <int, int>{};
    final itemReasons = <int, String>{};
    switch (decision) {
      case 'approve':
        if (changes != null) {
          throw const _MockError(422, 'VALIDATION_ERROR', [
            {'field': 'items', 'issue': 'omit for approve'},
          ]);
        }
        final text = body['override_reason'];
        reason = text is String && text.trim().isNotEmpty ? text.trim() : null;
        if (reason != null && reason.length > _reasonMax) {
          throw const _MockError(422, 'VALIDATION_ERROR', [
            {'field': 'override_reason', 'issue': 'at most $_reasonMax characters'},
          ]);
        }
        approved = Map.of(recommended);
      case 'reject':
        reason = _checkReason(body['override_reason'], 'override_reason');
        if (changes != null) {
          throw const _MockError(422, 'VALIDATION_ERROR', [
            {'field': 'items', 'issue': 'omit for reject'},
          ]);
        }
      default:
        reason = _checkReason(body['override_reason'], 'override_reason');
        if (changes is! List<Object?> || changes.isEmpty) {
          throw const _MockError(422, 'VALIDATION_ERROR', [
            {'field': 'items', 'issue': 'required for modify'},
          ]);
        }
        final seen = <int>{};
        final problems = <Json>[];
        for (var i = 0; i < changes.length; i++) {
          final change = changes[i];
          final itemId = change is Map<String, Object?> ? change['po_item_id'] : null;
          final qty = change is Map<String, Object?> ? change['approved_qty'] : null;
          if (itemId is! int || !recommended.containsKey(itemId)) {
            problems.add({'field': 'items.$i.po_item_id', 'issue': 'unknown'});
          } else if (!seen.add(itemId)) {
            problems.add({'field': 'items.$i.po_item_id', 'issue': 'duplicate'});
          }
          if (qty is! int || qty < 0 || qty > 100000) {
            problems.add({'field': 'items.$i.approved_qty', 'issue': 'must be 0-100000'});
          }
        }
        if (problems.isNotEmpty) throw _MockError(422, 'VALIDATION_ERROR', problems);
        approved = Map.of(recommended);
        for (var i = 0; i < changes.length; i++) {
          final change = changes[i]! as Map<String, Object?>;
          final itemId = change['po_item_id']! as int;
          final qty = change['approved_qty']! as int;
          approved[itemId] = qty;
          if (qty != recommended[itemId]) {
            itemReasons[itemId] = change['override_reason'] != null
                ? _checkReason(change['override_reason'], 'items.$i.override_reason')
                : reason;
          }
        }
        if (mapEquals(approved, recommended)) {
          throw const _MockError(422, 'MODIFY_WITHOUT_CHANGES');
        }
    }

    final warnings = <Json>[];
    if (decision != 'reject') {
      for (final item in po.items) {
        final qty = approved[item.id]!;
        item.data
          ..['approved_qty'] = qty
          ..['override_reason'] = itemReasons[item.id];
        if (qty > 0) {
          final stock = _item(po.branchId, item.data['sku_id']! as String);
          if (stock != null) stock['on_order_qty'] = (stock['on_order_qty']! as int) + qty;
        }
        final cap = item.cap;
        if (item.data['is_perishable'] == true && cap != null && qty > cap + 1e-9) {
          warnings.add({
            'code': 'ABOVE_SHELF_LIFE_CAP',
            'po_item_id': item.id,
            'message': _message('ABOVE_SHELF_LIFE_CAP', language),
          });
        }
      }
    }
    po.summary
      ..['status'] = decision == 'reject' ? 'rejected' : 'approved'
      ..['decision'] = decision
      ..['decided_by'] = user['username']
      ..['decided_at'] = _iso(_now());
    po.decisionReason = reason;
    return {...po.detailJson(language), 'warnings': warnings};
  }

  // ---------------------------------------------------------------------------------------------
  // Analytics (§3.11)
  // ---------------------------------------------------------------------------------------------
  Json _kpisFor(Json user, Map<String, Object?> query) {
    var branchId = query['branch_id'] as String?;
    if (branchId != null) {
      _ensureBranchAccess(user, branchId);
    } else if (!_isManager(user)) {
      branchId = user['branch_id'] as String?;
    }
    final window = _queryInt(query, 'window_days', 28, min: 7, max: 90);
    if (window != 28) {
      throw const _MockError(422, 'VALIDATION_ERROR', [
        {'field': 'window_days', 'issue': 'mock mode serves the exported 28-day window only'},
      ]);
    }
    return _copy(_kpis[branchId ?? '*']);
  }

  // ---------------------------------------------------------------------------------------------
  // Query helpers (Dio sends query values as strings, numbers, booleans or lists)
  // ---------------------------------------------------------------------------------------------
  static int _queryInt(Map<String, Object?> query, String key, int fallback, {int? min, int? max}) {
    final raw = query[key];
    if (raw == null) return fallback;
    final value = raw is int ? raw : int.tryParse('$raw');
    if (value == null || (min != null && value < min) || (max != null && value > max)) {
      throw _MockError(422, 'VALIDATION_ERROR', [
        {'field': key, 'issue': 'out of range'},
      ]);
    }
    return value;
  }

  static double _queryDouble(Map<String, Object?> query, String key, double fallback) {
    final raw = query[key];
    if (raw == null) return fallback;
    final value = raw is num ? raw.toDouble() : double.tryParse('$raw');
    if (value == null) {
      throw _MockError(422, 'VALIDATION_ERROR', [
        {'field': key, 'issue': 'must be a number'},
      ]);
    }
    return value;
  }

  static bool _queryBool(Map<String, Object?> query, String key) {
    final raw = query[key];
    return raw == true || raw == 'true';
  }

  static List<String> _queryList(Map<String, Object?> query, String key) {
    final raw = query[key];
    if (raw == null) return const [];
    if (raw is List<Object?>) return [for (final v in raw) '$v'];
    return ['$raw'];
  }
}

/// Answers every request from [MockBackend] instead of the network (demo/offline mock mode).
class MockApiInterceptor extends Interceptor {
  MockApiInterceptor(this.backend, {this.latency = const Duration(milliseconds: 250)});

  final MockBackend backend;
  final Duration latency;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    unawaited(_answer(options, handler));
  }

  Future<void> _answer(RequestOptions options, RequestInterceptorHandler handler) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final MockResponse result;
    try {
      result = await backend.handle(
        MockRequest(
          method: options.method,
          path: options.path,
          query: options.queryParameters,
          body: options.data,
          headers: options.headers,
        ),
      );
    } on Object catch (error, stack) {
      // A defect in the mock itself: report it loudly and surface it like a server 500.
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack));
      handler.reject(
        DioException(
          requestOptions: options,
          error: error,
          stackTrace: stack,
          message: 'Mock backend failed: $error',
        ),
        true,
      );
      return;
    }
    final response = Response<Object?>(
      requestOptions: options,
      statusCode: result.statusCode,
      data: result.body,
      headers: Headers.fromMap({
        'x-request-id': [result.requestId],
      }),
    );
    if (result.statusCode >= 200 && result.statusCode < 300) {
      handler.resolve(response, true);
    } else {
      handler.reject(
        DioException.badResponse(
          statusCode: result.statusCode,
          requestOptions: options,
          response: response,
        ),
        true,
      );
    }
  }
}

/// Fails every request with a connection error while "simulate offline" is on (both modes).
class SimulatedOfflineInterceptor extends Interceptor {
  SimulatedOfflineInterceptor(this.isOffline);

  final bool Function() isOffline;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (isOffline()) {
      handler.reject(
        DioException.connectionError(
          requestOptions: options,
          reason: 'Simulated offline mode is on',
        ),
        true,
      );
      return;
    }
    handler.next(options);
  }
}
