// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $SyncOutboxTable extends SyncOutbox with TableInfo<$SyncOutboxTable, OutboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _clientEventIdMeta = const VerificationMeta('clientEventId');
  @override
  late final GeneratedColumn<String> clientEventId = GeneratedColumn<String>(
    'client_event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _usernameMeta = const VerificationMeta('username');
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _branchIdMeta = const VerificationMeta('branchId');
  @override
  late final GeneratedColumn<String> branchId = GeneratedColumn<String>(
    'branch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _skuIdMeta = const VerificationMeta('skuId');
  @override
  late final GeneratedColumn<String> skuId = GeneratedColumn<String>(
    'sku_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _skuNameMeta = const VerificationMeta('skuName');
  @override
  late final GeneratedColumn<String> skuName = GeneratedColumn<String>(
    'sku_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countedQtyMeta = const VerificationMeta('countedQty');
  @override
  late final GeneratedColumn<int> countedQty = GeneratedColumn<int>(
    'counted_qty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseVersionMeta = const VerificationMeta('baseVersion');
  @override
  late final GeneratedColumn<int> baseVersion = GeneratedColumn<int>(
    'base_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expectedQtyMeta = const VerificationMeta('expectedQty');
  @override
  late final GeneratedColumn<int> expectedQty = GeneratedColumn<int>(
    'expected_qty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countedAtMeta = const VerificationMeta('countedAt');
  @override
  late final GeneratedColumn<DateTime> countedAt = GeneratedColumn<DateTime>(
    'counted_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resolutionMeta = const VerificationMeta('resolution');
  @override
  late final GeneratedColumn<String> resolution = GeneratedColumn<String>(
    'resolution',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supersedesClientEventIdMeta = const VerificationMeta(
    'supersedesClientEventId',
  );
  @override
  late final GeneratedColumn<String> supersedesClientEventId = GeneratedColumn<String>(
    'supersedes_client_event_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<OutboxState, String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<OutboxState>($SyncOutboxTable.$converterstate);
  static const VerificationMeta _attemptsMeta = const VerificationMeta('attempts');
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextAttemptAtMeta = const VerificationMeta('nextAttemptAt');
  @override
  late final GeneratedColumn<DateTime> nextAttemptAt = GeneratedColumn<DateTime>(
    'next_attempt_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta('lastError');
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverQtyMeta = const VerificationMeta('serverQty');
  @override
  late final GeneratedColumn<int> serverQty = GeneratedColumn<int>(
    'server_qty',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta('serverVersion');
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverUpdatedAtMeta = const VerificationMeta('serverUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> serverUpdatedAt = GeneratedColumn<DateTime>(
    'server_updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverUpdatedByMeta = const VerificationMeta('serverUpdatedBy');
  @override
  late final GeneratedColumn<String> serverUpdatedBy = GeneratedColumn<String>(
    'server_updated_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clientEventId,
    username,
    branchId,
    skuId,
    skuName,
    unit,
    countedQty,
    baseVersion,
    expectedQty,
    countedAt,
    note,
    resolution,
    supersedesClientEventId,
    state,
    attempts,
    nextAttemptAt,
    lastError,
    serverQty,
    serverVersion,
    serverUpdatedAt,
    serverUpdatedBy,
    syncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_event_id')) {
      context.handle(
        _clientEventIdMeta,
        clientEventId.isAcceptableOrUnknown(data['client_event_id']!, _clientEventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientEventIdMeta);
    }
    if (data.containsKey('username')) {
      context.handle(
        _usernameMeta,
        username.isAcceptableOrUnknown(data['username']!, _usernameMeta),
      );
    } else if (isInserting) {
      context.missing(_usernameMeta);
    }
    if (data.containsKey('branch_id')) {
      context.handle(
        _branchIdMeta,
        branchId.isAcceptableOrUnknown(data['branch_id']!, _branchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_branchIdMeta);
    }
    if (data.containsKey('sku_id')) {
      context.handle(_skuIdMeta, skuId.isAcceptableOrUnknown(data['sku_id']!, _skuIdMeta));
    } else if (isInserting) {
      context.missing(_skuIdMeta);
    }
    if (data.containsKey('sku_name')) {
      context.handle(_skuNameMeta, skuName.isAcceptableOrUnknown(data['sku_name']!, _skuNameMeta));
    } else if (isInserting) {
      context.missing(_skuNameMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(_unitMeta, unit.isAcceptableOrUnknown(data['unit']!, _unitMeta));
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('counted_qty')) {
      context.handle(
        _countedQtyMeta,
        countedQty.isAcceptableOrUnknown(data['counted_qty']!, _countedQtyMeta),
      );
    } else if (isInserting) {
      context.missing(_countedQtyMeta);
    }
    if (data.containsKey('base_version')) {
      context.handle(
        _baseVersionMeta,
        baseVersion.isAcceptableOrUnknown(data['base_version']!, _baseVersionMeta),
      );
    } else if (isInserting) {
      context.missing(_baseVersionMeta);
    }
    if (data.containsKey('expected_qty')) {
      context.handle(
        _expectedQtyMeta,
        expectedQty.isAcceptableOrUnknown(data['expected_qty']!, _expectedQtyMeta),
      );
    } else if (isInserting) {
      context.missing(_expectedQtyMeta);
    }
    if (data.containsKey('counted_at')) {
      context.handle(
        _countedAtMeta,
        countedAt.isAcceptableOrUnknown(data['counted_at']!, _countedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_countedAtMeta);
    }
    if (data.containsKey('note')) {
      context.handle(_noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('resolution')) {
      context.handle(
        _resolutionMeta,
        resolution.isAcceptableOrUnknown(data['resolution']!, _resolutionMeta),
      );
    }
    if (data.containsKey('supersedes_client_event_id')) {
      context.handle(
        _supersedesClientEventIdMeta,
        supersedesClientEventId.isAcceptableOrUnknown(
          data['supersedes_client_event_id']!,
          _supersedesClientEventIdMeta,
        ),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_attempt_at')) {
      context.handle(
        _nextAttemptAtMeta,
        nextAttemptAt.isAcceptableOrUnknown(data['next_attempt_at']!, _nextAttemptAtMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('server_qty')) {
      context.handle(
        _serverQtyMeta,
        serverQty.isAcceptableOrUnknown(data['server_qty']!, _serverQtyMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(data['server_version']!, _serverVersionMeta),
      );
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
        _serverUpdatedAtMeta,
        serverUpdatedAt.isAcceptableOrUnknown(data['server_updated_at']!, _serverUpdatedAtMeta),
      );
    }
    if (data.containsKey('server_updated_by')) {
      context.handle(
        _serverUpdatedByMeta,
        serverUpdatedBy.isAcceptableOrUnknown(data['server_updated_by']!, _serverUpdatedByMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OutboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxEntry(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      clientEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_event_id'],
      )!,
      username: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}username'],
      )!,
      branchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}branch_id'],
      )!,
      skuId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sku_id'],
      )!,
      skuName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sku_name'],
      )!,
      unit: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}unit'])!,
      countedQty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}counted_qty'],
      )!,
      baseVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}base_version'],
      )!,
      expectedQty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}expected_qty'],
      )!,
      countedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}counted_at'],
      )!,
      note: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}note']),
      resolution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolution'],
      ),
      supersedesClientEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}supersedes_client_event_id'],
      ),
      state: $SyncOutboxTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}state'])!,
      ),
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextAttemptAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_attempt_at'],
      ),
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      serverQty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_qty'],
      ),
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      serverUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}server_updated_at'],
      ),
      serverUpdatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_updated_by'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<OutboxState, String, String> $converterstate =
      const EnumNameConverter<OutboxState>(OutboxState.values);
}

