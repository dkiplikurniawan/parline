import 'package:parline/core/models/json_reader.dart';

class StockCountEventDto {
  const StockCountEventDto({
    required this.clientEventId,
    required this.branchId,
    required this.skuId,
    required this.countedQty,
    required this.baseVersion,
    required this.countedAt,
    this.note,
    this.resolution,
    this.supersedesClientEventId,
  });

  final String clientEventId;
  final String branchId;
  final String skuId;
  final int countedQty;
  final int baseVersion;
  final DateTime countedAt;
  final String? note;
  final String? resolution;
  final String? supersedesClientEventId;

  Json toJson() => {
    'client_event_id': clientEventId,
    'branch_id': branchId,
    'sku_id': skuId,
    'counted_qty': countedQty,
    'base_version': baseVersion,
    'counted_at': countedAt.toUtc().toIso8601String(),
    'note': note,
    'resolution': resolution,
    'supersedes_client_event_id': supersedesClientEventId,
  };

  factory StockCountEventDto.fromJson(JsonReader r) => StockCountEventDto(
    clientEventId: r.string('client_event_id'),
    branchId: r.string('branch_id'),
    skuId: r.string('sku_id'),
    countedQty: r.integer('counted_qty'),
    baseVersion: r.integer('base_version'),
    countedAt: DateTime.parse(r.string('counted_at')).toUtc(),
    note: r.json['note'] as String?,
    resolution: r.json['resolution'] as String?,
    supersedesClientEventId: r.json['supersedes_client_event_id'] as String?,
  );
}

class ServerSnapshot {
  const ServerSnapshot({
    required this.onHandQty,
    required this.version,
    required this.updatedAt,
    required this.updatedBy,
    required this.source,
  });

  factory ServerSnapshot.fromJson(JsonReader r) => ServerSnapshot(
    onHandQty: r.integer('on_hand_qty'),
    version: r.integer('version'),
    updatedAt: r.dateTime('updated_at'),
    updatedBy: r.stringOrNull('updated_by'),
    source: r.string('source'),
  );

  final int onHandQty;
  final int version;
  final DateTime updatedAt;
  final String? updatedBy;
  final String source;

  Json toJson() => {
    'on_hand_qty': onHandQty,
    'version': version,
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'updated_by': updatedBy,
    'source': source,
  };
}

enum CountResultStatus { accepted, duplicate, conflict }

const _resultStatuses = {
  'accepted': CountResultStatus.accepted,
  'duplicate': CountResultStatus.duplicate,
  'conflict': CountResultStatus.conflict,
};

class StockCountResult {
  const StockCountResult({
    required this.clientEventId,
    required this.status,
    required this.skuId,
    required this.originalStatus,
    required this.yourCountedQty,
    required this.yourBaseVersion,
    required this.serverSnapshot,
  });

  factory StockCountResult.fromJson(JsonReader r) => StockCountResult(
    clientEventId: r.string('client_event_id'),
    status: r.oneOf('status', _resultStatuses),
    skuId: r.string('sku_id'),
    originalStatus: r.oneOfOrNull('original_status', _resultStatuses),
    yourCountedQty: r.integerOrNull('your_counted_qty'),
    yourBaseVersion: r.integerOrNull('your_base_version'),
    serverSnapshot: ServerSnapshot.fromJson(r.object('server_snapshot')),
  );

  final String clientEventId;
  final CountResultStatus status;
  final String skuId;
  final CountResultStatus? originalStatus;
  final int? yourCountedQty;
  final int? yourBaseVersion;
  final ServerSnapshot serverSnapshot;
}

class StockCountBatchResponse {
  const StockCountBatchResponse({
    required this.results,
    required this.accepted,
    required this.duplicate,
    required this.conflict,
  });

  factory StockCountBatchResponse.fromJson(JsonReader r) {
    final summary = r.object('summary');
    return StockCountBatchResponse(
      results: r.list('results', StockCountResult.fromJson),
      accepted: summary.integer('accepted'),
      duplicate: summary.integer('duplicate'),
      conflict: summary.integer('conflict'),
    );
  }

  final List<StockCountResult> results;
  final int accepted;
  final int duplicate;
  final int conflict;
}
