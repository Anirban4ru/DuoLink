import 'package:duolink/data/local/app_database.dart';
import 'package:duolink/data/local/chat_local_store.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ChatLocalStore store;

  setUp(() {
    db = AppDatabase.memory();
    store = ChatLocalStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  ChatMessage makeMsg(
    String id, {
    int? seq,
    MessageDeliveryStatus status = MessageDeliveryStatus.sent,
    int minuteOffset = 0,
    String? body,
  }) {
    final t = DateTime.utc(2026, 12, 6, 10, minuteOffset);
    return ChatMessage(
      clientId: id,
      serverId: seq == null ? null : 'srv-$id',
      spaceId: 'space-1',
      senderId: 'user-a',
      seq: seq,
      body: body ?? 'message $id',
      createdAtUtc: t,
      status: status,
    );
  }

  test(
    'outbox enqueue, markFailed, retry markSending, and server dedupe upsert',
    () async {
      final m1 = makeMsg('c1', status: MessageDeliveryStatus.sending);
      await store.enqueueOutgoing(m1);

      var pending = await store.pendingOutbox('space-1');
      expect(pending.map((m) => m.clientId), <String>['c1']);

      await store.markFailed('c1');
      pending = await store.pendingOutbox('space-1');
      expect(pending.single.status, MessageDeliveryStatus.failed);

      await store.markSending('c1');
      pending = await store.pendingOutbox('space-1');
      expect(pending.single.status, MessageDeliveryStatus.sending);

      // Server acks the same clientId with seq=1 and status=sent (idempotent upsert).
      await store.upsertServerMessages(<ChatMessage>[
        makeMsg('c1', seq: 1),
      ]);

      pending = await store.pendingOutbox('space-1');
      expect(pending, isEmpty);
      expect(await store.highestServerSeq('space-1'), 1);

      final latest = await store.watchLatestMessages(spaceId: 'space-1').first;
      expect(latest.length, 1);
      expect(latest.single.seq, 1);
      expect(latest.single.status, MessageDeliveryStatus.sent);
    },
  );

  test(
    'keyset pagination returns older messages strictly before cursor',
    () async {
      final msgs = List<ChatMessage>.generate(
        10,
        (i) => makeMsg('c$i', seq: i + 1, minuteOffset: i),
      );
      await store.upsertServerMessages(msgs);

      final page = await store.fetchOlderPage(
        spaceId: 'space-1',
        beforeSeq: 6,
        limit: 3,
      );
      expect(page.map((m) => m.seq), <int?>[3, 4, 5]);
    },
  );

  test(
    'delete for everyone updates timestamp; delete for me removes row',
    () async {
      await store.upsertServerMessages(<ChatMessage>[
        makeMsg('c1', seq: 1),
        makeMsg('c2', seq: 2),
      ]);
      await store.markDeletedForEveryone(
        clientId: 'c1',
        deletedAtUtc: DateTime.utc(2026, 12, 6, 11),
      );
      await store.markDeletedForMe('c2');

      final rows = await store.exportAllMessages('space-1');
      expect(rows.length, 1);
      expect(rows.single.clientId, 'c1');
      expect(rows.single.isDeletedForEveryone, isTrue);
    },
  );

  test('retention prune removes messages strictly before cutoff', () async {
    await store.upsertServerMessages(<ChatMessage>[
      makeMsg('old', seq: 1),
      makeMsg('new', seq: 2, minuteOffset: 30),
    ]);

    await store.pruneOlderThan(
      spaceId: 'space-1',
      cutoffUtc: DateTime.utc(2026, 12, 6, 10, 15),
    );

    final rows = await store.exportAllMessages('space-1');
    expect(rows.map((m) => m.clientId), <String>['new']);
  });

  test('STRICT CHECK constraint rejects empty message body', () async {
    expect(
      () => store.enqueueOutgoing(makeMsg('bad', body: '')),
      throwsA(anything),
    );
  });

  test('call history stores and streams non-negative bytes records', () async {
    await store.upsertCallRecord(
      spaceId: 'space-1',
      record: CallHistoryRecord(
        callId: 'call-1',
        callType: CallType.video,
        isOutgoing: true,
        outcome: CallLifecycleState.ended,
        startedAtUtc: DateTime.utc(2026, 12, 6, 10),
        connectedAtUtc: DateTime.utc(2026, 12, 6, 10, 0, 5),
        endedAtUtc: DateTime.utc(2026, 12, 6, 10, 2, 5),
        bytesUsed: 123456,
      ),
    );

    final history = await store.watchCallHistory('space-1').first;
    expect(history.length, 1);
    expect(history.single.bytesUsed, 123456);
    expect(history.single.duration, const Duration(minutes: 2));
  });
}
