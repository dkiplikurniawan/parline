import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/models/analytics.dart';
import 'package:parline/core/models/auth.dart';
import 'package:parline/core/models/branch.dart';
import 'package:parline/core/models/inventory.dart';
import 'package:parline/core/models/json_reader.dart';
import 'package:parline/core/models/purchase_order.dart';
import 'package:parline/core/models/recommendation.dart';
import 'package:parline/core/network/api_client.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/network/mock_backend.dart';
import 'package:parline/core/sync/sync_service.dart';
import 'package:uuid/uuid.dart';

// =================================================================================================
// Configuration and settings
// =================================================================================================

/// Build-time configuration: `--dart-define=API_BASE_URL=...` and `--dart-define=MOCK_MODE=false`.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, required this.defaultMockMode});

  static const fromEnvironment = AppConfig(
    apiBaseUrl: String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000'),
    defaultMockMode: bool.fromEnvironment('MOCK_MODE', defaultValue: true),
  );

  final String apiBaseUrl;
  final bool defaultMockMode;
}

final configProvider = Provider<AppConfig>((ref) => AppConfig.fromEnvironment);

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

class AppSettingsState {
  const AppSettingsState({
    required this.language,
    required this.mockMode,
    required this.simulateOffline,
    required this.deviceId,
  });

  final String language;
  final bool mockMode;
  final bool simulateOffline;
  final String deviceId;

  AppSettingsState copyWith({String? language, bool? mockMode, bool? simulateOffline}) =>
      AppSettingsState(
        language: language ?? this.language,
        mockMode: mockMode ?? this.mockMode,
        simulateOffline: simulateOffline ?? this.simulateOffline,
        deviceId: deviceId,
      );

  static const _language = 'language';
  static const _mockMode = 'mock_mode';
  static const _simulateOffline = 'simulate_offline';
  static const _deviceId = 'device_id';

  /// Reads persisted settings; a first launch creates and stores a device id.
  static Future<AppSettingsState> load(AppDatabase db, AppConfig config) async {
    final stored = await db.readSettings();
    var deviceId = stored[_deviceId];
    if (deviceId == null) {
      deviceId = 'device-${const Uuid().v4()}';
      await db.writeSetting(_deviceId, deviceId);
    }
    return AppSettingsState(
      language: stored[_language] == 'id' ? 'id' : 'en',
      mockMode: switch (stored[_mockMode]) {
        'true' => true,
        'false' => false,
        _ => config.defaultMockMode,
      },
      simulateOffline: stored[_simulateOffline] == 'true',
      deviceId: deviceId,
    );
  }
}

/// Settings read before `runApp` (see main.dart); tests override it directly.
final initialSettingsProvider = Provider<AppSettingsState>(
  (ref) => AppSettingsState(
    language: 'en',
    mockMode: ref.watch(configProvider).defaultMockMode,
    simulateOffline: false,
    deviceId: 'device-test',
  ),
);

