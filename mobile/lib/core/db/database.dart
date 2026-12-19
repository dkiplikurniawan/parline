import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// Lifecycle of a stock count saved on this phone (UX_SPEC S10).
enum OutboxState {
  /// Waiting to upload; `lastError` + `nextAttemptAt` describe a failed attempt being retried.
  pending,

  /// The server accepted it (or already had it).
  synced,

  /// The server's version moved on; the user must choose (S11).
  conflict,

  /// Rejected for a reason retrying won't fix (e.g. 422/403). Needs "Retry now".
  failed,

  /// Conflict resolved with "Keep mine": a new pending event supersedes this one.
  keptMine,

  /// Conflict resolved with "Use server count": nothing is uploaded.
  usedServer,
}

enum SyncTrigger { manual, automatic, reconnect }

@DataClassName('OutboxEntry')
class SyncOutbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientEventId => text().unique()();
  TextColumn get username => text()();
  TextColumn get branchId => text()();
  TextColumn get skuId => text()();
  TextColumn get skuName => text()();
  TextColumn get unit => text()();
  IntColumn get countedQty => integer()();
  IntColumn get baseVersion => integer()();

  /// On-hand quantity the phone showed when the count was taken (for variance hints).
  IntColumn get expectedQty => integer()();
  DateTimeColumn get countedAt => dateTime()();
  TextColumn get note => text().nullable()();
  TextColumn get resolution => text().nullable()();
  TextColumn get supersedesClientEventId => text().nullable()();
  TextColumn get state => textEnum<OutboxState>()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  IntColumn get serverQty => integer().nullable()();
  IntColumn get serverVersion => integer().nullable()();
  DateTimeColumn get serverUpdatedAt => dateTime().nullable()();
  TextColumn get serverUpdatedBy => text().nullable()();
  DateTimeColumn get syncedAt => dateTime().nullable()();
}

@DataClassName('SyncLogEntry')
class SyncLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get at => dateTime()();
  TextColumn get trigger => textEnum<SyncTrigger>()();
  IntColumn get sent => integer()();
  IntColumn get accepted => integer()();
  IntColumn get duplicate => integer()();
  IntColumn get conflict => integer()();
  IntColumn get failed => integer()();
  TextColumn get error => text().nullable()();
  TextColumn get requestId => text().nullable()();
}

/// Last good API response per request key, for offline reads ("showing data from 07:42").
@DataClassName('CachedResponse')
class ResponseCache extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get body => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {cacheKey};
}

@DataClassName('SettingEntry')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// States that still need the user or the sync service.
const openOutboxStates = [OutboxState.pending, OutboxState.conflict, OutboxState.failed];

@DriftDatabase(tables: [SyncOutbox, SyncLog, ResponseCache, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.open() => AppDatabase(driftDatabase(name: 'parline'));

  @override
  int get schemaVersion => 1;

  // ---- settings -------------------------------------------------------------------------------
  Future<Map<String, String>> readSettings() async => {
    for (final row in await select(appSettings).get()) row.key: row.value,
  };

  Future<void> writeSetting(String key, String value) =>
      into(appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));

  // ---- response cache -------------------------------------------------------------------------
  Future<CachedResponse?> readCache(String key) =>
      (select(responseCache)..where((t) => t.cacheKey.equals(key))).getSingleOrNull();

  Future<void> writeCache(String key, String body, DateTime fetchedAt) => into(responseCache)
      .insertOnConflictUpdate(
        ResponseCacheCompanion.insert(cacheKey: key, body: body, fetchedAt: fetchedAt),
      );

  Future<int> clearCache() => delete(responseCache).go();

  // ---- outbox ---------------------------------------------------------------------------------
  Stream<List<OutboxEntry>> watchOutbox(String username) =>
      (select(syncOutbox)
            ..where((t) => t.username.equals(username))
            ..orderBy([(t) => OrderingTerm.desc(t.countedAt), (t) => OrderingTerm.desc(t.id)]))
          .watch();

  Future<List<OutboxEntry>> outboxFor(String username) =>
      (select(syncOutbox)..where((t) => t.username.equals(username))).get();

  Future<OutboxEntry?> outboxEntry(String clientEventId) =>
      (select(syncOutbox)..where((t) => t.clientEventId.equals(clientEventId))).getSingleOrNull();

  /// Pending events ready to send, oldest first.
  Future<List<OutboxEntry>> dueEvents(String username, DateTime now, {required bool force}) {
    final query = select(syncOutbox)
      ..where(
        (t) =>
            t.username.equals(username) &
            t.state.equalsValue(OutboxState.pending) &
            (force
                ? const Constant(true)
                : t.nextAttemptAt.isNull() | t.nextAttemptAt.isSmallerOrEqualValue(now)),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return query.get();
  }

  Future<int> countOpen(String username) async {
    final count = syncOutbox.id.count();
    final query = selectOnly(syncOutbox)
      ..addColumns([count])
      ..where(syncOutbox.username.equals(username) & syncOutbox.state.isInValues(openOutboxStates));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> insertOutbox(SyncOutboxCompanion entry) => into(syncOutbox).insert(entry);

  Future<void> updateOutbox(String clientEventId, SyncOutboxCompanion changes) =>
      (update(syncOutbox)..where((t) => t.clientEventId.equals(clientEventId))).write(changes);

  Future<int> deleteOutbox(String clientEventId) =>
      (delete(syncOutbox)..where((t) => t.clientEventId.equals(clientEventId))).go();

  // ---- sync log -------------------------------------------------------------------------------
  Stream<List<SyncLogEntry>> watchSyncLog({int limit = 200}) =>
      (select(syncLog)
            ..orderBy([(t) => OrderingTerm.desc(t.at), (t) => OrderingTerm.desc(t.id)])
            ..limit(limit))
          .watch();

  Future<int> addSyncLog(SyncLogCompanion entry) => into(syncLog).insert(entry);
}
