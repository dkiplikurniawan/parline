import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/db/database.dart';
import 'package:parline/core/models/stock_count.dart';
import 'package:parline/core/network/api_client.dart';
import 'package:parline/core/network/api_exception.dart';
import 'package:parline/core/network/mock_backend.dart';
import 'package:parline/core/sync/sync_service.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late MockBackend backend;
  late RestockApi api;
  late DateTime now;
  late SyncService service;

  /// What the uploader does on the next call: default sends through the mock API.
  late Future<StockCountBatchResponse> Function(List<StockCountEventDto>, String) upload;

  setUp(() {
    db = memoryDatabase();
    now = DateTime.utc(2026, 12, 1, 7, 30);
    backend = MockBackend(const FileFixtureSource(), clock: () => now);
    final dio = Dio(BaseOptions(baseUrl: 'http://mock.invalid'))
      ..interceptors.addAll([
        ApiHeadersInterceptor(token: () => 'demo-mock-token-staff', language: () => 'en'),
        MockApiInterceptor(backend, latency: Duration.zero),
      ]);
    api = RestockApi(dio);
    upload = (events, deviceId) => api.uploadCounts(events, deviceId: deviceId);
    service = SyncService(
      db: db,
      deviceId: 'device-test',
      clock: () => now,
      upload: (events, deviceId) => upload(events, deviceId),
    );
  });

  tearDown(() => db.close());

  Future<String> save(String sku, int qty, {int version = 1}) => service.saveCount(
    username: 'staff.central',
    branchId: 'BR01',
    skuId: sku,
    skuName: sku,
    unit: 'pcs',
    countedQty: qty,
    baseVersion: version,
    expectedQty: 10,
  );

  Future<OutboxEntry> entry(String id) async => (await db.outboxEntry(id))!;

  Future<SyncReport> sync({bool force = false}) =>
      service.sync(username: 'staff.central', trigger: SyncTrigger.manual, force: force);

  test('backoff doubles from 2 s and is capped at 5 min', () {
    expect(SyncService.backoffFor(1), const Duration(seconds: 2));
    expect(SyncService.backoffFor(2), const Duration(seconds: 4));
    expect(SyncService.backoffFor(4), const Duration(seconds: 16));
    expect(SyncService.backoffFor(30), const Duration(minutes: 5));
  });

  test('saving twice before upload replaces the unsent count; undo removes it', () async {
    final first = await save('SKU001', 5);
    final second = await save('SKU001', 8);
    expect(second, first);
    expect((await entry(first)).countedQty, 8);
    expect(await service.undo(first), isTrue);
    expect(await db.outboxEntry(first), isNull);
  });

  test('accepted counts become synced and are logged', () async {
    final id = await save('SKU001', 20);
    final report = await sync();
    expect(report.accepted, 1);
    final synced = await entry(id);
    expect(synced.state, OutboxState.synced);
    expect(synced.serverVersion, 2);
    expect(await service.undo(id), isFalse);
    final log = await db.watchSyncLog().first;
    expect(log.single.accepted, 1);
    expect(log.single.trigger, SyncTrigger.manual);
  });

  test('a lost response is retried with backoff and answered as a duplicate', () async {
    final id = await save('SKU001', 20);
    upload = (events, deviceId) async {
      await api.uploadCounts(events, deviceId: deviceId); // reaches the server …
      throw const NetworkException('connection reset'); // … but the answer is lost
    };
    final failed = await sync();
    expect(failed.error, 'connection reset');
    var pending = await entry(id);
    expect(pending.state, OutboxState.pending);
    expect(pending.attempts, 1);
    expect(pending.nextAttemptAt, now.add(const Duration(seconds: 2)));

    upload = (events, deviceId) => api.uploadCounts(events, deviceId: deviceId);
    expect((await sync()).sent, 0, reason: 'still inside the backoff window');
    now = now.add(const Duration(seconds: 3));
    final retried = await sync();
    expect(retried.duplicate, 1);
    pending = await entry(id);
    expect(pending.state, OutboxState.synced);
    expect(pending.serverQty, 20);
    expect(pending.serverVersion, 2, reason: 'applied exactly once');
  });

  test('conflict → keep mine uploads on top of the server version', () async {
    final id = await save(mockConflictSkuId, 7);
    final report = await sync();
    expect(report.conflict, 1);
    final conflict = await entry(id);
    expect(conflict.state, OutboxState.conflict);
    expect(conflict.serverQty, mockConflictRemoteQty);
    expect(conflict.serverUpdatedBy, 'manager.area1');

    final newId = await service.keepMine(id);
    expect((await entry(id)).state, OutboxState.keptMine);
    final queued = await entry(newId);
    expect(queued.resolution, 'keep_mine');
    expect(queued.supersedesClientEventId, id);
    expect(queued.baseVersion, conflict.serverVersion);

    expect((await sync()).accepted, 1);
    expect((await entry(newId)).serverQty, 7);
  });

  test('conflict → use server uploads nothing', () async {
    final id = await save(mockConflictSkuId, 7);
    await sync();
    await service.useServer(id);
    expect((await entry(id)).state, OutboxState.usedServer);
    expect((await sync()).sent, 0);
    expect(() => service.useServer(id), throwsStateError);
  });

  test('a 4xx answer marks the batch failed until "Retry now"', () async {
    final id = await service.saveCount(
      username: 'staff.central',
      branchId: 'BR02',
      skuId: 'SKU001',
      skuName: 'SKU001',
      unit: 'pcs',
      countedQty: 1,
      baseVersion: 1,
      expectedQty: 1,
    );
    final report = await sync();
    expect(report.error, startsWith('BRANCH_ACCESS_DENIED'));
    expect((await entry(id)).state, OutboxState.failed);
    expect((await sync(force: true)).sent, 0);
    await service.retryFailed('staff.central');
    expect((await entry(id)).state, OutboxState.pending);
  });

  test('more than 100 queued counts upload in batches of at most 100', () async {
    final sizes = <int>[];
    upload = (events, deviceId) {
      sizes.add(events.length);
      return api.uploadCounts(events, deviceId: deviceId);
    };
    final skus = [for (var i = 1; i <= 50; i++) 'SKU${i.toString().padLeft(3, '0')}'];
    for (var round = 0; round < 3; round++) {
      for (final sku in skus) {
        await db.insertOutbox(
          SyncOutboxCompanion.insert(
            clientEventId:
                '00000000-0000-4000-8000-${(round * 100 + skus.indexOf(sku)).toString().padLeft(12, '0')}',
            username: 'staff.central',
            branchId: 'BR01',
            skuId: sku,
            skuName: sku,
            unit: 'pcs',
            countedQty: 1,
            baseVersion: 1,
            expectedQty: 1,
            countedAt: now,
            state: OutboxState.pending,
          ),
        );
      }
    }
    final report = await sync();
    expect(sizes, [100, 50]);
    expect(report.sent, 150);
    expect(report.accepted + report.conflict, 150);
  });

  test('counts of another user on this phone are never uploaded as the current user', () async {
    await service.saveCount(
      username: 'someone.else',
      branchId: 'BR01',
      skuId: 'SKU001',
      skuName: 'SKU001',
      unit: 'pcs',
      countedQty: 1,
      baseVersion: 1,
      expectedQty: 1,
    );
    expect((await sync()).sent, 0);
  });
}