class SettingsController extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() => ref.watch(initialSettingsProvider);

  AppDatabase get _db => ref.read(databaseProvider);

  Future<void> setLanguage(String language) async {
    state = state.copyWith(language: language);
    await _db.writeSetting(AppSettingsState._language, language);
  }

  Future<void> setMockMode(bool value) async {
    if (value == state.mockMode) return;
    await ref.read(sessionProvider.notifier).signOut();
    state = state.copyWith(mockMode: value);
    await _db.writeSetting(AppSettingsState._mockMode, '$value');
  }

  Future<void> setSimulateOffline(bool value) async {
    state = state.copyWith(simulateOffline: value);
    await _db.writeSetting(AppSettingsState._simulateOffline, '$value');
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettingsState>(
  SettingsController.new,
);

// =================================================================================================
// Session
// =================================================================================================

class Session {
  const Session({required this.token, required this.user, required this.mock});

  factory Session.fromJson(JsonReader r) => Session(
    token: r.string('token'),
    user: UserProfile.fromJson(r.object('user')),
    mock: r.boolean('mock'),
  );

  final String token;
  final UserProfile user;
  final bool mock;

  Json toJson() => {'token': token, 'user': user.toJson(), 'mock': mock};
}

abstract interface class SessionStore {
  Future<Session?> read();

  Future<void> write(Session session);

  Future<void> clear();
}

/// Keeps the bearer token in the platform keystore/keychain, never in plain preferences.
class SecureSessionStore implements SessionStore {
  const SecureSessionStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'parline.session';
  final FlutterSecureStorage _storage;

  @override
  Future<Session?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return Session.fromJson(JsonReader.root(jsonDecode(raw)));
    } on FormatException {
      // A session written by an older build: drop it so the user simply signs in again.
      await _storage.delete(key: _key);
      return null;
    }
  }

  @override
  Future<void> write(Session session) =>
      _storage.write(key: _key, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class MemorySessionStore implements SessionStore {
  MemorySessionStore([this._session]);

  Session? _session;

  @override
  Future<Session?> read() async => _session;

  @override
  Future<void> write(Session session) async => _session = session;

  @override
  Future<void> clear() async => _session = null;
}

final sessionStoreProvider = Provider<SessionStore>((ref) => const SecureSessionStore());

/// Session restored before `runApp`; tests override it directly.
final initialSessionProvider = Provider<Session?>((ref) => null);

class SessionState {
  const SessionState({this.session, this.expired = false});

  final Session? session;

  /// True after a 401 signed the user out, so the login screen can say why.
  final bool expired;
}

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    final initial = ref.read(initialSessionProvider);
    final mockMode = ref.read(settingsProvider).mockMode;
    return SessionState(session: initial?.mock == mockMode ? initial : null);
  }

  Future<void> signIn(String username, String password) async {
    final result = await ref.read(apiProvider).login(username.trim(), password);
    final session = Session(
      token: result.accessToken,
      user: result.user,
      mock: ref.read(settingsProvider).mockMode,
    );
    await ref.read(sessionStoreProvider).write(session);
    state = SessionState(session: session);
  }

  /// Signs out. Unsynced counts stay in the outbox and upload at the user's next sign-in.
  Future<void> signOut({bool expired = false}) async {
    await ref.read(sessionStoreProvider).clear();
    await ref.read(databaseProvider).clearCache();
    state = SessionState(expired: expired);
  }

  void expire() {
    if (state.session != null) unawaited(signOut(expired: true));
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

final currentUserProvider = Provider<UserProfile?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.session?.user)),
);

// =================================================================================================
// Network
// =================================================================================================

final mockBackendProvider = Provider<MockBackend>((ref) => MockBackend(const AssetFixtureSource()));

final mockLatencyProvider = Provider<Duration>((ref) => const Duration(milliseconds: 250));

final apiProvider = Provider<RestockApi>((ref) {
  final config = ref.watch(configProvider);
  final mockMode = ref.watch(settingsProvider.select((s) => s.mockMode));
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 20),
      listFormat: ListFormat.multi,
    ),
  );
  dio.interceptors
    ..add(
      ApiHeadersInterceptor(
        token: () => ref.read(sessionProvider).session?.token,
        language: () => ref.read(settingsProvider).language,
      ),
    )
    ..add(SimulatedOfflineInterceptor(() => ref.read(settingsProvider).simulateOffline));
  if (mockMode) {
    dio.interceptors.add(
      MockApiInterceptor(ref.watch(mockBackendProvider), latency: ref.watch(mockLatencyProvider)),
    );
  }
  ref.onDispose(dio.close);
  return RestockApi(dio, onUnauthorized: () => ref.read(sessionProvider.notifier).expire());
});

/// Device connectivity from the OS. Mock mode ignores it (the mock server is on the phone).
final connectivityProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  bool online(List<ConnectivityResult> results) => results.any((r) => r != ConnectivityResult.none);
  yield online(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(online);
});

final isOnlineProvider = Provider<bool>((ref) {
  final settings = ref.watch(settingsProvider);
  if (settings.simulateOffline) return false;
  if (settings.mockMode) return true;
  return ref.watch(connectivityProvider).value ?? true;
});

// =================================================================================================
// Cached reads ("showing saved data from 07:42")
// =================================================================================================

class Cached<T> {
  const Cached({
    required this.data,
    required this.fetchedAt,
    required this.fromCache,
    this.refreshError,
  });

  final T data;
  final DateTime fetchedAt;
  final bool fromCache;

  /// Why the live request failed when [fromCache] is true.
  final AppException? refreshError;
}

