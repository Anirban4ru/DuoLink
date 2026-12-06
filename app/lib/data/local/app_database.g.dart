// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalMessagesTable extends LocalMessages
    with TableInfo<$LocalMessagesTable, LocalMessageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderIdMeta = const VerificationMeta(
    'senderId',
  );
  @override
  late final GeneratedColumn<String> senderId = GeneratedColumn<String>(
    'sender_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 8000,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _replyToIdMeta = const VerificationMeta(
    'replyToId',
  );
  @override
  late final GeneratedColumn<String> replyToId = GeneratedColumn<String>(
    'reply_to_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _replyPreviewMeta = const VerificationMeta(
    'replyPreview',
  );
  @override
  late final GeneratedColumn<String> replyPreview = GeneratedColumn<String>(
    'reply_preview',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtUtcMsMeta = const VerificationMeta(
    'createdAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> createdAtUtcMs = GeneratedColumn<int>(
    'created_at_utc_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deliveredAtUtcMsMeta = const VerificationMeta(
    'deliveredAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> deliveredAtUtcMs = GeneratedColumn<int>(
    'delivered_at_utc_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readAtUtcMsMeta = const VerificationMeta(
    'readAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> readAtUtcMs = GeneratedColumn<int>(
    'read_at_utc_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedForEveryoneAtUtcMsMeta =
      const VerificationMeta('deletedForEveryoneAtUtcMs');
  @override
  late final GeneratedColumn<int> deletedForEveryoneAtUtcMs =
      GeneratedColumn<int>(
        'deleted_for_everyone_at_utc_ms',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _deliveryStatusMeta = const VerificationMeta(
    'deliveryStatus',
  );
  @override
  late final GeneratedColumn<String> deliveryStatus = GeneratedColumn<String>(
    'delivery_status',
    aliasedName,
    false,
    check: () => deliveryStatus.isIn(const <String>[
      'sending',
      'sent',
      'delivered',
      'read',
      'failed',
    ]),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    clientId,
    serverId,
    spaceId,
    senderId,
    seq,
    body,
    replyToId,
    replyPreview,
    createdAtUtcMs,
    deliveredAtUtcMs,
    readAtUtcMs,
    deletedForEveryoneAtUtcMs,
    deliveryStatus,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalMessageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('sender_id')) {
      context.handle(
        _senderIdMeta,
        senderId.isAcceptableOrUnknown(data['sender_id']!, _senderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_senderIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('reply_to_id')) {
      context.handle(
        _replyToIdMeta,
        replyToId.isAcceptableOrUnknown(data['reply_to_id']!, _replyToIdMeta),
      );
    }
    if (data.containsKey('reply_preview')) {
      context.handle(
        _replyPreviewMeta,
        replyPreview.isAcceptableOrUnknown(
          data['reply_preview']!,
          _replyPreviewMeta,
        ),
      );
    }
    if (data.containsKey('created_at_utc_ms')) {
      context.handle(
        _createdAtUtcMsMeta,
        createdAtUtcMs.isAcceptableOrUnknown(
          data['created_at_utc_ms']!,
          _createdAtUtcMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMsMeta);
    }
    if (data.containsKey('delivered_at_utc_ms')) {
      context.handle(
        _deliveredAtUtcMsMeta,
        deliveredAtUtcMs.isAcceptableOrUnknown(
          data['delivered_at_utc_ms']!,
          _deliveredAtUtcMsMeta,
        ),
      );
    }
    if (data.containsKey('read_at_utc_ms')) {
      context.handle(
        _readAtUtcMsMeta,
        readAtUtcMs.isAcceptableOrUnknown(
          data['read_at_utc_ms']!,
          _readAtUtcMsMeta,
        ),
      );
    }
    if (data.containsKey('deleted_for_everyone_at_utc_ms')) {
      context.handle(
        _deletedForEveryoneAtUtcMsMeta,
        deletedForEveryoneAtUtcMs.isAcceptableOrUnknown(
          data['deleted_for_everyone_at_utc_ms']!,
          _deletedForEveryoneAtUtcMsMeta,
        ),
      );
    }
    if (data.containsKey('delivery_status')) {
      context.handle(
        _deliveryStatusMeta,
        deliveryStatus.isAcceptableOrUnknown(
          data['delivery_status']!,
          _deliveryStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deliveryStatusMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {clientId};
  @override
  LocalMessageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalMessageRow(
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      ),
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      senderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      ),
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      replyToId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reply_to_id'],
      ),
      replyPreview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reply_preview'],
      ),
      createdAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc_ms'],
      )!,
      deliveredAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}delivered_at_utc_ms'],
      ),
      readAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_at_utc_ms'],
      ),
      deletedForEveryoneAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_for_everyone_at_utc_ms'],
      ),
      deliveryStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_status'],
      )!,
    );
  }

  @override
  $LocalMessagesTable createAlias(String alias) {
    return $LocalMessagesTable(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
}

class LocalMessageRow extends DataClass implements Insertable<LocalMessageRow> {
  final String clientId;
  final String? serverId;
  final String spaceId;
  final String senderId;
  final int? seq;
  final String body;
  final String? replyToId;
  final String? replyPreview;
  final int createdAtUtcMs;
  final int? deliveredAtUtcMs;
  final int? readAtUtcMs;
  final int? deletedForEveryoneAtUtcMs;
  final String deliveryStatus;
  const LocalMessageRow({
    required this.clientId,
    this.serverId,
    required this.spaceId,
    required this.senderId,
    this.seq,
    required this.body,
    this.replyToId,
    this.replyPreview,
    required this.createdAtUtcMs,
    this.deliveredAtUtcMs,
    this.readAtUtcMs,
    this.deletedForEveryoneAtUtcMs,
    required this.deliveryStatus,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['client_id'] = Variable<String>(clientId);
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<String>(serverId);
    }
    map['space_id'] = Variable<String>(spaceId);
    map['sender_id'] = Variable<String>(senderId);
    if (!nullToAbsent || seq != null) {
      map['seq'] = Variable<int>(seq);
    }
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || replyToId != null) {
      map['reply_to_id'] = Variable<String>(replyToId);
    }
    if (!nullToAbsent || replyPreview != null) {
      map['reply_preview'] = Variable<String>(replyPreview);
    }
    map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs);
    if (!nullToAbsent || deliveredAtUtcMs != null) {
      map['delivered_at_utc_ms'] = Variable<int>(deliveredAtUtcMs);
    }
    if (!nullToAbsent || readAtUtcMs != null) {
      map['read_at_utc_ms'] = Variable<int>(readAtUtcMs);
    }
    if (!nullToAbsent || deletedForEveryoneAtUtcMs != null) {
      map['deleted_for_everyone_at_utc_ms'] = Variable<int>(
        deletedForEveryoneAtUtcMs,
      );
    }
    map['delivery_status'] = Variable<String>(deliveryStatus);
    return map;
  }

  LocalMessagesCompanion toCompanion(bool nullToAbsent) {
    return LocalMessagesCompanion(
      clientId: Value(clientId),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      spaceId: Value(spaceId),
      senderId: Value(senderId),
      seq: seq == null && nullToAbsent ? const Value.absent() : Value(seq),
      body: Value(body),
      replyToId: replyToId == null && nullToAbsent
          ? const Value.absent()
          : Value(replyToId),
      replyPreview: replyPreview == null && nullToAbsent
          ? const Value.absent()
          : Value(replyPreview),
      createdAtUtcMs: Value(createdAtUtcMs),
      deliveredAtUtcMs: deliveredAtUtcMs == null && nullToAbsent
          ? const Value.absent()
          : Value(deliveredAtUtcMs),
      readAtUtcMs: readAtUtcMs == null && nullToAbsent
          ? const Value.absent()
          : Value(readAtUtcMs),
      deletedForEveryoneAtUtcMs:
          deletedForEveryoneAtUtcMs == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedForEveryoneAtUtcMs),
      deliveryStatus: Value(deliveryStatus),
    );
  }

  factory LocalMessageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalMessageRow(
      clientId: serializer.fromJson<String>(json['clientId']),
      serverId: serializer.fromJson<String?>(json['serverId']),
      spaceId: serializer.fromJson<String>(json['spaceId']),
      senderId: serializer.fromJson<String>(json['senderId']),
      seq: serializer.fromJson<int?>(json['seq']),
      body: serializer.fromJson<String>(json['body']),
      replyToId: serializer.fromJson<String?>(json['replyToId']),
      replyPreview: serializer.fromJson<String?>(json['replyPreview']),
      createdAtUtcMs: serializer.fromJson<int>(json['createdAtUtcMs']),
      deliveredAtUtcMs: serializer.fromJson<int?>(json['deliveredAtUtcMs']),
      readAtUtcMs: serializer.fromJson<int?>(json['readAtUtcMs']),
      deletedForEveryoneAtUtcMs: serializer.fromJson<int?>(
        json['deletedForEveryoneAtUtcMs'],
      ),
      deliveryStatus: serializer.fromJson<String>(json['deliveryStatus']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'clientId': serializer.toJson<String>(clientId),
      'serverId': serializer.toJson<String?>(serverId),
      'spaceId': serializer.toJson<String>(spaceId),
      'senderId': serializer.toJson<String>(senderId),
      'seq': serializer.toJson<int?>(seq),
      'body': serializer.toJson<String>(body),
      'replyToId': serializer.toJson<String?>(replyToId),
      'replyPreview': serializer.toJson<String?>(replyPreview),
      'createdAtUtcMs': serializer.toJson<int>(createdAtUtcMs),
      'deliveredAtUtcMs': serializer.toJson<int?>(deliveredAtUtcMs),
      'readAtUtcMs': serializer.toJson<int?>(readAtUtcMs),
      'deletedForEveryoneAtUtcMs': serializer.toJson<int?>(
        deletedForEveryoneAtUtcMs,
      ),
      'deliveryStatus': serializer.toJson<String>(deliveryStatus),
    };
  }

  LocalMessageRow copyWith({
    String? clientId,
    Value<String?> serverId = const Value.absent(),
    String? spaceId,
    String? senderId,
    Value<int?> seq = const Value.absent(),
    String? body,
    Value<String?> replyToId = const Value.absent(),
    Value<String?> replyPreview = const Value.absent(),
    int? createdAtUtcMs,
    Value<int?> deliveredAtUtcMs = const Value.absent(),
    Value<int?> readAtUtcMs = const Value.absent(),
    Value<int?> deletedForEveryoneAtUtcMs = const Value.absent(),
    String? deliveryStatus,
  }) => LocalMessageRow(
    clientId: clientId ?? this.clientId,
    serverId: serverId.present ? serverId.value : this.serverId,
    spaceId: spaceId ?? this.spaceId,
    senderId: senderId ?? this.senderId,
    seq: seq.present ? seq.value : this.seq,
    body: body ?? this.body,
    replyToId: replyToId.present ? replyToId.value : this.replyToId,
    replyPreview: replyPreview.present ? replyPreview.value : this.replyPreview,
    createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
    deliveredAtUtcMs: deliveredAtUtcMs.present
        ? deliveredAtUtcMs.value
        : this.deliveredAtUtcMs,
    readAtUtcMs: readAtUtcMs.present ? readAtUtcMs.value : this.readAtUtcMs,
    deletedForEveryoneAtUtcMs: deletedForEveryoneAtUtcMs.present
        ? deletedForEveryoneAtUtcMs.value
        : this.deletedForEveryoneAtUtcMs,
    deliveryStatus: deliveryStatus ?? this.deliveryStatus,
  );
  LocalMessageRow copyWithCompanion(LocalMessagesCompanion data) {
    return LocalMessageRow(
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      senderId: data.senderId.present ? data.senderId.value : this.senderId,
      seq: data.seq.present ? data.seq.value : this.seq,
      body: data.body.present ? data.body.value : this.body,
      replyToId: data.replyToId.present ? data.replyToId.value : this.replyToId,
      replyPreview: data.replyPreview.present
          ? data.replyPreview.value
          : this.replyPreview,
      createdAtUtcMs: data.createdAtUtcMs.present
          ? data.createdAtUtcMs.value
          : this.createdAtUtcMs,
      deliveredAtUtcMs: data.deliveredAtUtcMs.present
          ? data.deliveredAtUtcMs.value
          : this.deliveredAtUtcMs,
      readAtUtcMs: data.readAtUtcMs.present
          ? data.readAtUtcMs.value
          : this.readAtUtcMs,
      deletedForEveryoneAtUtcMs: data.deletedForEveryoneAtUtcMs.present
          ? data.deletedForEveryoneAtUtcMs.value
          : this.deletedForEveryoneAtUtcMs,
      deliveryStatus: data.deliveryStatus.present
          ? data.deliveryStatus.value
          : this.deliveryStatus,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalMessageRow(')
          ..write('clientId: $clientId, ')
          ..write('serverId: $serverId, ')
          ..write('spaceId: $spaceId, ')
          ..write('senderId: $senderId, ')
          ..write('seq: $seq, ')
          ..write('body: $body, ')
          ..write('replyToId: $replyToId, ')
          ..write('replyPreview: $replyPreview, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('deliveredAtUtcMs: $deliveredAtUtcMs, ')
          ..write('readAtUtcMs: $readAtUtcMs, ')
          ..write('deletedForEveryoneAtUtcMs: $deletedForEveryoneAtUtcMs, ')
          ..write('deliveryStatus: $deliveryStatus')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    clientId,
    serverId,
    spaceId,
    senderId,
    seq,
    body,
    replyToId,
    replyPreview,
    createdAtUtcMs,
    deliveredAtUtcMs,
    readAtUtcMs,
    deletedForEveryoneAtUtcMs,
    deliveryStatus,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalMessageRow &&
          other.clientId == this.clientId &&
          other.serverId == this.serverId &&
          other.spaceId == this.spaceId &&
          other.senderId == this.senderId &&
          other.seq == this.seq &&
          other.body == this.body &&
          other.replyToId == this.replyToId &&
          other.replyPreview == this.replyPreview &&
          other.createdAtUtcMs == this.createdAtUtcMs &&
          other.deliveredAtUtcMs == this.deliveredAtUtcMs &&
          other.readAtUtcMs == this.readAtUtcMs &&
          other.deletedForEveryoneAtUtcMs == this.deletedForEveryoneAtUtcMs &&
          other.deliveryStatus == this.deliveryStatus);
}

class LocalMessagesCompanion extends UpdateCompanion<LocalMessageRow> {
  final Value<String> clientId;
  final Value<String?> serverId;
  final Value<String> spaceId;
  final Value<String> senderId;
  final Value<int?> seq;
  final Value<String> body;
  final Value<String?> replyToId;
  final Value<String?> replyPreview;
  final Value<int> createdAtUtcMs;
  final Value<int?> deliveredAtUtcMs;
  final Value<int?> readAtUtcMs;
  final Value<int?> deletedForEveryoneAtUtcMs;
  final Value<String> deliveryStatus;
  final Value<int> rowid;
  const LocalMessagesCompanion({
    this.clientId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.spaceId = const Value.absent(),
    this.senderId = const Value.absent(),
    this.seq = const Value.absent(),
    this.body = const Value.absent(),
    this.replyToId = const Value.absent(),
    this.replyPreview = const Value.absent(),
    this.createdAtUtcMs = const Value.absent(),
    this.deliveredAtUtcMs = const Value.absent(),
    this.readAtUtcMs = const Value.absent(),
    this.deletedForEveryoneAtUtcMs = const Value.absent(),
    this.deliveryStatus = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalMessagesCompanion.insert({
    required String clientId,
    this.serverId = const Value.absent(),
    required String spaceId,
    required String senderId,
    this.seq = const Value.absent(),
    required String body,
    this.replyToId = const Value.absent(),
    this.replyPreview = const Value.absent(),
    required int createdAtUtcMs,
    this.deliveredAtUtcMs = const Value.absent(),
    this.readAtUtcMs = const Value.absent(),
    this.deletedForEveryoneAtUtcMs = const Value.absent(),
    required String deliveryStatus,
    this.rowid = const Value.absent(),
  }) : clientId = Value(clientId),
       spaceId = Value(spaceId),
       senderId = Value(senderId),
       body = Value(body),
       createdAtUtcMs = Value(createdAtUtcMs),
       deliveryStatus = Value(deliveryStatus);
  static Insertable<LocalMessageRow> custom({
    Expression<String>? clientId,
    Expression<String>? serverId,
    Expression<String>? spaceId,
    Expression<String>? senderId,
    Expression<int>? seq,
    Expression<String>? body,
    Expression<String>? replyToId,
    Expression<String>? replyPreview,
    Expression<int>? createdAtUtcMs,
    Expression<int>? deliveredAtUtcMs,
    Expression<int>? readAtUtcMs,
    Expression<int>? deletedForEveryoneAtUtcMs,
    Expression<String>? deliveryStatus,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (clientId != null) 'client_id': clientId,
      if (serverId != null) 'server_id': serverId,
      if (spaceId != null) 'space_id': spaceId,
      if (senderId != null) 'sender_id': senderId,
      if (seq != null) 'seq': seq,
      if (body != null) 'body': body,
      if (replyToId != null) 'reply_to_id': replyToId,
      if (replyPreview != null) 'reply_preview': replyPreview,
      if (createdAtUtcMs != null) 'created_at_utc_ms': createdAtUtcMs,
      if (deliveredAtUtcMs != null) 'delivered_at_utc_ms': deliveredAtUtcMs,
      if (readAtUtcMs != null) 'read_at_utc_ms': readAtUtcMs,
      if (deletedForEveryoneAtUtcMs != null)
        'deleted_for_everyone_at_utc_ms': deletedForEveryoneAtUtcMs,
      if (deliveryStatus != null) 'delivery_status': deliveryStatus,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalMessagesCompanion copyWith({
    Value<String>? clientId,
    Value<String?>? serverId,
    Value<String>? spaceId,
    Value<String>? senderId,
    Value<int?>? seq,
    Value<String>? body,
    Value<String?>? replyToId,
    Value<String?>? replyPreview,
    Value<int>? createdAtUtcMs,
    Value<int?>? deliveredAtUtcMs,
    Value<int?>? readAtUtcMs,
    Value<int?>? deletedForEveryoneAtUtcMs,
    Value<String>? deliveryStatus,
    Value<int>? rowid,
  }) {
    return LocalMessagesCompanion(
      clientId: clientId ?? this.clientId,
      serverId: serverId ?? this.serverId,
      spaceId: spaceId ?? this.spaceId,
      senderId: senderId ?? this.senderId,
      seq: seq ?? this.seq,
      body: body ?? this.body,
      replyToId: replyToId ?? this.replyToId,
      replyPreview: replyPreview ?? this.replyPreview,
      createdAtUtcMs: createdAtUtcMs ?? this.createdAtUtcMs,
      deliveredAtUtcMs: deliveredAtUtcMs ?? this.deliveredAtUtcMs,
      readAtUtcMs: readAtUtcMs ?? this.readAtUtcMs,
      deletedForEveryoneAtUtcMs:
          deletedForEveryoneAtUtcMs ?? this.deletedForEveryoneAtUtcMs,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (senderId.present) {
      map['sender_id'] = Variable<String>(senderId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (replyToId.present) {
      map['reply_to_id'] = Variable<String>(replyToId.value);
    }
    if (replyPreview.present) {
      map['reply_preview'] = Variable<String>(replyPreview.value);
    }
    if (createdAtUtcMs.present) {
      map['created_at_utc_ms'] = Variable<int>(createdAtUtcMs.value);
    }
    if (deliveredAtUtcMs.present) {
      map['delivered_at_utc_ms'] = Variable<int>(deliveredAtUtcMs.value);
    }
    if (readAtUtcMs.present) {
      map['read_at_utc_ms'] = Variable<int>(readAtUtcMs.value);
    }
    if (deletedForEveryoneAtUtcMs.present) {
      map['deleted_for_everyone_at_utc_ms'] = Variable<int>(
        deletedForEveryoneAtUtcMs.value,
      );
    }
    if (deliveryStatus.present) {
      map['delivery_status'] = Variable<String>(deliveryStatus.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalMessagesCompanion(')
          ..write('clientId: $clientId, ')
          ..write('serverId: $serverId, ')
          ..write('spaceId: $spaceId, ')
          ..write('senderId: $senderId, ')
          ..write('seq: $seq, ')
          ..write('body: $body, ')
          ..write('replyToId: $replyToId, ')
          ..write('replyPreview: $replyPreview, ')
          ..write('createdAtUtcMs: $createdAtUtcMs, ')
          ..write('deliveredAtUtcMs: $deliveredAtUtcMs, ')
          ..write('readAtUtcMs: $readAtUtcMs, ')
          ..write('deletedForEveryoneAtUtcMs: $deletedForEveryoneAtUtcMs, ')
          ..write('deliveryStatus: $deliveryStatus, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCallsTable extends LocalCalls
    with TableInfo<$LocalCallsTable, LocalCallRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCallsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _callIdMeta = const VerificationMeta('callId');
  @override
  late final GeneratedColumn<String> callId = GeneratedColumn<String>(
    'call_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _callTypeMeta = const VerificationMeta(
    'callType',
  );
  @override
  late final GeneratedColumn<String> callType = GeneratedColumn<String>(
    'call_type',
    aliasedName,
    false,
    check: () => callType.isIn(const <String>['voice', 'video']),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isOutgoingMeta = const VerificationMeta(
    'isOutgoing',
  );
  @override
  late final GeneratedColumn<bool> isOutgoing = GeneratedColumn<bool>(
    'is_outgoing',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_outgoing" IN (0, 1))',
    ),
  );
  static const VerificationMeta _outcomeMeta = const VerificationMeta(
    'outcome',
  );
  @override
  late final GeneratedColumn<String> outcome = GeneratedColumn<String>(
    'outcome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtUtcMsMeta = const VerificationMeta(
    'startedAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> startedAtUtcMs = GeneratedColumn<int>(
    'started_at_utc_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _connectedAtUtcMsMeta = const VerificationMeta(
    'connectedAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> connectedAtUtcMs = GeneratedColumn<int>(
    'connected_at_utc_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endedAtUtcMsMeta = const VerificationMeta(
    'endedAtUtcMs',
  );
  @override
  late final GeneratedColumn<int> endedAtUtcMs = GeneratedColumn<int>(
    'ended_at_utc_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bytesUsedMeta = const VerificationMeta(
    'bytesUsed',
  );
  @override
  late final GeneratedColumn<int> bytesUsed = GeneratedColumn<int>(
    'bytes_used',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    callId,
    spaceId,
    callType,
    isOutgoing,
    outcome,
    startedAtUtcMs,
    connectedAtUtcMs,
    endedAtUtcMs,
    bytesUsed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_calls';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCallRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('call_id')) {
      context.handle(
        _callIdMeta,
        callId.isAcceptableOrUnknown(data['call_id']!, _callIdMeta),
      );
    } else if (isInserting) {
      context.missing(_callIdMeta);
    }
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('call_type')) {
      context.handle(
        _callTypeMeta,
        callType.isAcceptableOrUnknown(data['call_type']!, _callTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_callTypeMeta);
    }
    if (data.containsKey('is_outgoing')) {
      context.handle(
        _isOutgoingMeta,
        isOutgoing.isAcceptableOrUnknown(data['is_outgoing']!, _isOutgoingMeta),
      );
    } else if (isInserting) {
      context.missing(_isOutgoingMeta);
    }
    if (data.containsKey('outcome')) {
      context.handle(
        _outcomeMeta,
        outcome.isAcceptableOrUnknown(data['outcome']!, _outcomeMeta),
      );
    } else if (isInserting) {
      context.missing(_outcomeMeta);
    }
    if (data.containsKey('started_at_utc_ms')) {
      context.handle(
        _startedAtUtcMsMeta,
        startedAtUtcMs.isAcceptableOrUnknown(
          data['started_at_utc_ms']!,
          _startedAtUtcMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startedAtUtcMsMeta);
    }
    if (data.containsKey('connected_at_utc_ms')) {
      context.handle(
        _connectedAtUtcMsMeta,
        connectedAtUtcMs.isAcceptableOrUnknown(
          data['connected_at_utc_ms']!,
          _connectedAtUtcMsMeta,
        ),
      );
    }
    if (data.containsKey('ended_at_utc_ms')) {
      context.handle(
        _endedAtUtcMsMeta,
        endedAtUtcMs.isAcceptableOrUnknown(
          data['ended_at_utc_ms']!,
          _endedAtUtcMsMeta,
        ),
      );
    }
    if (data.containsKey('bytes_used')) {
      context.handle(
        _bytesUsedMeta,
        bytesUsed.isAcceptableOrUnknown(data['bytes_used']!, _bytesUsedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {callId};
  @override
  LocalCallRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCallRow(
      callId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}call_id'],
      )!,
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      callType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}call_type'],
      )!,
      isOutgoing: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_outgoing'],
      )!,
      outcome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome'],
      )!,
      startedAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at_utc_ms'],
      )!,
      connectedAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}connected_at_utc_ms'],
      ),
      endedAtUtcMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ended_at_utc_ms'],
      ),
      bytesUsed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_used'],
      )!,
    );
  }

  @override
  $LocalCallsTable createAlias(String alias) {
    return $LocalCallsTable(attachedDatabase, alias);
  }

  @override
  bool get isStrict => true;
}

class LocalCallRow extends DataClass implements Insertable<LocalCallRow> {
  final String callId;
  final String spaceId;
  final String callType;
  final bool isOutgoing;
  final String outcome;
  final int startedAtUtcMs;
  final int? connectedAtUtcMs;
  final int? endedAtUtcMs;
  final int bytesUsed;
  const LocalCallRow({
    required this.callId,
    required this.spaceId,
    required this.callType,
    required this.isOutgoing,
    required this.outcome,
    required this.startedAtUtcMs,
    this.connectedAtUtcMs,
    this.endedAtUtcMs,
    required this.bytesUsed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['call_id'] = Variable<String>(callId);
    map['space_id'] = Variable<String>(spaceId);
    map['call_type'] = Variable<String>(callType);
    map['is_outgoing'] = Variable<bool>(isOutgoing);
    map['outcome'] = Variable<String>(outcome);
    map['started_at_utc_ms'] = Variable<int>(startedAtUtcMs);
    if (!nullToAbsent || connectedAtUtcMs != null) {
      map['connected_at_utc_ms'] = Variable<int>(connectedAtUtcMs);
    }
    if (!nullToAbsent || endedAtUtcMs != null) {
      map['ended_at_utc_ms'] = Variable<int>(endedAtUtcMs);
    }
    map['bytes_used'] = Variable<int>(bytesUsed);
    return map;
  }

  LocalCallsCompanion toCompanion(bool nullToAbsent) {
    return LocalCallsCompanion(
      callId: Value(callId),
      spaceId: Value(spaceId),
      callType: Value(callType),
      isOutgoing: Value(isOutgoing),
      outcome: Value(outcome),
      startedAtUtcMs: Value(startedAtUtcMs),
      connectedAtUtcMs: connectedAtUtcMs == null && nullToAbsent
          ? const Value.absent()
          : Value(connectedAtUtcMs),
      endedAtUtcMs: endedAtUtcMs == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAtUtcMs),
      bytesUsed: Value(bytesUsed),
    );
  }

  factory LocalCallRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCallRow(
      callId: serializer.fromJson<String>(json['callId']),
      spaceId: serializer.fromJson<String>(json['spaceId']),
      callType: serializer.fromJson<String>(json['callType']),
      isOutgoing: serializer.fromJson<bool>(json['isOutgoing']),
      outcome: serializer.fromJson<String>(json['outcome']),
      startedAtUtcMs: serializer.fromJson<int>(json['startedAtUtcMs']),
      connectedAtUtcMs: serializer.fromJson<int?>(json['connectedAtUtcMs']),
      endedAtUtcMs: serializer.fromJson<int?>(json['endedAtUtcMs']),
      bytesUsed: serializer.fromJson<int>(json['bytesUsed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'callId': serializer.toJson<String>(callId),
      'spaceId': serializer.toJson<String>(spaceId),
      'callType': serializer.toJson<String>(callType),
      'isOutgoing': serializer.toJson<bool>(isOutgoing),
      'outcome': serializer.toJson<String>(outcome),
      'startedAtUtcMs': serializer.toJson<int>(startedAtUtcMs),
      'connectedAtUtcMs': serializer.toJson<int?>(connectedAtUtcMs),
      'endedAtUtcMs': serializer.toJson<int?>(endedAtUtcMs),
      'bytesUsed': serializer.toJson<int>(bytesUsed),
    };
  }

  LocalCallRow copyWith({
    String? callId,
    String? spaceId,
    String? callType,
    bool? isOutgoing,
    String? outcome,
    int? startedAtUtcMs,
    Value<int?> connectedAtUtcMs = const Value.absent(),
    Value<int?> endedAtUtcMs = const Value.absent(),
    int? bytesUsed,
  }) => LocalCallRow(
    callId: callId ?? this.callId,
    spaceId: spaceId ?? this.spaceId,
    callType: callType ?? this.callType,
    isOutgoing: isOutgoing ?? this.isOutgoing,
    outcome: outcome ?? this.outcome,
    startedAtUtcMs: startedAtUtcMs ?? this.startedAtUtcMs,
    connectedAtUtcMs: connectedAtUtcMs.present
        ? connectedAtUtcMs.value
        : this.connectedAtUtcMs,
    endedAtUtcMs: endedAtUtcMs.present ? endedAtUtcMs.value : this.endedAtUtcMs,
    bytesUsed: bytesUsed ?? this.bytesUsed,
  );
  LocalCallRow copyWithCompanion(LocalCallsCompanion data) {
    return LocalCallRow(
      callId: data.callId.present ? data.callId.value : this.callId,
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      callType: data.callType.present ? data.callType.value : this.callType,
      isOutgoing: data.isOutgoing.present
          ? data.isOutgoing.value
          : this.isOutgoing,
      outcome: data.outcome.present ? data.outcome.value : this.outcome,
      startedAtUtcMs: data.startedAtUtcMs.present
          ? data.startedAtUtcMs.value
          : this.startedAtUtcMs,
      connectedAtUtcMs: data.connectedAtUtcMs.present
          ? data.connectedAtUtcMs.value
          : this.connectedAtUtcMs,
      endedAtUtcMs: data.endedAtUtcMs.present
          ? data.endedAtUtcMs.value
          : this.endedAtUtcMs,
      bytesUsed: data.bytesUsed.present ? data.bytesUsed.value : this.bytesUsed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCallRow(')
          ..write('callId: $callId, ')
          ..write('spaceId: $spaceId, ')
          ..write('callType: $callType, ')
          ..write('isOutgoing: $isOutgoing, ')
          ..write('outcome: $outcome, ')
          ..write('startedAtUtcMs: $startedAtUtcMs, ')
          ..write('connectedAtUtcMs: $connectedAtUtcMs, ')
          ..write('endedAtUtcMs: $endedAtUtcMs, ')
          ..write('bytesUsed: $bytesUsed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    callId,
    spaceId,
    callType,
    isOutgoing,
    outcome,
    startedAtUtcMs,
    connectedAtUtcMs,
    endedAtUtcMs,
    bytesUsed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCallRow &&
          other.callId == this.callId &&
          other.spaceId == this.spaceId &&
          other.callType == this.callType &&
          other.isOutgoing == this.isOutgoing &&
          other.outcome == this.outcome &&
          other.startedAtUtcMs == this.startedAtUtcMs &&
          other.connectedAtUtcMs == this.connectedAtUtcMs &&
          other.endedAtUtcMs == this.endedAtUtcMs &&
          other.bytesUsed == this.bytesUsed);
}

class LocalCallsCompanion extends UpdateCompanion<LocalCallRow> {
  final Value<String> callId;
  final Value<String> spaceId;
  final Value<String> callType;
  final Value<bool> isOutgoing;
  final Value<String> outcome;
  final Value<int> startedAtUtcMs;
  final Value<int?> connectedAtUtcMs;
  final Value<int?> endedAtUtcMs;
  final Value<int> bytesUsed;
  final Value<int> rowid;
  const LocalCallsCompanion({
    this.callId = const Value.absent(),
    this.spaceId = const Value.absent(),
    this.callType = const Value.absent(),
    this.isOutgoing = const Value.absent(),
    this.outcome = const Value.absent(),
    this.startedAtUtcMs = const Value.absent(),
    this.connectedAtUtcMs = const Value.absent(),
    this.endedAtUtcMs = const Value.absent(),
    this.bytesUsed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCallsCompanion.insert({
    required String callId,
    required String spaceId,
    required String callType,
    required bool isOutgoing,
    required String outcome,
    required int startedAtUtcMs,
    this.connectedAtUtcMs = const Value.absent(),
    this.endedAtUtcMs = const Value.absent(),
    this.bytesUsed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : callId = Value(callId),
       spaceId = Value(spaceId),
       callType = Value(callType),
       isOutgoing = Value(isOutgoing),
       outcome = Value(outcome),
       startedAtUtcMs = Value(startedAtUtcMs);
  static Insertable<LocalCallRow> custom({
    Expression<String>? callId,
    Expression<String>? spaceId,
    Expression<String>? callType,
    Expression<bool>? isOutgoing,
    Expression<String>? outcome,
    Expression<int>? startedAtUtcMs,
    Expression<int>? connectedAtUtcMs,
    Expression<int>? endedAtUtcMs,
    Expression<int>? bytesUsed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (callId != null) 'call_id': callId,
      if (spaceId != null) 'space_id': spaceId,
      if (callType != null) 'call_type': callType,
      if (isOutgoing != null) 'is_outgoing': isOutgoing,
      if (outcome != null) 'outcome': outcome,
      if (startedAtUtcMs != null) 'started_at_utc_ms': startedAtUtcMs,
      if (connectedAtUtcMs != null) 'connected_at_utc_ms': connectedAtUtcMs,
      if (endedAtUtcMs != null) 'ended_at_utc_ms': endedAtUtcMs,
      if (bytesUsed != null) 'bytes_used': bytesUsed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCallsCompanion copyWith({
    Value<String>? callId,
    Value<String>? spaceId,
    Value<String>? callType,
    Value<bool>? isOutgoing,
    Value<String>? outcome,
    Value<int>? startedAtUtcMs,
    Value<int?>? connectedAtUtcMs,
    Value<int?>? endedAtUtcMs,
    Value<int>? bytesUsed,
    Value<int>? rowid,
  }) {
    return LocalCallsCompanion(
      callId: callId ?? this.callId,
      spaceId: spaceId ?? this.spaceId,
      callType: callType ?? this.callType,
      isOutgoing: isOutgoing ?? this.isOutgoing,
      outcome: outcome ?? this.outcome,
      startedAtUtcMs: startedAtUtcMs ?? this.startedAtUtcMs,
      connectedAtUtcMs: connectedAtUtcMs ?? this.connectedAtUtcMs,
      endedAtUtcMs: endedAtUtcMs ?? this.endedAtUtcMs,
      bytesUsed: bytesUsed ?? this.bytesUsed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (callId.present) {
      map['call_id'] = Variable<String>(callId.value);
    }
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (callType.present) {
      map['call_type'] = Variable<String>(callType.value);
    }
    if (isOutgoing.present) {
      map['is_outgoing'] = Variable<bool>(isOutgoing.value);
    }
    if (outcome.present) {
      map['outcome'] = Variable<String>(outcome.value);
    }
    if (startedAtUtcMs.present) {
      map['started_at_utc_ms'] = Variable<int>(startedAtUtcMs.value);
    }
    if (connectedAtUtcMs.present) {
      map['connected_at_utc_ms'] = Variable<int>(connectedAtUtcMs.value);
    }
    if (endedAtUtcMs.present) {
      map['ended_at_utc_ms'] = Variable<int>(endedAtUtcMs.value);
    }
    if (bytesUsed.present) {
      map['bytes_used'] = Variable<int>(bytesUsed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCallsCompanion(')
          ..write('callId: $callId, ')
          ..write('spaceId: $spaceId, ')
          ..write('callType: $callType, ')
          ..write('isOutgoing: $isOutgoing, ')
          ..write('outcome: $outcome, ')
          ..write('startedAtUtcMs: $startedAtUtcMs, ')
          ..write('connectedAtUtcMs: $connectedAtUtcMs, ')
          ..write('endedAtUtcMs: $endedAtUtcMs, ')
          ..write('bytesUsed: $bytesUsed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalMessagesTable localMessages = $LocalMessagesTable(this);
  late final $LocalCallsTable localCalls = $LocalCallsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localMessages,
    localCalls,
  ];
}

typedef $$LocalMessagesTableCreateCompanionBuilder =
    LocalMessagesCompanion Function({
      required String clientId,
      Value<String?> serverId,
      required String spaceId,
      required String senderId,
      Value<int?> seq,
      required String body,
      Value<String?> replyToId,
      Value<String?> replyPreview,
      required int createdAtUtcMs,
      Value<int?> deliveredAtUtcMs,
      Value<int?> readAtUtcMs,
      Value<int?> deletedForEveryoneAtUtcMs,
      required String deliveryStatus,
      Value<int> rowid,
    });
typedef $$LocalMessagesTableUpdateCompanionBuilder =
    LocalMessagesCompanion Function({
      Value<String> clientId,
      Value<String?> serverId,
      Value<String> spaceId,
      Value<String> senderId,
      Value<int?> seq,
      Value<String> body,
      Value<String?> replyToId,
      Value<String?> replyPreview,
      Value<int> createdAtUtcMs,
      Value<int?> deliveredAtUtcMs,
      Value<int?> readAtUtcMs,
      Value<int?> deletedForEveryoneAtUtcMs,
      Value<String> deliveryStatus,
      Value<int> rowid,
    });

class $$LocalMessagesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get senderId => $composableBuilder(
    column: $table.senderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replyToId => $composableBuilder(
    column: $table.replyToId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replyPreview => $composableBuilder(
    column: $table.replyPreview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deliveredAtUtcMs => $composableBuilder(
    column: $table.deliveredAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readAtUtcMs => $composableBuilder(
    column: $table.readAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedForEveryoneAtUtcMs => $composableBuilder(
    column: $table.deletedForEveryoneAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliveryStatus => $composableBuilder(
    column: $table.deliveryStatus,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalMessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get senderId => $composableBuilder(
    column: $table.senderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replyToId => $composableBuilder(
    column: $table.replyToId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replyPreview => $composableBuilder(
    column: $table.replyPreview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deliveredAtUtcMs => $composableBuilder(
    column: $table.deliveredAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readAtUtcMs => $composableBuilder(
    column: $table.readAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedForEveryoneAtUtcMs => $composableBuilder(
    column: $table.deletedForEveryoneAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliveryStatus => $composableBuilder(
    column: $table.deliveryStatus,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalMessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get replyToId =>
      $composableBuilder(column: $table.replyToId, builder: (column) => column);

  GeneratedColumn<String> get replyPreview => $composableBuilder(
    column: $table.replyPreview,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtUtcMs => $composableBuilder(
    column: $table.createdAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deliveredAtUtcMs => $composableBuilder(
    column: $table.deliveredAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get readAtUtcMs => $composableBuilder(
    column: $table.readAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deletedForEveryoneAtUtcMs => $composableBuilder(
    column: $table.deletedForEveryoneAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deliveryStatus => $composableBuilder(
    column: $table.deliveryStatus,
    builder: (column) => column,
  );
}

class $$LocalMessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalMessagesTable,
          LocalMessageRow,
          $$LocalMessagesTableFilterComposer,
          $$LocalMessagesTableOrderingComposer,
          $$LocalMessagesTableAnnotationComposer,
          $$LocalMessagesTableCreateCompanionBuilder,
          $$LocalMessagesTableUpdateCompanionBuilder,
          (
            LocalMessageRow,
            BaseReferences<_$AppDatabase, $LocalMessagesTable, LocalMessageRow>,
          ),
          LocalMessageRow,
          PrefetchHooks Function()
        > {
  $$LocalMessagesTableTableManager(_$AppDatabase db, $LocalMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> clientId = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<String> spaceId = const Value.absent(),
                Value<String> senderId = const Value.absent(),
                Value<int?> seq = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> replyToId = const Value.absent(),
                Value<String?> replyPreview = const Value.absent(),
                Value<int> createdAtUtcMs = const Value.absent(),
                Value<int?> deliveredAtUtcMs = const Value.absent(),
                Value<int?> readAtUtcMs = const Value.absent(),
                Value<int?> deletedForEveryoneAtUtcMs = const Value.absent(),
                Value<String> deliveryStatus = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalMessagesCompanion(
                clientId: clientId,
                serverId: serverId,
                spaceId: spaceId,
                senderId: senderId,
                seq: seq,
                body: body,
                replyToId: replyToId,
                replyPreview: replyPreview,
                createdAtUtcMs: createdAtUtcMs,
                deliveredAtUtcMs: deliveredAtUtcMs,
                readAtUtcMs: readAtUtcMs,
                deletedForEveryoneAtUtcMs: deletedForEveryoneAtUtcMs,
                deliveryStatus: deliveryStatus,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String clientId,
                Value<String?> serverId = const Value.absent(),
                required String spaceId,
                required String senderId,
                Value<int?> seq = const Value.absent(),
                required String body,
                Value<String?> replyToId = const Value.absent(),
                Value<String?> replyPreview = const Value.absent(),
                required int createdAtUtcMs,
                Value<int?> deliveredAtUtcMs = const Value.absent(),
                Value<int?> readAtUtcMs = const Value.absent(),
                Value<int?> deletedForEveryoneAtUtcMs = const Value.absent(),
                required String deliveryStatus,
                Value<int> rowid = const Value.absent(),
              }) => LocalMessagesCompanion.insert(
                clientId: clientId,
                serverId: serverId,
                spaceId: spaceId,
                senderId: senderId,
                seq: seq,
                body: body,
                replyToId: replyToId,
                replyPreview: replyPreview,
                createdAtUtcMs: createdAtUtcMs,
                deliveredAtUtcMs: deliveredAtUtcMs,
                readAtUtcMs: readAtUtcMs,
                deletedForEveryoneAtUtcMs: deletedForEveryoneAtUtcMs,
                deliveryStatus: deliveryStatus,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalMessagesTable,
      LocalMessageRow,
      $$LocalMessagesTableFilterComposer,
      $$LocalMessagesTableOrderingComposer,
      $$LocalMessagesTableAnnotationComposer,
      $$LocalMessagesTableCreateCompanionBuilder,
      $$LocalMessagesTableUpdateCompanionBuilder,
      (
        LocalMessageRow,
        BaseReferences<_$AppDatabase, $LocalMessagesTable, LocalMessageRow>,
      ),
      LocalMessageRow,
      PrefetchHooks Function()
    >;
typedef $$LocalCallsTableCreateCompanionBuilder =
    LocalCallsCompanion Function({
      required String callId,
      required String spaceId,
      required String callType,
      required bool isOutgoing,
      required String outcome,
      required int startedAtUtcMs,
      Value<int?> connectedAtUtcMs,
      Value<int?> endedAtUtcMs,
      Value<int> bytesUsed,
      Value<int> rowid,
    });
typedef $$LocalCallsTableUpdateCompanionBuilder =
    LocalCallsCompanion Function({
      Value<String> callId,
      Value<String> spaceId,
      Value<String> callType,
      Value<bool> isOutgoing,
      Value<String> outcome,
      Value<int> startedAtUtcMs,
      Value<int?> connectedAtUtcMs,
      Value<int?> endedAtUtcMs,
      Value<int> bytesUsed,
      Value<int> rowid,
    });

class $$LocalCallsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCallsTable> {
  $$LocalCallsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get callId => $composableBuilder(
    column: $table.callId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get callType => $composableBuilder(
    column: $table.callType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isOutgoing => $composableBuilder(
    column: $table.isOutgoing,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAtUtcMs => $composableBuilder(
    column: $table.startedAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get connectedAtUtcMs => $composableBuilder(
    column: $table.connectedAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endedAtUtcMs => $composableBuilder(
    column: $table.endedAtUtcMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesUsed => $composableBuilder(
    column: $table.bytesUsed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCallsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCallsTable> {
  $$LocalCallsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get callId => $composableBuilder(
    column: $table.callId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get callType => $composableBuilder(
    column: $table.callType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isOutgoing => $composableBuilder(
    column: $table.isOutgoing,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAtUtcMs => $composableBuilder(
    column: $table.startedAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get connectedAtUtcMs => $composableBuilder(
    column: $table.connectedAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAtUtcMs => $composableBuilder(
    column: $table.endedAtUtcMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesUsed => $composableBuilder(
    column: $table.bytesUsed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCallsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCallsTable> {
  $$LocalCallsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get callId =>
      $composableBuilder(column: $table.callId, builder: (column) => column);

  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<String> get callType =>
      $composableBuilder(column: $table.callType, builder: (column) => column);

  GeneratedColumn<bool> get isOutgoing => $composableBuilder(
    column: $table.isOutgoing,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outcome =>
      $composableBuilder(column: $table.outcome, builder: (column) => column);

  GeneratedColumn<int> get startedAtUtcMs => $composableBuilder(
    column: $table.startedAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get connectedAtUtcMs => $composableBuilder(
    column: $table.connectedAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endedAtUtcMs => $composableBuilder(
    column: $table.endedAtUtcMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bytesUsed =>
      $composableBuilder(column: $table.bytesUsed, builder: (column) => column);
}

class $$LocalCallsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCallsTable,
          LocalCallRow,
          $$LocalCallsTableFilterComposer,
          $$LocalCallsTableOrderingComposer,
          $$LocalCallsTableAnnotationComposer,
          $$LocalCallsTableCreateCompanionBuilder,
          $$LocalCallsTableUpdateCompanionBuilder,
          (
            LocalCallRow,
            BaseReferences<_$AppDatabase, $LocalCallsTable, LocalCallRow>,
          ),
          LocalCallRow,
          PrefetchHooks Function()
        > {
  $$LocalCallsTableTableManager(_$AppDatabase db, $LocalCallsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCallsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCallsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalCallsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> callId = const Value.absent(),
                Value<String> spaceId = const Value.absent(),
                Value<String> callType = const Value.absent(),
                Value<bool> isOutgoing = const Value.absent(),
                Value<String> outcome = const Value.absent(),
                Value<int> startedAtUtcMs = const Value.absent(),
                Value<int?> connectedAtUtcMs = const Value.absent(),
                Value<int?> endedAtUtcMs = const Value.absent(),
                Value<int> bytesUsed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCallsCompanion(
                callId: callId,
                spaceId: spaceId,
                callType: callType,
                isOutgoing: isOutgoing,
                outcome: outcome,
                startedAtUtcMs: startedAtUtcMs,
                connectedAtUtcMs: connectedAtUtcMs,
                endedAtUtcMs: endedAtUtcMs,
                bytesUsed: bytesUsed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String callId,
                required String spaceId,
                required String callType,
                required bool isOutgoing,
                required String outcome,
                required int startedAtUtcMs,
                Value<int?> connectedAtUtcMs = const Value.absent(),
                Value<int?> endedAtUtcMs = const Value.absent(),
                Value<int> bytesUsed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCallsCompanion.insert(
                callId: callId,
                spaceId: spaceId,
                callType: callType,
                isOutgoing: isOutgoing,
                outcome: outcome,
                startedAtUtcMs: startedAtUtcMs,
                connectedAtUtcMs: connectedAtUtcMs,
                endedAtUtcMs: endedAtUtcMs,
                bytesUsed: bytesUsed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCallsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCallsTable,
      LocalCallRow,
      $$LocalCallsTableFilterComposer,
      $$LocalCallsTableOrderingComposer,
      $$LocalCallsTableAnnotationComposer,
      $$LocalCallsTableCreateCompanionBuilder,
      $$LocalCallsTableUpdateCompanionBuilder,
      (
        LocalCallRow,
        BaseReferences<_$AppDatabase, $LocalCallsTable, LocalCallRow>,
      ),
      LocalCallRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalMessagesTableTableManager get localMessages =>
      $$LocalMessagesTableTableManager(_db, _db.localMessages);
  $$LocalCallsTableTableManager get localCalls =>
      $$LocalCallsTableTableManager(_db, _db.localCalls);
}
