import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:parline/core/db/database.dart';
import 'package:parline/core/models/stock_count.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:uuid/uuid.dart';

/// Uploads one batch; the production implementation is `RestockApi.uploadCounts`.
typedef CountUploader = Future<StockCountBatchResponse> Function(
  List<StockCountEventDto> events,
  String deviceId,
);

/// Outcome of one sync run, also written to the sync log (UX_SPEC S03).
class SyncReport {
  const SyncReport({
    this.sent = 0,
    this.accepted = 0,
    this.duplicate = 0,
    this.conflict = 0,
    this.failed = 0,
    this.error,
    this.sessionExpired = false,
  });

  final int sent;
  final int accepted;
  final int duplicate;
  final int conflict;
  final int failed;
  final String? error;
  final bool sessionExpired;

  bool get isEmpty => sent == 0 && error == null;

  SyncReport operator +(SyncReport other) => SyncReport(
    sent: sent + other.sent,
    accepted: accepted + other.accepted,
    duplicate: duplicate + other.duplicate,
    conflict: conflict + other.conflict,
    failed: failed + other.failed,
    error: other.error ?? error,
    sessionExpired: sessionExpired || other.sessionExpired,
  );
}

/// Offline-first stock-count sync (API_CONTRACT §2.3).
///
/// * Counts are written to the Drift outbox first; uploading never blocks saving.
/// * Uploads go oldest-first in batches of at most [maxBatch] events. Every event keeps its
///   `client_event_id`, so a replay after a lost response is answered `duplicate`, never applied
///   twice.
/// * Network and 5xx failures keep events pending with exponential backoff (2 s, 4 s, 8 s …
///   capped at 5 min). 4xx failures other than 401 mark the batch `failed` until "Retry now".
/// * A `conflict` stores the server snapshot for the conflict sheet (S11). "Keep mine" queues a
///   new event with `resolution: keep_mine` based on the server version; "Use server" uploads
///   nothing.
class SyncService {
  SyncService({
    required this.db,
    required this.upload,
    required this.deviceId,
    DateTime Function()? clock,
    Uuid? uuid,
  }) : _clock = clock ?? DateTime.now,
       _uuid = uuid ?? const Uuid();

  static const maxBatch = 100;
  static const baseBackoff = Duration(seconds: 2);
  static const maxBackoff = Duration(minutes: 5);

  final AppDatabase db;
  final CountUploader upload;
  final String deviceId;
  final DateTime Function() _clock;
  final Uuid _uuid;

  DateTime _now() => _clock().toUtc();

  static Duration backoffFor(int attempts) {
    final exponent = math.max(0, attempts - 1);
    final seconds = baseBackoff.inSeconds * math.pow(2, math.min(exponent, 16));
    return Duration(seconds: math.min(seconds.toInt(), maxBackoff.inSeconds));
  }

  /// Saves a count locally. An unsent count for the same item is replaced in place, because it
  /// never reached the server; a count that may have reached it gets a new event instead.
  Future<String> saveCount({
    required String username,
    required String branchId,
    required String skuId,
    required String skuName,
    required String unit,
    required int countedQty,
    required int baseVersion,
    required int expectedQty,
    String? note,
  }) async {
    final now = _now();
    final cleanNote = (note?.trim().isEmpty ?? true) ? null : note!.trim();
    final open =
        await (db.select(db.syncOutbox)..where(
              (t) =>
                  t.username.equals(username) &
                  t.branchId.equals(branchId) &
                  t.skuId.equals(skuId) &
                  t.state.equalsValue(OutboxState.pending) &
                  t.attempts.equals(0) &
                  t.resolution.isNull(),
            ))
            .getSingleOrNull();
    if (open != null) {
      await db.updateOutbox(
        open.clientEventId,
        SyncOutboxCompanion(
          countedQty: Value(countedQty),
          countedAt: Value(now),
          note: Value(cleanNote),
        ),
      );
      return open.clientEventId;
    }
    final clientEventId = _uuid.v4();
    await db.insertOutbox(
      SyncOutboxCompanion.insert(
        clientEventId: clientEventId,
        username: username,
        branchId: branchId,
        skuId: skuId,
        skuName: skuName,
        unit: unit,
        countedQty: countedQty,
        baseVersion: baseVersion,
        expectedQty: expectedQty,
        countedAt: now,
        note: Value(cleanNote),
        state: OutboxState.pending,
      ),
    );
    return clientEventId;
  }

  /// Undo right after saving (S08 snackbar): only while the event has never been sent.
  Future<bool> undo(String clientEventId) async {
    final entry = await db.outboxEntry(clientEventId);
    if (entry == null || entry.state != OutboxState.pending || entry.attempts > 0) return false;
    await db.deleteOutbox(clientEventId);
    return true;
  }

  /// Puts `failed` events back in the queue (S10 "Retry now").
  Future<void> retryFailed(String username) async {
    await (db.update(
      db.syncOutbox,
    )..where((t) => t.username.equals(username) & t.state.equalsValue(OutboxState.failed))).write(
      const SyncOutboxCompanion(state: Value(OutboxState.pending), nextAttemptAt: Value(null)),
    );
  }