class OutboxEntry extends DataClass implements Insertable<OutboxEntry> {
  final int id;
  final String clientEventId;
  final String username;
  final String branchId;
  final String skuId;
  final String skuName;
  final String unit;
  final int countedQty;
  final int baseVersion;

  /// On-hand quantity the phone showed when the count was taken (for variance hints).
  final int expectedQty;
  final DateTime countedAt;
  final String? note;
  final String? resolution;
  final String? supersedesClientEventId;
  final OutboxState state;
  final int attempts;
  final DateTime? nextAttemptAt;
  final String? lastError;
  final int? serverQty;
  final int? serverVersion;
  final DateTime? serverUpdatedAt;
  final String? serverUpdatedBy;
  final DateTime? syncedAt;
  const OutboxEntry({
    required this.id,
    required this.clientEventId,
    required this.username,
    required this.branchId,
    required this.skuId,
    required this.skuName,
    required this.unit,
    required this.countedQty,
    required this.baseVersion,
    required this.expectedQty,
    required this.countedAt,
    this.note,
    this.resolution,
    this.supersedesClientEventId,
    required this.state,
    required this.attempts,
    this.nextAttemptAt,
    this.lastError,
    this.serverQty,
    this.serverVersion,
    this.serverUpdatedAt,
    this.serverUpdatedBy,
    this.syncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_event_id'] = Variable<String>(clientEventId);
    map['username'] = Variable<String>(username);
    map['branch_id'] = Variable<String>(branchId);
    map['sku_id'] = Variable<String>(skuId);
    map['sku_name'] = Variable<String>(skuName);
    map['unit'] = Variable<String>(unit);
    map['counted_qty'] = Variable<int>(countedQty);
    map['base_version'] = Variable<int>(baseVersion);
    map['expected_qty'] = Variable<int>(expectedQty);
    map['counted_at'] = Variable<DateTime>(countedAt);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || resolution != null) {
      map['resolution'] = Variable<String>(resolution);
    }
    if (!nullToAbsent || supersedesClientEventId != null) {
      map['supersedes_client_event_id'] = Variable<String>(supersedesClientEventId);
    }
    {
      map['state'] = Variable<String>($SyncOutboxTable.$converterstate.toSql(state));
    }
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || nextAttemptAt != null) {
      map['next_attempt_at'] = Variable<DateTime>(nextAttemptAt);
    }
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    if (!nullToAbsent || serverQty != null) {
      map['server_qty'] = Variable<int>(serverQty);
    }
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    if (!nullToAbsent || serverUpdatedAt != null) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt);
    }
    if (!nullToAbsent || serverUpdatedBy != null) {
      map['server_updated_by'] = Variable<String>(serverUpdatedBy);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      id: Value(id),
      clientEventId: Value(clientEventId),
      username: Value(username),
      branchId: Value(branchId),
      skuId: Value(skuId),
      skuName: Value(skuName),
      unit: Value(unit),
      countedQty: Value(countedQty),
      baseVersion: Value(baseVersion),
      expectedQty: Value(expectedQty),
      countedAt: Value(countedAt),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      resolution: resolution == null && nullToAbsent ? const Value.absent() : Value(resolution),
      supersedesClientEventId: supersedesClientEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(supersedesClientEventId),
      state: Value(state),
      attempts: Value(attempts),
      nextAttemptAt: nextAttemptAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextAttemptAt),
      lastError: lastError == null && nullToAbsent ? const Value.absent() : Value(lastError),
      serverQty: serverQty == null && nullToAbsent ? const Value.absent() : Value(serverQty),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      serverUpdatedAt: serverUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(serverUpdatedAt),
      serverUpdatedBy: serverUpdatedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(serverUpdatedBy),
      syncedAt: syncedAt == null && nullToAbsent ? const Value.absent() : Value(syncedAt),
    );
  }

  factory OutboxEntry.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxEntry(
      id: serializer.fromJson<int>(json['id']),
      clientEventId: serializer.fromJson<String>(json['clientEventId']),
      username: serializer.fromJson<String>(json['username']),
      branchId: serializer.fromJson<String>(json['branchId']),
      skuId: serializer.fromJson<String>(json['skuId']),
      skuName: serializer.fromJson<String>(json['skuName']),
      unit: serializer.fromJson<String>(json['unit']),
      countedQty: serializer.fromJson<int>(json['countedQty']),
      baseVersion: serializer.fromJson<int>(json['baseVersion']),
      expectedQty: serializer.fromJson<int>(json['expectedQty']),
      countedAt: serializer.fromJson<DateTime>(json['countedAt']),
      note: serializer.fromJson<String?>(json['note']),
      resolution: serializer.fromJson<String?>(json['resolution']),
      supersedesClientEventId: serializer.fromJson<String?>(json['supersedesClientEventId']),
      state: $SyncOutboxTable.$converterstate.fromJson(serializer.fromJson<String>(json['state'])),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextAttemptAt: serializer.fromJson<DateTime?>(json['nextAttemptAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      serverQty: serializer.fromJson<int?>(json['serverQty']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      serverUpdatedAt: serializer.fromJson<DateTime?>(json['serverUpdatedAt']),
      serverUpdatedBy: serializer.fromJson<String?>(json['serverUpdatedBy']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientEventId': serializer.toJson<String>(clientEventId),
      'username': serializer.toJson<String>(username),
      'branchId': serializer.toJson<String>(branchId),
      'skuId': serializer.toJson<String>(skuId),
      'skuName': serializer.toJson<String>(skuName),
      'unit': serializer.toJson<String>(unit),
      'countedQty': serializer.toJson<int>(countedQty),
      'baseVersion': serializer.toJson<int>(baseVersion),
      'expectedQty': serializer.toJson<int>(expectedQty),
      'countedAt': serializer.toJson<DateTime>(countedAt),
      'note': serializer.toJson<String?>(note),
      'resolution': serializer.toJson<String?>(resolution),
      'supersedesClientEventId': serializer.toJson<String?>(supersedesClientEventId),
      'state': serializer.toJson<String>($SyncOutboxTable.$converterstate.toJson(state)),
      'attempts': serializer.toJson<int>(attempts),
      'nextAttemptAt': serializer.toJson<DateTime?>(nextAttemptAt),
      'lastError': serializer.toJson<String?>(lastError),
      'serverQty': serializer.toJson<int?>(serverQty),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'serverUpdatedAt': serializer.toJson<DateTime?>(serverUpdatedAt),
      'serverUpdatedBy': serializer.toJson<String?>(serverUpdatedBy),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
    };
  }

  OutboxEntry copyWith({
    int? id,
    String? clientEventId,
    String? username,
    String? branchId,
    String? skuId,
    String? skuName,
    String? unit,
    int? countedQty,
    int? baseVersion,
    int? expectedQty,
    DateTime? countedAt,
    Value<String?> note = const Value.absent(),
    Value<String?> resolution = const Value.absent(),
    Value<String?> supersedesClientEventId = const Value.absent(),
    OutboxState? state,
    int? attempts,
    Value<DateTime?> nextAttemptAt = const Value.absent(),
    Value<String?> lastError = const Value.absent(),
    Value<int?> serverQty = const Value.absent(),
    Value<int?> serverVersion = const Value.absent(),
    Value<DateTime?> serverUpdatedAt = const Value.absent(),
    Value<String?> serverUpdatedBy = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
  }) => OutboxEntry(
    id: id ?? this.id,
    clientEventId: clientEventId ?? this.clientEventId,
    username: username ?? this.username,
    branchId: branchId ?? this.branchId,
    skuId: skuId ?? this.skuId,
    skuName: skuName ?? this.skuName,
    unit: unit ?? this.unit,
    countedQty: countedQty ?? this.countedQty,
    baseVersion: baseVersion ?? this.baseVersion,
    expectedQty: expectedQty ?? this.expectedQty,
    countedAt: countedAt ?? this.countedAt,
    note: note.present ? note.value : this.note,
    resolution: resolution.present ? resolution.value : this.resolution,
    supersedesClientEventId: supersedesClientEventId.present
        ? supersedesClientEventId.value
        : this.supersedesClientEventId,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    nextAttemptAt: nextAttemptAt.present ? nextAttemptAt.value : this.nextAttemptAt,
    lastError: lastError.present ? lastError.value : this.lastError,
    serverQty: serverQty.present ? serverQty.value : this.serverQty,
    serverVersion: serverVersion.present ? serverVersion.value : this.serverVersion,
    serverUpdatedAt: serverUpdatedAt.present ? serverUpdatedAt.value : this.serverUpdatedAt,
    serverUpdatedBy: serverUpdatedBy.present ? serverUpdatedBy.value : this.serverUpdatedBy,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
  );
  OutboxEntry copyWithCompanion(SyncOutboxCompanion data) {
    return OutboxEntry(
      id: data.id.present ? data.id.value : this.id,
      clientEventId: data.clientEventId.present ? data.clientEventId.value : this.clientEventId,
      username: data.username.present ? data.username.value : this.username,
      branchId: data.branchId.present ? data.branchId.value : this.branchId,
      skuId: data.skuId.present ? data.skuId.value : this.skuId,
      skuName: data.skuName.present ? data.skuName.value : this.skuName,
      unit: data.unit.present ? data.unit.value : this.unit,
      countedQty: data.countedQty.present ? data.countedQty.value : this.countedQty,
      baseVersion: data.baseVersion.present ? data.baseVersion.value : this.baseVersion,
      expectedQty: data.expectedQty.present ? data.expectedQty.value : this.expectedQty,
      countedAt: data.countedAt.present ? data.countedAt.value : this.countedAt,
      note: data.note.present ? data.note.value : this.note,
      resolution: data.resolution.present ? data.resolution.value : this.resolution,
      supersedesClientEventId: data.supersedesClientEventId.present
          ? data.supersedesClientEventId.value
          : this.supersedesClientEventId,
      state: data.state.present ? data.state.value : this.state,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextAttemptAt: data.nextAttemptAt.present ? data.nextAttemptAt.value : this.nextAttemptAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      serverQty: data.serverQty.present ? data.serverQty.value : this.serverQty,
      serverVersion: data.serverVersion.present ? data.serverVersion.value : this.serverVersion,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
      serverUpdatedBy: data.serverUpdatedBy.present
          ? data.serverUpdatedBy.value
          : this.serverUpdatedBy,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxEntry(')
          ..write('id: $id, ')
          ..write('clientEventId: $clientEventId, ')
          ..write('username: $username, ')
          ..write('branchId: $branchId, ')
          ..write('skuId: $skuId, ')
          ..write('skuName: $skuName, ')
          ..write('unit: $unit, ')
          ..write('countedQty: $countedQty, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('expectedQty: $expectedQty, ')
          ..write('countedAt: $countedAt, ')
          ..write('note: $note, ')
          ..write('resolution: $resolution, ')
          ..write('supersedesClientEventId: $supersedesClientEventId, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('lastError: $lastError, ')
          ..write('serverQty: $serverQty, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('serverUpdatedBy: $serverUpdatedBy, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    clientEventId,
    username,
    branchId,
    skuId,
    skuName,
    unit,
    countedQty,
    baseVersion,
    expectedQty,
    countedAt,
    note,
    resolution,
    supersedesClientEventId,
    state,
    attempts,
    nextAttemptAt,
    lastError,
    serverQty,
    serverVersion,
    serverUpdatedAt,
    serverUpdatedBy,
    syncedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxEntry &&
          other.id == this.id &&
          other.clientEventId == this.clientEventId &&
          other.username == this.username &&
          other.branchId == this.branchId &&
          other.skuId == this.skuId &&
          other.skuName == this.skuName &&
          other.unit == this.unit &&
          other.countedQty == this.countedQty &&
          other.baseVersion == this.baseVersion &&
          other.expectedQty == this.expectedQty &&
          other.countedAt == this.countedAt &&
          other.note == this.note &&
          other.resolution == this.resolution &&
          other.supersedesClientEventId == this.supersedesClientEventId &&
          other.state == this.state &&
          other.attempts == this.attempts &&
          other.nextAttemptAt == this.nextAttemptAt &&
          other.lastError == this.lastError &&
          other.serverQty == this.serverQty &&
          other.serverVersion == this.serverVersion &&
          other.serverUpdatedAt == this.serverUpdatedAt &&
          other.serverUpdatedBy == this.serverUpdatedBy &&
          other.syncedAt == this.syncedAt);
}

class SyncOutboxCompanion extends UpdateCompanion<OutboxEntry> {
  final Value<int> id;
  final Value<String> clientEventId;
  final Value<String> username;
  final Value<String> branchId;
  final Value<String> skuId;
  final Value<String> skuName;
  final Value<String> unit;
  final Value<int> countedQty;
  final Value<int> baseVersion;
  final Value<int> expectedQty;
  final Value<DateTime> countedAt;
  final Value<String?> note;
  final Value<String?> resolution;
  final Value<String?> supersedesClientEventId;
  final Value<OutboxState> state;
  final Value<int> attempts;
  final Value<DateTime?> nextAttemptAt;
  final Value<String?> lastError;
  final Value<int?> serverQty;
  final Value<int?> serverVersion;
  final Value<DateTime?> serverUpdatedAt;
  final Value<String?> serverUpdatedBy;
  final Value<DateTime?> syncedAt;
  const SyncOutboxCompanion({
    this.id = const Value.absent(),
    this.clientEventId = const Value.absent(),
    this.username = const Value.absent(),
    this.branchId = const Value.absent(),
    this.skuId = const Value.absent(),
    this.skuName = const Value.absent(),
    this.unit = const Value.absent(),
    this.countedQty = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.expectedQty = const Value.absent(),
    this.countedAt = const Value.absent(),
    this.note = const Value.absent(),
    this.resolution = const Value.absent(),
    this.supersedesClientEventId = const Value.absent(),
    this.state = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.serverQty = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.serverUpdatedBy = const Value.absent(),
    this.syncedAt = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    this.id = const Value.absent(),
    required String clientEventId,
    required String username,
    required String branchId,
    required String skuId,
    required String skuName,
    required String unit,
    required int countedQty,
    required int baseVersion,
    required int expectedQty,
    required DateTime countedAt,
    this.note = const Value.absent(),
    this.resolution = const Value.absent(),
    this.supersedesClientEventId = const Value.absent(),
    required OutboxState state,
    this.attempts = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.serverQty = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.serverUpdatedBy = const Value.absent(),
    this.syncedAt = const Value.absent(),
  }) : clientEventId = Value(clientEventId),
       username = Value(username),
       branchId = Value(branchId),
       skuId = Value(skuId),
       skuName = Value(skuName),
       unit = Value(unit),
       countedQty = Value(countedQty),
       baseVersion = Value(baseVersion),
       expectedQty = Value(expectedQty),
       countedAt = Value(countedAt),
       state = Value(state);
  static Insertable<OutboxEntry> custom({
    Expression<int>? id,
    Expression<String>? clientEventId,
    Expression<String>? username,
    Expression<String>? branchId,
    Expression<String>? skuId,
    Expression<String>? skuName,
    Expression<String>? unit,
    Expression<int>? countedQty,
    Expression<int>? baseVersion,
    Expression<int>? expectedQty,
    Expression<DateTime>? countedAt,
    Expression<String>? note,
    Expression<String>? resolution,
    Expression<String>? supersedesClientEventId,
    Expression<String>? state,
    Expression<int>? attempts,
    Expression<DateTime>? nextAttemptAt,
    Expression<String>? lastError,
    Expression<int>? serverQty,
    Expression<int>? serverVersion,
    Expression<DateTime>? serverUpdatedAt,
    Expression<String>? serverUpdatedBy,
    Expression<DateTime>? syncedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientEventId != null) 'client_event_id': clientEventId,
      if (username != null) 'username': username,
      if (branchId != null) 'branch_id': branchId,
      if (skuId != null) 'sku_id': skuId,
      if (skuName != null) 'sku_name': skuName,
      if (unit != null) 'unit': unit,
      if (countedQty != null) 'counted_qty': countedQty,
      if (baseVersion != null) 'base_version': baseVersion,
      if (expectedQty != null) 'expected_qty': expectedQty,
      if (countedAt != null) 'counted_at': countedAt,
      if (note != null) 'note': note,
      if (resolution != null) 'resolution': resolution,
      if (supersedesClientEventId != null) 'supersedes_client_event_id': supersedesClientEventId,
      if (state != null) 'state': state,
      if (attempts != null) 'attempts': attempts,
      if (nextAttemptAt != null) 'next_attempt_at': nextAttemptAt,
      if (lastError != null) 'last_error': lastError,
      if (serverQty != null) 'server_qty': serverQty,
      if (serverVersion != null) 'server_version': serverVersion,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (serverUpdatedBy != null) 'server_updated_by': serverUpdatedBy,
      if (syncedAt != null) 'synced_at': syncedAt,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? clientEventId,
    Value<String>? username,
    Value<String>? branchId,
    Value<String>? skuId,
    Value<String>? skuName,
    Value<String>? unit,
    Value<int>? countedQty,
    Value<int>? baseVersion,
    Value<int>? expectedQty,
    Value<DateTime>? countedAt,
    Value<String?>? note,
    Value<String?>? resolution,
    Value<String?>? supersedesClientEventId,
    Value<OutboxState>? state,
    Value<int>? attempts,
    Value<DateTime?>? nextAttemptAt,
    Value<String?>? lastError,
    Value<int?>? serverQty,
    Value<int?>? serverVersion,
    Value<DateTime?>? serverUpdatedAt,
    Value<String?>? serverUpdatedBy,
    Value<DateTime?>? syncedAt,
  }) {
    return SyncOutboxCompanion(
      id: id ?? this.id,
      clientEventId: clientEventId ?? this.clientEventId,
      username: username ?? this.username,
      branchId: branchId ?? this.branchId,
      skuId: skuId ?? this.skuId,
      skuName: skuName ?? this.skuName,
      unit: unit ?? this.unit,
      countedQty: countedQty ?? this.countedQty,
      baseVersion: baseVersion ?? this.baseVersion,
      expectedQty: expectedQty ?? this.expectedQty,
      countedAt: countedAt ?? this.countedAt,
      note: note ?? this.note,
      resolution: resolution ?? this.resolution,
      supersedesClientEventId: supersedesClientEventId ?? this.supersedesClientEventId,
      state: state ?? this.state,
      attempts: attempts ?? this.attempts,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      lastError: lastError ?? this.lastError,
      serverQty: serverQty ?? this.serverQty,
      serverVersion: serverVersion ?? this.serverVersion,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      serverUpdatedBy: serverUpdatedBy ?? this.serverUpdatedBy,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientEventId.present) {
      map['client_event_id'] = Variable<String>(clientEventId.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (branchId.present) {
      map['branch_id'] = Variable<String>(branchId.value);
    }
    if (skuId.present) {
      map['sku_id'] = Variable<String>(skuId.value);
    }
    if (skuName.present) {
      map['sku_name'] = Variable<String>(skuName.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (countedQty.present) {
      map['counted_qty'] = Variable<int>(countedQty.value);
    }
    if (baseVersion.present) {
      map['base_version'] = Variable<int>(baseVersion.value);
    }
    if (expectedQty.present) {
      map['expected_qty'] = Variable<int>(expectedQty.value);
    }
    if (countedAt.present) {
      map['counted_at'] = Variable<DateTime>(countedAt.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (resolution.present) {
      map['resolution'] = Variable<String>(resolution.value);
    }
    if (supersedesClientEventId.present) {
      map['supersedes_client_event_id'] = Variable<String>(supersedesClientEventId.value);
    }
    if (state.present) {
      map['state'] = Variable<String>($SyncOutboxTable.$converterstate.toSql(state.value));
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextAttemptAt.present) {
      map['next_attempt_at'] = Variable<DateTime>(nextAttemptAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (serverQty.present) {
      map['server_qty'] = Variable<int>(serverQty.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt.value);
    }
    if (serverUpdatedBy.present) {
      map['server_updated_by'] = Variable<String>(serverUpdatedBy.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('id: $id, ')
          ..write('clientEventId: $clientEventId, ')
          ..write('username: $username, ')
          ..write('branchId: $branchId, ')
          ..write('skuId: $skuId, ')
          ..write('skuName: $skuName, ')
          ..write('unit: $unit, ')
          ..write('countedQty: $countedQty, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('expectedQty: $expectedQty, ')
          ..write('countedAt: $countedAt, ')
          ..write('note: $note, ')
          ..write('resolution: $resolution, ')
          ..write('supersedesClientEventId: $supersedesClientEventId, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('lastError: $lastError, ')
          ..write('serverQty: $serverQty, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('serverUpdatedBy: $serverUpdatedBy, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }
}

class $SyncLogTable extends SyncLog with TableInfo<$SyncLogTable, SyncLogEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncLogTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<SyncTrigger, String> trigger =
      GeneratedColumn<String>(
        'trigger',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<SyncTrigger>($SyncLogTable.$convertertrigger);
  static const VerificationMeta _sentMeta = const VerificationMeta('sent');
  @override
  late final GeneratedColumn<int> sent = GeneratedColumn<int>(
    'sent',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _acceptedMeta = const VerificationMeta('accepted');
  @override
  late final GeneratedColumn<int> accepted = GeneratedColumn<int>(
    'accepted',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _duplicateMeta = const VerificationMeta('duplicate');
  @override
  late final GeneratedColumn<int> duplicate = GeneratedColumn<int>(
    'duplicate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conflictMeta = const VerificationMeta('conflict');
  @override
  late final GeneratedColumn<int> conflict = GeneratedColumn<int>(
    'conflict',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _failedMeta = const VerificationMeta('failed');
  @override
  late final GeneratedColumn<int> failed = GeneratedColumn<int>(
    'failed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _requestIdMeta = const VerificationMeta('requestId');
  @override
  late final GeneratedColumn<String> requestId = GeneratedColumn<String>(
    'request_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    at,
    trigger,
    sent,
    accepted,
    duplicate,
    conflict,
    failed,
    error,
    requestId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncLogEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('sent')) {
      context.handle(_sentMeta, sent.isAcceptableOrUnknown(data['sent']!, _sentMeta));
    } else if (isInserting) {
      context.missing(_sentMeta);
    }
    if (data.containsKey('accepted')) {
      context.handle(
        _acceptedMeta,
        accepted.isAcceptableOrUnknown(data['accepted']!, _acceptedMeta),
      );
    } else if (isInserting) {
      context.missing(_acceptedMeta);
    }
    if (data.containsKey('duplicate')) {
      context.handle(
        _duplicateMeta,
        duplicate.isAcceptableOrUnknown(data['duplicate']!, _duplicateMeta),
      );
    } else if (isInserting) {
      context.missing(_duplicateMeta);
    }
    if (data.containsKey('conflict')) {
      context.handle(
        _conflictMeta,
        conflict.isAcceptableOrUnknown(data['conflict']!, _conflictMeta),
      );
    } else if (isInserting) {
      context.missing(_conflictMeta);
    }
    if (data.containsKey('failed')) {
      context.handle(_failedMeta, failed.isAcceptableOrUnknown(data['failed']!, _failedMeta));
    } else if (isInserting) {
      context.missing(_failedMeta);
    }
    if (data.containsKey('error')) {
      context.handle(_errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('request_id')) {
      context.handle(
        _requestIdMeta,
        requestId.isAcceptableOrUnknown(data['request_id']!, _requestIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncLogEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncLogEntry(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      at: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}at'])!,
      trigger: $SyncLogTable.$convertertrigger.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}trigger'])!,
      ),
      sent: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sent'])!,
      accepted: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}accepted'],
      )!,
      duplicate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duplicate'],
      )!,
      conflict: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}conflict'],
      )!,
      failed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}failed'],
      )!,
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
      requestId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}request_id'],
      ),
    );
  }

  @override
  $SyncLogTable createAlias(String alias) {
    return $SyncLogTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<SyncTrigger, String, String> $convertertrigger =
      const EnumNameConverter<SyncTrigger>(SyncTrigger.values);
}

class SyncLogEntry extends DataClass implements Insertable<SyncLogEntry> {
  final int id;
  final DateTime at;
  final SyncTrigger trigger;
  final int sent;
  final int accepted;
  final int duplicate;
  final int conflict;
  final int failed;
  final String? error;
  final String? requestId;
  const SyncLogEntry({
    required this.id,
    required this.at,
    required this.trigger,
    required this.sent,
    required this.accepted,
    required this.duplicate,
    required this.conflict,
    required this.failed,
    this.error,
    this.requestId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['at'] = Variable<DateTime>(at);
    {
      map['trigger'] = Variable<String>($SyncLogTable.$convertertrigger.toSql(trigger));
    }
    map['sent'] = Variable<int>(sent);
    map['accepted'] = Variable<int>(accepted);
    map['duplicate'] = Variable<int>(duplicate);
    map['conflict'] = Variable<int>(conflict);
    map['failed'] = Variable<int>(failed);
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    if (!nullToAbsent || requestId != null) {
      map['request_id'] = Variable<String>(requestId);
    }
    return map;
  }

  SyncLogCompanion toCompanion(bool nullToAbsent) {
    return SyncLogCompanion(
      id: Value(id),
      at: Value(at),
      trigger: Value(trigger),
      sent: Value(sent),
      accepted: Value(accepted),
      duplicate: Value(duplicate),
      conflict: Value(conflict),
      failed: Value(failed),
      error: error == null && nullToAbsent ? const Value.absent() : Value(error),
      requestId: requestId == null && nullToAbsent ? const Value.absent() : Value(requestId),
    );
  }

  factory SyncLogEntry.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncLogEntry(
      id: serializer.fromJson<int>(json['id']),
      at: serializer.fromJson<DateTime>(json['at']),
      trigger: $SyncLogTable.$convertertrigger.fromJson(
        serializer.fromJson<String>(json['trigger']),
      ),
      sent: serializer.fromJson<int>(json['sent']),
      accepted: serializer.fromJson<int>(json['accepted']),
      duplicate: serializer.fromJson<int>(json['duplicate']),
      conflict: serializer.fromJson<int>(json['conflict']),
      failed: serializer.fromJson<int>(json['failed']),
      error: serializer.fromJson<String?>(json['error']),
      requestId: serializer.fromJson<String?>(json['requestId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'at': serializer.toJson<DateTime>(at),
      'trigger': serializer.toJson<String>($SyncLogTable.$convertertrigger.toJson(trigger)),
      'sent': serializer.toJson<int>(sent),
      'accepted': serializer.toJson<int>(accepted),
      'duplicate': serializer.toJson<int>(duplicate),
      'conflict': serializer.toJson<int>(conflict),
      'failed': serializer.toJson<int>(failed),
      'error': serializer.toJson<String?>(error),
      'requestId': serializer.toJson<String?>(requestId),
    };
  }

  SyncLogEntry copyWith({
    int? id,
    DateTime? at,
    SyncTrigger? trigger,
    int? sent,
    int? accepted,
    int? duplicate,
    int? conflict,
    int? failed,
    Value<String?> error = const Value.absent(),
    Value<String?> requestId = const Value.absent(),
  }) => SyncLogEntry(
    id: id ?? this.id,
    at: at ?? this.at,
    trigger: trigger ?? this.trigger,
    sent: sent ?? this.sent,
    accepted: accepted ?? this.accepted,
    duplicate: duplicate ?? this.duplicate,
    conflict: conflict ?? this.conflict,
    failed: failed ?? this.failed,
    error: error.present ? error.value : this.error,
    requestId: requestId.present ? requestId.value : this.requestId,
  );
  SyncLogEntry copyWithCompanion(SyncLogCompanion data) {
    return SyncLogEntry(
      id: data.id.present ? data.id.value : this.id,
      at: data.at.present ? data.at.value : this.at,
      trigger: data.trigger.present ? data.trigger.value : this.trigger,
      sent: data.sent.present ? data.sent.value : this.sent,
      accepted: data.accepted.present ? data.accepted.value : this.accepted,
      duplicate: data.duplicate.present ? data.duplicate.value : this.duplicate,
      conflict: data.conflict.present ? data.conflict.value : this.conflict,
      failed: data.failed.present ? data.failed.value : this.failed,
      error: data.error.present ? data.error.value : this.error,
      requestId: data.requestId.present ? data.requestId.value : this.requestId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncLogEntry(')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('trigger: $trigger, ')
          ..write('sent: $sent, ')
          ..write('accepted: $accepted, ')
          ..write('duplicate: $duplicate, ')
          ..write('conflict: $conflict, ')
          ..write('failed: $failed, ')
          ..write('error: $error, ')
          ..write('requestId: $requestId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, at, trigger, sent, accepted, duplicate, conflict, failed, error, requestId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncLogEntry &&
          other.id == this.id &&
          other.at == this.at &&
          other.trigger == this.trigger &&
          other.sent == this.sent &&
          other.accepted == this.accepted &&
          other.duplicate == this.duplicate &&
          other.conflict == this.conflict &&
          other.failed == this.failed &&
          other.error == this.error &&
          other.requestId == this.requestId);
}

class SyncLogCompanion extends UpdateCompanion<SyncLogEntry> {
  final Value<int> id;
  final Value<DateTime> at;
  final Value<SyncTrigger> trigger;
  final Value<int> sent;
  final Value<int> accepted;
  final Value<int> duplicate;
  final Value<int> conflict;
  final Value<int> failed;
  final Value<String?> error;
  final Value<String?> requestId;
  const SyncLogCompanion({
    this.id = const Value.absent(),
    this.at = const Value.absent(),
    this.trigger = const Value.absent(),
    this.sent = const Value.absent(),
    this.accepted = const Value.absent(),
    this.duplicate = const Value.absent(),
    this.conflict = const Value.absent(),
    this.failed = const Value.absent(),
    this.error = const Value.absent(),
    this.requestId = const Value.absent(),
  });
  SyncLogCompanion.insert({
    this.id = const Value.absent(),
    required DateTime at,
    required SyncTrigger trigger,
    required int sent,
    required int accepted,
    required int duplicate,
    required int conflict,
    required int failed,
    this.error = const Value.absent(),
    this.requestId = const Value.absent(),
  }) : at = Value(at),
       trigger = Value(trigger),
       sent = Value(sent),
       accepted = Value(accepted),
       duplicate = Value(duplicate),
       conflict = Value(conflict),
       failed = Value(failed);
  static Insertable<SyncLogEntry> custom({
    Expression<int>? id,
    Expression<DateTime>? at,
    Expression<String>? trigger,
    Expression<int>? sent,
    Expression<int>? accepted,
    Expression<int>? duplicate,
    Expression<int>? conflict,
    Expression<int>? failed,
    Expression<String>? error,
    Expression<String>? requestId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (at != null) 'at': at,
      if (trigger != null) 'trigger': trigger,
      if (sent != null) 'sent': sent,
      if (accepted != null) 'accepted': accepted,
      if (duplicate != null) 'duplicate': duplicate,
      if (conflict != null) 'conflict': conflict,
      if (failed != null) 'failed': failed,
      if (error != null) 'error': error,
      if (requestId != null) 'request_id': requestId,
    });
  }

  SyncLogCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? at,
    Value<SyncTrigger>? trigger,
    Value<int>? sent,
    Value<int>? accepted,
    Value<int>? duplicate,
    Value<int>? conflict,
    Value<int>? failed,
    Value<String?>? error,
    Value<String?>? requestId,
  }) {
    return SyncLogCompanion(
      id: id ?? this.id,
      at: at ?? this.at,
      trigger: trigger ?? this.trigger,
      sent: sent ?? this.sent,
      accepted: accepted ?? this.accepted,
      duplicate: duplicate ?? this.duplicate,
      conflict: conflict ?? this.conflict,
      failed: failed ?? this.failed,
      error: error ?? this.error,
      requestId: requestId ?? this.requestId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (trigger.present) {
      map['trigger'] = Variable<String>($SyncLogTable.$convertertrigger.toSql(trigger.value));
    }
    if (sent.present) {
      map['sent'] = Variable<int>(sent.value);
    }
    if (accepted.present) {
      map['accepted'] = Variable<int>(accepted.value);
    }
    if (duplicate.present) {
      map['duplicate'] = Variable<int>(duplicate.value);
    }
    if (conflict.present) {
      map['conflict'] = Variable<int>(conflict.value);
    }
    if (failed.present) {
      map['failed'] = Variable<int>(failed.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (requestId.present) {
      map['request_id'] = Variable<String>(requestId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncLogCompanion(')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('trigger: $trigger, ')
          ..write('sent: $sent, ')
          ..write('accepted: $accepted, ')
          ..write('duplicate: $duplicate, ')
          ..write('conflict: $conflict, ')
          ..write('failed: $failed, ')
          ..write('error: $error, ')
          ..write('requestId: $requestId')
          ..write(')'))
        .toString();
  }
}

class $ResponseCacheTable extends ResponseCache
    with TableInfo<$ResponseCacheTable, CachedResponse> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ResponseCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta('cacheKey');
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta('fetchedAt');
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [cacheKey, body, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'response_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedResponse> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  CachedResponse map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedResponse(
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $ResponseCacheTable createAlias(String alias) {
    return $ResponseCacheTable(attachedDatabase, alias);
  }
}

class CachedResponse extends DataClass implements Insertable<CachedResponse> {
  final String cacheKey;
  final String body;
  final DateTime fetchedAt;
  const CachedResponse({required this.cacheKey, required this.body, required this.fetchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['body'] = Variable<String>(body);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  ResponseCacheCompanion toCompanion(bool nullToAbsent) {
    return ResponseCacheCompanion(
      cacheKey: Value(cacheKey),
      body: Value(body),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory CachedResponse.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedResponse(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      body: serializer.fromJson<String>(json['body']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'body': serializer.toJson<String>(body),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  CachedResponse copyWith({String? cacheKey, String? body, DateTime? fetchedAt}) => CachedResponse(
    cacheKey: cacheKey ?? this.cacheKey,
    body: body ?? this.body,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  CachedResponse copyWithCompanion(ResponseCacheCompanion data) {
    return CachedResponse(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      body: data.body.present ? data.body.value : this.body,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedResponse(')
          ..write('cacheKey: $cacheKey, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(cacheKey, body, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedResponse &&
          other.cacheKey == this.cacheKey &&
          other.body == this.body &&
          other.fetchedAt == this.fetchedAt);
}

class ResponseCacheCompanion extends UpdateCompanion<CachedResponse> {
  final Value<String> cacheKey;
  final Value<String> body;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const ResponseCacheCompanion({
    this.cacheKey = const Value.absent(),
    this.body = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ResponseCacheCompanion.insert({
    required String cacheKey,
    required String body,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : cacheKey = Value(cacheKey),
       body = Value(body),
       fetchedAt = Value(fetchedAt);
  static Insertable<CachedResponse> custom({
    Expression<String>? cacheKey,
    Expression<String>? body,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (body != null) 'body': body,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ResponseCacheCompanion copyWith({
    Value<String>? cacheKey,
    Value<String>? body,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return ResponseCacheCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      body: body ?? this.body,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ResponseCacheCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings with TableInfo<$AppSettingsTable, SettingEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingEntry(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class SettingEntry extends DataClass implements Insertable<SettingEntry> {
  final String key;
  final String value;
  const SettingEntry({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingEntry.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingEntry copyWith({String? key, String? value}) =>
      SettingEntry(key: key ?? this.key, value: value ?? this.value);
  SettingEntry copyWithCompanion(AppSettingsCompanion data) {
    return SettingEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingEntry(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingEntry && other.key == this.key && other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<SettingEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final $SyncLogTable syncLog = $SyncLogTable(this);
  late final $ResponseCacheTable responseCache = $ResponseCacheTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    syncOutbox,
    syncLog,
    responseCache,
    appSettings,
  ];
  @override
  DriftDatabaseOptions get options => const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$SyncOutboxTableCreateCompanionBuilder = SyncOutboxCompanion Function({
  Value<int> id,
  required String clientEventId,
  required String username,
  required String branchId,
  required String skuId,
  required String skuName,
  required String unit,
  required int countedQty,
  required int baseVersion,
  required int expectedQty,
  required DateTime countedAt,
  Value<String?> note,
  Value<String?> resolution,
  Value<String?> supersedesClientEventId,
  required OutboxState state,
  Value<int> attempts,
  Value<DateTime?> nextAttemptAt,
  Value<String?> lastError,
  Value<int?> serverQty,
  Value<int?> serverVersion,
  Value<DateTime?> serverUpdatedAt,
  Value<String?> serverUpdatedBy,
  Value<DateTime?> syncedAt,
});
typedef $$SyncOutboxTableUpdateCompanionBuilder = SyncOutboxCompanion Function({
  Value<int> id,
  Value<String> clientEventId,
  Value<String> username,
  Value<String> branchId,
  Value<String> skuId,
  Value<String> skuName,
  Value<String> unit,
  Value<int> countedQty,
  Value<int> baseVersion,
  Value<int> expectedQty,
  Value<DateTime> countedAt,
  Value<String?> note,
  Value<String?> resolution,
  Value<String?> supersedesClientEventId,
  Value<OutboxState> state,
  Value<int> attempts,
  Value<DateTime?> nextAttemptAt,
  Value<String?> lastError,
  Value<int?> serverQty,
  Value<int?> serverVersion,
  Value<DateTime?> serverUpdatedAt,
  Value<String?> serverUpdatedBy,
  Value<DateTime?> syncedAt,
});

class $$SyncOutboxTableFilterComposer extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientEventId =>
      $composableBuilder(column: $table.clientEventId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get branchId =>
      $composableBuilder(column: $table.branchId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get skuId =>
      $composableBuilder(column: $table.skuId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get skuName =>
      $composableBuilder(column: $table.skuName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get countedQty =>
      $composableBuilder(column: $table.countedQty, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get baseVersion =>
      $composableBuilder(column: $table.baseVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get expectedQty =>
      $composableBuilder(column: $table.expectedQty, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get countedAt =>
      $composableBuilder(column: $table.countedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resolution =>
      $composableBuilder(column: $table.resolution, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get supersedesClientEventId => $composableBuilder(
    column: $table.supersedesClientEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<OutboxState, OutboxState, String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get nextAttemptAt =>
      $composableBuilder(column: $table.nextAttemptAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverQty =>
      $composableBuilder(column: $table.serverQty, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverUpdatedBy => $composableBuilder(
    column: $table.serverUpdatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => ColumnFilters(column));
}

class $$SyncOutboxTableOrderingComposer extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientEventId => $composableBuilder(
    column: $table.clientEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get branchId =>
      $composableBuilder(column: $table.branchId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get skuId =>
      $composableBuilder(column: $table.skuId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get skuName =>
      $composableBuilder(column: $table.skuName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get countedQty =>
      $composableBuilder(column: $table.countedQty, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get baseVersion =>
      $composableBuilder(column: $table.baseVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get expectedQty =>
      $composableBuilder(column: $table.expectedQty, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get countedAt =>
      $composableBuilder(column: $table.countedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resolution =>
      $composableBuilder(column: $table.resolution, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get supersedesClientEventId => $composableBuilder(
    column: $table.supersedesClientEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get nextAttemptAt => $composableBuilder(
    column: $table.nextAttemptAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverQty =>
      $composableBuilder(column: $table.serverQty, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverUpdatedBy => $composableBuilder(
    column: $table.serverUpdatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => ColumnOrderings(column));
}

class $$SyncOutboxTableAnnotationComposer extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientEventId =>
      $composableBuilder(column: $table.clientEventId, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get branchId =>
      $composableBuilder(column: $table.branchId, builder: (column) => column);

  GeneratedColumn<String> get skuId =>
      $composableBuilder(column: $table.skuId, builder: (column) => column);

  GeneratedColumn<String> get skuName =>
      $composableBuilder(column: $table.skuName, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<int> get countedQty =>
      $composableBuilder(column: $table.countedQty, builder: (column) => column);

  GeneratedColumn<int> get baseVersion =>
      $composableBuilder(column: $table.baseVersion, builder: (column) => column);

  GeneratedColumn<int> get expectedQty =>
      $composableBuilder(column: $table.expectedQty, builder: (column) => column);

  GeneratedColumn<DateTime> get countedAt =>
      $composableBuilder(column: $table.countedAt, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get resolution =>
      $composableBuilder(column: $table.resolution, builder: (column) => column);

  GeneratedColumn<String> get supersedesClientEventId =>
      $composableBuilder(column: $table.supersedesClientEventId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<OutboxState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get nextAttemptAt =>
      $composableBuilder(column: $table.nextAttemptAt, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<int> get serverQty =>
      $composableBuilder(column: $table.serverQty, builder: (column) => column);

  GeneratedColumn<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => column);

  GeneratedColumn<DateTime> get serverUpdatedAt =>
      $composableBuilder(column: $table.serverUpdatedAt, builder: (column) => column);

  GeneratedColumn<String> get serverUpdatedBy =>
      $composableBuilder(column: $table.serverUpdatedBy, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          OutboxEntry,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (OutboxEntry, BaseReferences<_$AppDatabase, $SyncOutboxTable, OutboxEntry>),
          OutboxEntry,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientEventId = const Value.absent(),
                Value<String> username = const Value.absent(),
                Value<String> branchId = const Value.absent(),
                Value<String> skuId = const Value.absent(),
                Value<String> skuName = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<int> countedQty = const Value.absent(),
                Value<int> baseVersion = const Value.absent(),
                Value<int> expectedQty = const Value.absent(),
                Value<DateTime> countedAt = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> resolution = const Value.absent(),
                Value<String?> supersedesClientEventId = const Value.absent(),
                Value<OutboxState> state = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> nextAttemptAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<int?> serverQty = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<DateTime?> serverUpdatedAt = const Value.absent(),
                Value<String?> serverUpdatedBy = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
              }) => SyncOutboxCompanion(
                id: id,
                clientEventId: clientEventId,
                username: username,
                branchId: branchId,
                skuId: skuId,
                skuName: skuName,
                unit: unit,
                countedQty: countedQty,
                baseVersion: baseVersion,
                expectedQty: expectedQty,
                countedAt: countedAt,
                note: note,
                resolution: resolution,
                supersedesClientEventId: supersedesClientEventId,
                state: state,
                attempts: attempts,
                nextAttemptAt: nextAttemptAt,
                lastError: lastError,
                serverQty: serverQty,
                serverVersion: serverVersion,
                serverUpdatedAt: serverUpdatedAt,
                serverUpdatedBy: serverUpdatedBy,
                syncedAt: syncedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String clientEventId,
                required String username,
                required String branchId,
                required String skuId,
                required String skuName,
                required String unit,
                required int countedQty,
                required int baseVersion,
                required int expectedQty,
                required DateTime countedAt,
                Value<String?> note = const Value.absent(),
                Value<String?> resolution = const Value.absent(),
                Value<String?> supersedesClientEventId = const Value.absent(),
                required OutboxState state,
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> nextAttemptAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<int?> serverQty = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<DateTime?> serverUpdatedAt = const Value.absent(),
                Value<String?> serverUpdatedBy = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                id: id,
                clientEventId: clientEventId,
                username: username,
                branchId: branchId,
                skuId: skuId,
                skuName: skuName,
                unit: unit,
                countedQty: countedQty,
                baseVersion: baseVersion,
                expectedQty: expectedQty,
                countedAt: countedAt,
                note: note,
                resolution: resolution,
                supersedesClientEventId: supersedesClientEventId,
                state: state,
                attempts: attempts,
                nextAttemptAt: nextAttemptAt,
                lastError: lastError,
                serverQty: serverQty,
                serverVersion: serverVersion,
                serverUpdatedAt: serverUpdatedAt,
                serverUpdatedBy: serverUpdatedBy,
                syncedAt: syncedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, OutboxEntry>(table),
                  BaseReferences<_$AppDatabase, $SyncOutboxTable, OutboxEntry>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      OutboxEntry,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (OutboxEntry, BaseReferences<_$AppDatabase, $SyncOutboxTable, OutboxEntry>),
      OutboxEntry,
      PrefetchHooks Function()
    >;
typedef $$SyncLogTableCreateCompanionBuilder = SyncLogCompanion Function({
  Value<int> id,
  required DateTime at,
  required SyncTrigger trigger,
  required int sent,
  required int accepted,
  required int duplicate,
  required int conflict,
  required int failed,
  Value<String?> error,
  Value<String?> requestId,
});
typedef $$SyncLogTableUpdateCompanionBuilder = SyncLogCompanion Function({
  Value<int> id,
  Value<DateTime> at,
  Value<SyncTrigger> trigger,
  Value<int> sent,
  Value<int> accepted,
  Value<int> duplicate,
  Value<int> conflict,
  Value<int> failed,
  Value<String?> error,
  Value<String?> requestId,
});

class $$SyncLogTableFilterComposer extends Composer<_$AppDatabase, $SyncLogTable> {
  $$SyncLogTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<SyncTrigger, SyncTrigger, String> get trigger =>
      $composableBuilder(
        column: $table.trigger,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get sent =>
      $composableBuilder(column: $table.sent, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get accepted =>
      $composableBuilder(column: $table.accepted, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get duplicate =>
      $composableBuilder(column: $table.duplicate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get conflict =>
      $composableBuilder(column: $table.conflict, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get failed =>
      $composableBuilder(column: $table.failed, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get requestId =>
      $composableBuilder(column: $table.requestId, builder: (column) => ColumnFilters(column));
}

class $$SyncLogTableOrderingComposer extends Composer<_$AppDatabase, $SyncLogTable> {
  $$SyncLogTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get trigger =>
      $composableBuilder(column: $table.trigger, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sent =>
      $composableBuilder(column: $table.sent, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get accepted =>
      $composableBuilder(column: $table.accepted, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get duplicate =>
      $composableBuilder(column: $table.duplicate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get conflict =>
      $composableBuilder(column: $table.conflict, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get failed =>
      $composableBuilder(column: $table.failed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get requestId =>
      $composableBuilder(column: $table.requestId, builder: (column) => ColumnOrderings(column));
}

class $$SyncLogTableAnnotationComposer extends Composer<_$AppDatabase, $SyncLogTable> {
  $$SyncLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumnWithTypeConverter<SyncTrigger, String> get trigger =>
      $composableBuilder(column: $table.trigger, builder: (column) => column);

  GeneratedColumn<int> get sent =>
      $composableBuilder(column: $table.sent, builder: (column) => column);

  GeneratedColumn<int> get accepted =>
      $composableBuilder(column: $table.accepted, builder: (column) => column);

  GeneratedColumn<int> get duplicate =>
      $composableBuilder(column: $table.duplicate, builder: (column) => column);

  GeneratedColumn<int> get conflict =>
      $composableBuilder(column: $table.conflict, builder: (column) => column);

  GeneratedColumn<int> get failed =>
      $composableBuilder(column: $table.failed, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<String> get requestId =>
      $composableBuilder(column: $table.requestId, builder: (column) => column);
}

class $$SyncLogTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncLogTable,
          SyncLogEntry,
          $$SyncLogTableFilterComposer,
          $$SyncLogTableOrderingComposer,
          $$SyncLogTableAnnotationComposer,
          $$SyncLogTableCreateCompanionBuilder,
          $$SyncLogTableUpdateCompanionBuilder,
          (SyncLogEntry, BaseReferences<_$AppDatabase, $SyncLogTable, SyncLogEntry>),
          SyncLogEntry,
          PrefetchHooks Function()
        > {
  $$SyncLogTableTableManager(_$AppDatabase db, $SyncLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SyncLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SyncLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<SyncTrigger> trigger = const Value.absent(),
                Value<int> sent = const Value.absent(),
                Value<int> accepted = const Value.absent(),
                Value<int> duplicate = const Value.absent(),
                Value<int> conflict = const Value.absent(),
                Value<int> failed = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<String?> requestId = const Value.absent(),
              }) => SyncLogCompanion(
                id: id,
                at: at,
                trigger: trigger,
                sent: sent,
                accepted: accepted,
                duplicate: duplicate,
                conflict: conflict,
                failed: failed,
                error: error,
                requestId: requestId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime at,
                required SyncTrigger trigger,
                required int sent,
                required int accepted,
                required int duplicate,
                required int conflict,
                required int failed,
                Value<String?> error = const Value.absent(),
                Value<String?> requestId = const Value.absent(),
              }) => SyncLogCompanion.insert(
                id: id,
                at: at,
                trigger: trigger,
                sent: sent,
                accepted: accepted,
                duplicate: duplicate,
                conflict: conflict,
                failed: failed,
                error: error,
                requestId: requestId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncLogTable, SyncLogEntry>(table),
                  BaseReferences<_$AppDatabase, $SyncLogTable, SyncLogEntry>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncLogTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncLogTable,
      SyncLogEntry,
      $$SyncLogTableFilterComposer,
      $$SyncLogTableOrderingComposer,
      $$SyncLogTableAnnotationComposer,
      $$SyncLogTableCreateCompanionBuilder,
      $$SyncLogTableUpdateCompanionBuilder,
      (SyncLogEntry, BaseReferences<_$AppDatabase, $SyncLogTable, SyncLogEntry>),
      SyncLogEntry,
      PrefetchHooks Function()
    >;
typedef $$ResponseCacheTableCreateCompanionBuilder = ResponseCacheCompanion Function({
  required String cacheKey,
  required String body,
  required DateTime fetchedAt,
  Value<int> rowid,
});
typedef $$ResponseCacheTableUpdateCompanionBuilder = ResponseCacheCompanion Function({
  Value<String> cacheKey,
  Value<String> body,
  Value<DateTime> fetchedAt,
  Value<int> rowid,
});

class $$ResponseCacheTableFilterComposer extends Composer<_$AppDatabase, $ResponseCacheTable> {
  $$ResponseCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => ColumnFilters(column));
}

class $$ResponseCacheTableOrderingComposer extends Composer<_$AppDatabase, $ResponseCacheTable> {
  $$ResponseCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => ColumnOrderings(column));
}

class $$ResponseCacheTableAnnotationComposer extends Composer<_$AppDatabase, $ResponseCacheTable> {
  $$ResponseCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$ResponseCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ResponseCacheTable,
          CachedResponse,
          $$ResponseCacheTableFilterComposer,
          $$ResponseCacheTableOrderingComposer,
          $$ResponseCacheTableAnnotationComposer,
          $$ResponseCacheTableCreateCompanionBuilder,
          $$ResponseCacheTableUpdateCompanionBuilder,
          (CachedResponse, BaseReferences<_$AppDatabase, $ResponseCacheTable, CachedResponse>),
          CachedResponse,
          PrefetchHooks Function()
        > {
  $$ResponseCacheTableTableManager(_$AppDatabase db, $ResponseCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ResponseCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ResponseCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ResponseCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cacheKey = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ResponseCacheCompanion(
                cacheKey: cacheKey,
                body: body,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cacheKey,
                required String body,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => ResponseCacheCompanion.insert(
                cacheKey: cacheKey,
                body: body,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ResponseCacheTable, CachedResponse>(table),
                  BaseReferences<_$AppDatabase, $ResponseCacheTable, CachedResponse>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ResponseCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ResponseCacheTable,
      CachedResponse,
      $$ResponseCacheTableFilterComposer,
      $$ResponseCacheTableOrderingComposer,
      $$ResponseCacheTableAnnotationComposer,
      $$ResponseCacheTableCreateCompanionBuilder,
      $$ResponseCacheTableUpdateCompanionBuilder,
      (CachedResponse, BaseReferences<_$AppDatabase, $ResponseCacheTable, CachedResponse>),
      CachedResponse,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder = AppSettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$AppSettingsTableUpdateCompanionBuilder = AppSettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$AppSettingsTableFilterComposer extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$AppSettingsTableOrderingComposer extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$AppSettingsTableAnnotationComposer extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          SettingEntry,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (SettingEntry, BaseReferences<_$AppDatabase, $AppSettingsTable, SettingEntry>),
          SettingEntry,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, SettingEntry>(table),
                  BaseReferences<_$AppDatabase, $AppSettingsTable, SettingEntry>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      SettingEntry,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (SettingEntry, BaseReferences<_$AppDatabase, $AppSettingsTable, SettingEntry>),
      SettingEntry,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
  $$SyncLogTableTableManager get syncLog => $$SyncLogTableTableManager(_db, _db.syncLog);
  $$ResponseCacheTableTableManager get responseCache =>
      $$ResponseCacheTableTableManager(_db, _db.responseCache);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