/// Network first; on a network or 5xx failure, the last good response for the same key.
class CachedReader {
  CachedReader(this._db, this._keyPrefix);

  final AppDatabase _db;
  final String _keyPrefix;

  Future<Cached<T>> read<T>(
    String key,
    Future<Json> Function() request,
    T Function(Json json) parse,
  ) async {
    final cacheKey = '$_keyPrefix|$key';
    try {
      final json = await request();
      final data = parse(json);
      final now = DateTime.now().toUtc();
      await _db.writeCache(cacheKey, jsonEncode(json), now);
      return Cached(data: data, fetchedAt: now, fromCache: false);
    } on AppException catch (error) {
      final canFallBack =
          error is NetworkException || (error is ApiException && error.statusCode >= 500);
      if (!canFallBack) rethrow;
      final cached = await _db.readCache(cacheKey);
      if (cached == null) rethrow;
      return Cached(
        data: parse(JsonReader.root(jsonDecode(cached.body)).json),
        fetchedAt: cached.fetchedAt.toUtc(),
        fromCache: true,
        refreshError: error,
      );
    }
  }
}

final cachedReaderProvider = Provider<CachedReader>((ref) {
  final settings = ref.watch(settingsProvider);
  final user = ref.watch(currentUserProvider);
  final mode = settings.mockMode ? 'mock' : 'live';
  return CachedReader(ref.watch(databaseProvider), '$mode|${user?.username}|${settings.language}');
});

Future<Cached<T>> _cached<T>(
  Ref ref,
  String key,
  Future<Json> Function(RestockApi api) request,
  T Function(Json json) parse,
) {
  final api = ref.watch(apiProvider);
  return ref.watch(cachedReaderProvider).read(key, () => request(api), parse);
}

final branchesProvider = FutureProvider.autoDispose<Cached<BranchList>>(
  (ref) => _cached(
    ref,
    'branches',
    (api) => api.getJson(RestockApi.branchesPath),
    RestockApi.parseBranches,
  ),
);

/// Every inventory page of a branch (50 SKUs per branch in the demo), merged into one page so
/// search, filters and the barcode index also work offline.
final inventoryProvider = FutureProvider.autoDispose.family<Cached<InventoryPage>, String>(
  (ref, branchId) => _cached(ref, 'inventory:$branchId', (api) async {
    final items = <Object?>[];
    Json? first;
    for (var page = 1; ; page++) {
      final json = await api.getJson(
        RestockApi.inventoryPath(branchId),
        query: {'page': page, 'page_size': 100},
      );
      first ??= json;
      items.addAll(json['items']! as List<Object?>);
      if (json['has_next'] != true) break;
    }
    return {...first, 'items': items, 'page': 1, 'page_size': items.length, 'has_next': false};
  }, RestockApi.parseInventory),
);

final recommendationsProvider = FutureProvider.autoDispose
    .family<Cached<RecommendationsResponse>, String>(
      (ref, branchId) => _cached(
        ref,
        'recommendations:$branchId',
        (api) => api.getJson(RestockApi.recommendationsPath, query: {'branch_id': branchId}),
        RestockApi.parseRecommendations,
      ),
    );

final forecastDetailProvider = FutureProvider.autoDispose
    .family<Cached<RecommendationsResponse>, (String, String)>(
      (ref, key) => _cached(
        ref,
        'forecast:${key.$1}:${key.$2}',
        (api) => api.getJson(
          RestockApi.recommendationsPath,
          query: {
            'branch_id': key.$1,
            'sku_id': key.$2,
            'include_daily': true,
            'include_history': true,
          },
        ),
        RestockApi.parseRecommendations,
      ),
    );

final purchaseOrdersProvider = FutureProvider.autoDispose<Cached<PurchaseOrderPage>>(
  (ref) => _cached(
    ref,
    'purchase-orders',
    (api) => api.getJson(RestockApi.purchaseOrdersPath, query: {'page_size': 100}),
    RestockApi.parsePurchaseOrders,
  ),
);

final purchaseOrderProvider = FutureProvider.autoDispose.family<Cached<PurchaseOrderDetail>, int>(
  (ref, poId) => _cached(
    ref,
    'purchase-order:$poId',
    (api) => api.getJson('${RestockApi.purchaseOrdersPath}/$poId'),
    RestockApi.parsePurchaseOrder,
  ),
);