  /// Uploads due events. [force] ignores backoff (manual "Sync now").
  Future<SyncReport> sync({
    required String username,
    required SyncTrigger trigger,
    bool force = false,
  }) async {
    var report = const SyncReport();
    String? requestId;
    final due = await db.dueEvents(username, _now(), force: force);
    for (var start = 0; start < due.length; start += maxBatch) {
      final batch = due.sublist(start, math.min(start + maxBatch, due.length));
      final (batchReport, batchRequestId) = await _sendBatch(batch);
      report += batchReport;
      requestId = batchRequestId ?? requestId;
      if (batchReport.error != null) break;
    }
    if (!report.isEmpty) {
      await db.addSyncLog(
        SyncLogCompanion.insert(
          at: _now(),
          trigger: trigger,
          sent: report.sent,
          accepted: report.accepted,
          duplicate: report.duplicate,
          conflict: report.conflict,
          failed: report.failed,
          error: Value(report.error),
          requestId: Value(requestId),
        ),
      );
    }
    return report;
  }

  Future<(SyncReport, String?)> _sendBatch(List<OutboxEntry> batch) async {
    final now = _now();
    for (final entry in batch) {
      await db.updateOutbox(
        entry.clientEventId,
        SyncOutboxCompanion(attempts: Value(entry.attempts + 1)),
      );
    }
    final StockCountBatchResponse response;
    try {
      response = await upload([for (final entry in batch) _toDto(entry)], deviceId);
    } on ApiException catch (error) {
      final retryable = error.statusCode >= 500 || error.statusCode == 401;
      for (final entry in batch) {
        await db.updateOutbox(
          entry.clientEventId,
          SyncOutboxCompanion(
            state: Value(retryable ? OutboxState.pending : OutboxState.failed),
            lastError: Value('${error.code}: ${error.message}'),
            nextAttemptAt: Value(retryable ? now.add(backoffFor(entry.attempts + 1)) : null),
          ),
        );
      }
      return (
        SyncReport(
          sent: batch.length,
          failed: batch.length,
          error: '${error.code}: ${error.message}',
          sessionExpired: error.statusCode == 401,
        ),
        error.requestId,
      );
    } on NetworkException catch (error) {
      for (final entry in batch) {
        await db.updateOutbox(
          entry.clientEventId,
          SyncOutboxCompanion(
            lastError: Value(error.message),
            nextAttemptAt: Value(now.add(backoffFor(entry.attempts + 1))),
          ),
        );
      }
      return (SyncReport(sent: batch.length, failed: batch.length, error: error.message), null);
    }

    final byId = {for (final entry in batch) entry.clientEventId: entry};
    var accepted = 0;
    var duplicate = 0;
    var conflict = 0;
    for (final result in response.results) {
      final entry = byId[result.clientEventId];
      if (entry == null) {
        throw StateError('The server answered for unknown event ${result.clientEventId}');
      }
      final snapshot = result.serverSnapshot;
      final serverFields = SyncOutboxCompanion(
        serverQty: Value(snapshot.onHandQty),
        serverVersion: Value(snapshot.version),
        serverUpdatedAt: Value(snapshot.updatedAt),
        serverUpdatedBy: Value(snapshot.updatedBy),
        lastError: const Value(null),
        nextAttemptAt: const Value(null),
      );
      final isConflict =
          result.status == CountResultStatus.conflict ||
          (result.status == CountResultStatus.duplicate &&
              result.originalStatus == CountResultStatus.conflict);
      switch (result.status) {
        case CountResultStatus.accepted:
          accepted++;
        case CountResultStatus.duplicate:
          duplicate++;
        case CountResultStatus.conflict:
          conflict++;
      }
      await db.updateOutbox(
        entry.clientEventId,
        serverFields.copyWith(
          state: Value(isConflict ? OutboxState.conflict : OutboxState.synced),
          syncedAt: Value(isConflict ? null : now),
        ),
      );
    }
    return (
      SyncReport(sent: batch.length, accepted: accepted, duplicate: duplicate, conflict: conflict),
      null,
    );
  }

  StockCountEventDto _toDto(OutboxEntry entry) => StockCountEventDto(
    clientEventId: entry.clientEventId,
    branchId: entry.branchId,
    skuId: entry.skuId,
    countedQty: entry.countedQty,
    baseVersion: entry.baseVersion,
    countedAt: entry.countedAt,
    note: entry.note,
    resolution: entry.resolution,
    supersedesClientEventId: entry.supersedesClientEventId,
  );

  /// "Keep my count": queue the same quantity again on top of the server's version.
  Future<String> keepMine(String clientEventId) async {
    final entry = await _conflicted(clientEventId);
    final newId = _uuid.v4();
    await db.transaction(() async {
      await db.insertOutbox(
        SyncOutboxCompanion.insert(
          clientEventId: newId,
          username: entry.username,
          branchId: entry.branchId,
          skuId: entry.skuId,
          skuName: entry.skuName,
          unit: entry.unit,
          countedQty: entry.countedQty,
          baseVersion: entry.serverVersion!,
          expectedQty: entry.serverQty!,
          countedAt: entry.countedAt,
          note: Value(entry.note),
          resolution: const Value('keep_mine'),
          supersedesClientEventId: Value(entry.clientEventId),
          state: OutboxState.pending,
        ),
      );
      await db.updateOutbox(
        clientEventId,
        const SyncOutboxCompanion(state: Value(OutboxState.keptMine)),
      );
    });
    return newId;
  }

  /// "Use server count": the server already holds the truth, so nothing is uploaded.
  Future<void> useServer(String clientEventId) async {
    await _conflicted(clientEventId);
    await db.updateOutbox(
      clientEventId,
      SyncOutboxCompanion(state: const Value(OutboxState.usedServer), syncedAt: Value(_now())),
    );
  }

  Future<OutboxEntry> _conflicted(String clientEventId) async {
    final entry = await db.outboxEntry(clientEventId);
    if (entry == null || entry.state != OutboxState.conflict || entry.serverVersion == null) {
      throw StateError('Event $clientEventId is not an unresolved conflict');
    }
    return entry;
  }
}
