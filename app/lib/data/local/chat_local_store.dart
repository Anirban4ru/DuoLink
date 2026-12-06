import 'package:drift/drift.dart';
import 'package:duolink/data/local/app_database.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';

/// Transactional Drift data access for local message cache, outbox, and call history.
class ChatLocalStore {
  ChatLocalStore(this._db);

  final AppDatabase _db;

  ChatMessage _mapMessage(LocalMessageRow row) {
    return ChatMessage(
      clientId: row.clientId,
      serverId: row.serverId,
      spaceId: row.spaceId,
      senderId: row.senderId,
      seq: row.seq,
      body: row.body,
      replyToId: row.replyToId,
      replyPreview: row.replyPreview,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtcMs,
        isUtc: true,
      ),
      deliveredAtUtc: row.deliveredAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.deliveredAtUtcMs!,
              isUtc: true,
            ),
      readAtUtc: row.readAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.readAtUtcMs!,
              isUtc: true,
            ),
      deletedForEveryoneAtUtc: row.deletedForEveryoneAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.deletedForEveryoneAtUtcMs!,
              isUtc: true,
            ),
      status: MessageDeliveryStatus.values.firstWhere(
        (s) => s.name == row.deliveryStatus,
        orElse: () => MessageDeliveryStatus.sent,
      ),
    );
  }

  /// Watches recent messages in chronological ascending order for the UI timeline.
  Stream<List<ChatMessage>> watchLatestMessages({
    required String spaceId,
    int limit = 100,
  }) {
    final query = _db.select(_db.localMessages)
      ..where((t) => t.spaceId.equals(spaceId))
      ..orderBy(<OrderingTerm Function(LocalMessages)>[
        (t) => OrderingTerm(
          expression: coalesce<int>(<Expression<int>>[
            t.seq,
            const Constant<int>(9223372036854775807),
          ]),
          mode: OrderingMode.desc,
        ),
        (t) => OrderingTerm.desc(t.createdAtUtcMs),
      ])
      ..limit(limit);

    return query.watch().map((rows) {
      final list = rows.map(_mapMessage).toList(growable: false);
      return list.reversed.toList(growable: false);
    });
  }

  /// Keyset pagination query returning older server-sequenced messages strictly before [beforeSeq].
  Future<List<ChatMessage>> fetchOlderPage({
    required String spaceId,
    required int beforeSeq,
    int limit = 40,
  }) async {
    final query = _db.select(_db.localMessages)
      ..where(
        (t) =>
            t.spaceId.equals(spaceId) &
            t.seq.isNotNull() &
            t.seq.isSmallerThanValue(beforeSeq),
      )
      ..orderBy(<OrderingTerm Function(LocalMessages)>[
        (t) => OrderingTerm.desc(t.seq),
      ])
      ..limit(limit);

    final rows = await query.get();
    return rows.map(_mapMessage).toList(growable: false).reversed.toList();
  }

  /// Highest known server sequence number for catch-up sync after reconnect.
  Future<int> highestServerSeq(String spaceId) async {
    final query = _db.select(_db.localMessages)
      ..where((t) => t.spaceId.equals(spaceId) & t.seq.isNotNull())
      ..orderBy(<OrderingTerm Function(LocalMessages)>[
        (t) => OrderingTerm.desc(t.seq),
      ])
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row?.seq ?? 0;
  }

  /// Inserts an optimistic local outbox row inside a single transaction.
  Future<void> enqueueOutgoing(ChatMessage message) {
    return _db.transaction(() async {
      await _db
          .into(_db.localMessages)
          .insertOnConflictUpdate(
            LocalMessagesCompanion.insert(
              clientId: message.clientId,
              serverId: Value<String?>(message.serverId),
              spaceId: message.spaceId,
              senderId: message.senderId,
              seq: Value<int?>(message.seq),
              body: message.body,
              replyToId: Value<String?>(message.replyToId),
              replyPreview: Value<String?>(message.replyPreview),
              createdAtUtcMs: message.createdAtUtc.millisecondsSinceEpoch,
              deliveredAtUtcMs: Value<int?>(
                message.deliveredAtUtc?.millisecondsSinceEpoch,
              ),
              readAtUtcMs: Value<int?>(
                message.readAtUtc?.millisecondsSinceEpoch,
              ),
              deletedForEveryoneAtUtcMs: Value<int?>(
                message.deletedForEveryoneAtUtc?.millisecondsSinceEpoch,
              ),
              deliveryStatus: message.status.name,
            ),
          );
    });
  }

  /// Upserts server-confirmed or incoming messages idempotently by `clientId`.
  Future<void> upsertServerMessages(List<ChatMessage> messages) async {
    if (messages.isEmpty) return;
    await _db.transaction(() async {
      for (final msg in messages) {
        await _db
            .into(_db.localMessages)
            .insertOnConflictUpdate(
              LocalMessagesCompanion.insert(
                clientId: msg.clientId,
                serverId: Value<String?>(msg.serverId),
                spaceId: msg.spaceId,
                senderId: msg.senderId,
                seq: Value<int?>(msg.seq),
                body: msg.body,
                replyToId: Value<String?>(msg.replyToId),
                replyPreview: Value<String?>(msg.replyPreview),
                createdAtUtcMs: msg.createdAtUtc.millisecondsSinceEpoch,
                deliveredAtUtcMs: Value<int?>(
                  msg.deliveredAtUtc?.millisecondsSinceEpoch,
                ),
                readAtUtcMs: Value<int?>(
                  msg.readAtUtc?.millisecondsSinceEpoch,
                ),
                deletedForEveryoneAtUtcMs: Value<int?>(
                  msg.deletedForEveryoneAtUtc?.millisecondsSinceEpoch,
                ),
                deliveryStatus: msg.status.name,
              ),
            );
      }
    });
  }

  /// Marks an outbox message as failed so the UI shows Retry.
  Future<void> markFailed(String clientId) {
    return _db.transaction(() async {
      await (_db.update(
        _db.localMessages,
      )..where((t) => t.clientId.equals(clientId))).write(
        const LocalMessagesCompanion(
          deliveryStatus: Value<String>('failed'),
        ),
      );
    });
  }

  /// Marks an outbox message as sending again when retrying.
  Future<void> markSending(String clientId) {
    return _db.transaction(() async {
      await (_db.update(
        _db.localMessages,
      )..where((t) => t.clientId.equals(clientId))).write(
        const LocalMessagesCompanion(
          deliveryStatus: Value<String>('sending'),
        ),
      );
    });
  }

  /// Pending/failed outbox entries in creation order.
  Future<List<ChatMessage>> pendingOutbox(String spaceId) async {
    final query = _db.select(_db.localMessages)
      ..where(
        (t) =>
            t.spaceId.equals(spaceId) &
            t.deliveryStatus.isIn(const <String>['sending', 'failed']),
      )
      ..orderBy(<OrderingTerm Function(LocalMessages)>[
        (t) => OrderingTerm.asc(t.createdAtUtcMs),
      ]);
    final rows = await query.get();
    return rows.map(_mapMessage).toList(growable: false);
  }

  Future<void> markDeletedForMe(String clientId) {
    return _db.transaction(() async {
      await (_db.delete(
        _db.localMessages,
      )..where((t) => t.clientId.equals(clientId))).go();
    });
  }

  Future<void> markDeletedForEveryone({
    required String clientId,
    required DateTime deletedAtUtc,
  }) {
    return _db.transaction(() async {
      await (_db.update(
        _db.localMessages,
      )..where((t) => t.clientId.equals(clientId))).write(
        LocalMessagesCompanion(
          deletedForEveryoneAtUtcMs: Value<int?>(
            deletedAtUtc.millisecondsSinceEpoch,
          ),
        ),
      );
    });
  }

  Future<void> pruneOlderThan({
    required String spaceId,
    required DateTime cutoffUtc,
  }) {
    return _db.transaction(() async {
      await (_db.delete(_db.localMessages)..where(
            (t) =>
                t.spaceId.equals(spaceId) &
                t.createdAtUtcMs.isSmallerThanValue(
                  cutoffUtc.millisecondsSinceEpoch,
                ),
          ))
          .go();
    });
  }

  Future<List<ChatMessage>> exportAllMessages(String spaceId) async {
    final query = _db.select(_db.localMessages)
      ..where((t) => t.spaceId.equals(spaceId))
      ..orderBy(<OrderingTerm Function(LocalMessages)>[
        (t) => OrderingTerm.asc(t.createdAtUtcMs),
      ]);
    final rows = await query.get();
    return rows.map(_mapMessage).toList(growable: false);
  }

  Future<void> deleteAllForSpace(String spaceId) {
    return _db.transaction(() async {
      await (_db.delete(
        _db.localMessages,
      )..where((t) => t.spaceId.equals(spaceId))).go();
      await (_db.delete(
        _db.localCalls,
      )..where((t) => t.spaceId.equals(spaceId))).go();
    });
  }

  // Call history helpers
  Future<void> upsertCallRecord({
    required String spaceId,
    required CallHistoryRecord record,
  }) {
    return _db.transaction(() async {
      await _db
          .into(_db.localCalls)
          .insertOnConflictUpdate(
            LocalCallsCompanion.insert(
              callId: record.callId,
              spaceId: spaceId,
              callType: record.callType.name,
              isOutgoing: record.isOutgoing,
              outcome: record.outcome.name,
              startedAtUtcMs: record.startedAtUtc.millisecondsSinceEpoch,
              connectedAtUtcMs: Value<int?>(
                record.connectedAtUtc?.millisecondsSinceEpoch,
              ),
              endedAtUtcMs: Value<int?>(
                record.endedAtUtc?.millisecondsSinceEpoch,
              ),
              bytesUsed: Value<int>(
                record.bytesUsed < 0 ? 0 : record.bytesUsed,
              ),
            ),
          );
    });
  }

  Stream<List<CallHistoryRecord>> watchCallHistory(String spaceId) {
    final query = _db.select(_db.localCalls)
      ..where((t) => t.spaceId.equals(spaceId))
      ..orderBy(<OrderingTerm Function(LocalCalls)>[
        (t) => OrderingTerm.desc(t.startedAtUtcMs),
      ])
      ..limit(100);

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => CallHistoryRecord(
              callId: r.callId,
              callType: CallType.values.firstWhere(
                (c) => c.name == r.callType,
                orElse: () => CallType.voice,
              ),
              isOutgoing: r.isOutgoing,
              outcome: CallLifecycleState.values.firstWhere(
                (s) => s.name == r.outcome,
                orElse: () => CallLifecycleState.ended,
              ),
              startedAtUtc: DateTime.fromMillisecondsSinceEpoch(
                r.startedAtUtcMs,
                isUtc: true,
              ),
              connectedAtUtc: r.connectedAtUtcMs == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(
                      r.connectedAtUtcMs!,
                      isUtc: true,
                    ),
              endedAtUtc: r.endedAtUtcMs == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(
                      r.endedAtUtcMs!,
                      isUtc: true,
                    ),
              bytesUsed: r.bytesUsed,
            ),
          )
          .toList(growable: false),
    );
  }
}