/// KPIs for one branch, or for every visible branch when the key is null.
final kpisProvider = FutureProvider.autoDispose.family<Cached<KpiResponse>, String?>(
  (ref, branchId) => _cached(
    ref,
    'kpis:${branchId ?? '*'}',
    (api) => api.getJson(RestockApi.kpisPath, query: {'window_days': 28, 'branch_id': ?branchId}),
    RestockApi.parseKpis,
  ),
);

// =================================================================================================
// Outbox and sync
// =================================================================================================

final syncServiceProvider = Provider<SyncService>((ref) {
  final api = ref.watch(apiProvider);
  return SyncService(
    db: ref.watch(databaseProvider),
    deviceId: ref.watch(settingsProvider.select((s) => s.deviceId)),
    upload: (events, deviceId) => api.uploadCounts(events, deviceId: deviceId),
  );
});

final outboxProvider = StreamProvider.autoDispose<List<OutboxEntry>>((ref) {
  final username = ref.watch(currentUserProvider.select((u) => u?.username));
  if (username == null) return Stream.value(const []);
  return ref.watch(databaseProvider).watchOutbox(username);
});

final syncLogProvider = StreamProvider.autoDispose<List<SyncLogEntry>>(
  (ref) => ref.watch(databaseProvider).watchSyncLog(),
);

class OutboxCounts {
  const OutboxCounts({this.pending = 0, this.conflict = 0, this.failed = 0});

  factory OutboxCounts.of(List<OutboxEntry> entries) => OutboxCounts(
    pending: entries.where((e) => e.state == OutboxState.pending).length,
    conflict: entries.where((e) => e.state == OutboxState.conflict).length,
    failed: entries.where((e) => e.state == OutboxState.failed).length,
  );

  final int pending;
  final int conflict;
  final int failed;

  int get open => pending + conflict + failed;
}

final outboxCountsProvider = Provider.autoDispose<OutboxCounts>(
  (ref) => OutboxCounts.of(ref.watch(outboxProvider).value ?? const []),
);

class SyncStatus {
  const SyncStatus({this.syncing = false, this.lastSyncAt, this.lastReport});

  final bool syncing;
  final DateTime? lastSyncAt;
  final SyncReport? lastReport;
}

/// Runs uploads: after each save, when the connection returns, every 30 s while events are due,
/// and on "Sync now".
class SyncController extends Notifier<SyncStatus> {
  static const interval = Duration(seconds: 30);
  Timer? _timer;

  @override
  SyncStatus build() {
    ref.listen<bool>(isOnlineProvider, (previous, online) {
      if (previous == false && online) unawaited(syncNow(SyncTrigger.reconnect));
    });
    _timer = Timer.periodic(interval, (_) => unawaited(syncNow(SyncTrigger.automatic)));
    ref.onDispose(() => _timer?.cancel());
    return const SyncStatus();
  }

  Future<SyncReport?> syncNow(SyncTrigger trigger, {bool force = false}) async {
    final user = ref.read(currentUserProvider);
    if (user == null || state.syncing || !ref.read(isOnlineProvider)) return null;
    final service = ref.read(syncServiceProvider);
    state = SyncStatus(syncing: true, lastSyncAt: state.lastSyncAt, lastReport: state.lastReport);
    SyncReport report;
    try {
      report = await service.sync(username: user.username, trigger: trigger, force: force);
    } finally {
      if (ref.mounted) {
        state = SyncStatus(lastSyncAt: state.lastSyncAt, lastReport: state.lastReport);
      }
    }
    if (!ref.mounted) return report;
    if (!report.isEmpty) {
      state = SyncStatus(lastSyncAt: DateTime.now().toUtc(), lastReport: report);
    }
    if (report.accepted + report.duplicate + report.conflict > 0) {
      // Counted stock changes status, branch risk and the recommended quantities.
      ref
        ..invalidate(inventoryProvider)
        ..invalidate(branchesProvider)
        ..invalidate(recommendationsProvider)
        ..invalidate(forecastDetailProvider);
    }
    if (report.sessionExpired) ref.read(sessionProvider.notifier).expire();
    return report;
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(SyncController.new);
