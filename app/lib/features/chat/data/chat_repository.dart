import 'dart:async';

import 'package:clock/clock.dart';
import 'package:duolink/core/env.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Events received over the private space Realtime channel.
sealed class ChatRealtimeEvent {
  const ChatRealtimeEvent();
}

final class ChatMessageBroadcast extends ChatRealtimeEvent {
  const ChatMessageBroadcast(this.message);
  final ChatMessage message;
}

final class ChatReceiptBroadcast extends ChatRealtimeEvent {
  const ChatReceiptBroadcast({
    required this.clientIds,
    this.deliveredAtUtc,
    this.readAtUtc,
  });

  final List<String> clientIds;
  final DateTime? deliveredAtUtc;
  final DateTime? readAtUtc;
}

final class ChatDeletedBroadcast extends ChatRealtimeEvent {
  const ChatDeletedBroadcast({
    required this.clientId,
    required this.deletedAtUtc,
  });

  final String clientId;
  final DateTime deletedAtUtc;
}

final class ChatTypingBroadcast extends ChatRealtimeEvent {
  const ChatTypingBroadcast({required this.senderId, required this.isTyping});
  final String senderId;
  final bool isTyping;
}

final class ChatPartnerPresence extends ChatRealtimeEvent {
  const ChatPartnerPresence({required this.isOnline});
  final bool isOnline;
}

final class ChatChannelStatusEvent extends ChatRealtimeEvent {
  const ChatChannelStatusEvent(this.status);
  final ConnectionBannerState status;
}

/// Remote chat transport & synchronization abstraction.
abstract interface class ChatRepository {
  Future<Result<ChatMessage, ChatFailure>> sendMessage(ChatMessage outbox);

  Future<Result<List<ChatMessage>, ChatFailure>> fetchCatchUp({
    required String spaceId,
    required int afterSeq,
  });

  Future<Result<List<ChatMessage>, ChatFailure>> fetchOlder({
    required String spaceId,
    required int beforeSeq,
    int limit = 40,
  });

  Future<Result<void, ChatFailure>> markDelivered({
    required String spaceId,
    required List<String> clientIds,
    required DateTime atUtc,
  });

  Future<Result<void, ChatFailure>> markRead({
    required String spaceId,
    required List<String> clientIds,
    required DateTime atUtc,
  });

  Future<Result<void, ChatFailure>> deleteForEveryone({
    required String spaceId,
    required String clientId,
    required DateTime deletedAtUtc,
  });

  Future<void> sendTyping({
    required String spaceId,
    required String senderId,
    required bool isTyping,
  });

  Stream<ChatRealtimeEvent> subscribeSpace({
    required String spaceId,
    required String currentUserId,
  });

  Future<void> unsubscribeSpace();
}

/// Live Supabase PostgREST + private Realtime Broadcast implementation.
final class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository({
    required this.env,
    required this.logger,
    SupabaseClient? client,
  }) : _explicitClient = client;

  final AppEnv env;
  final AppLogger logger;
  final SupabaseClient? _explicitClient;

  RealtimeChannel? _channel;
  StreamController<ChatRealtimeEvent>? _controller;

  SupabaseClient get _client => _explicitClient ?? Supabase.instance.client;

  ChatMessage _rowToMessage(Map<String, dynamic> row) {
    final delivered = row['delivered_at'] == null
        ? null
        : DateTime.parse(row['delivered_at'] as String).toUtc();
    final read = row['read_at'] == null
        ? null
        : DateTime.parse(row['read_at'] as String).toUtc();
    final deleted = row['deleted_for_everyone_at'] == null
        ? null
        : DateTime.parse(row['deleted_for_everyone_at'] as String).toUtc();
    final replyObj = row['reply_to'] as Map<String, dynamic>?;

    final MessageDeliveryStatus status;
    if (read != null) {
      status = MessageDeliveryStatus.read;
    } else if (delivered != null) {
      status = MessageDeliveryStatus.delivered;
    } else {
      status = MessageDeliveryStatus.sent;
    }

    return ChatMessage(
      clientId: row['client_id'] as String,
      serverId: row['id'] as String?,
      spaceId: row['space_id'] as String,
      senderId: row['sender_id'] as String,
      seq: (row['seq'] as num?)?.toInt(),
      body: row['body'] as String,
      replyToId: row['reply_to_id'] as String?,
      replyPreview: replyObj?['body'] as String?,
      createdAtUtc: DateTime.parse(row['created_at'] as String).toUtc(),
      deliveredAtUtc: delivered,
      readAtUtc: read,
      deletedForEveryoneAtUtc: deleted,
      status: status,
    );
  }

  Map<String, dynamic> _extractBroadcastPayload(Map<String, dynamic> raw) {
    final nested = raw['payload'];
    if (nested is Map) {
      return Map<String, dynamic>.from(nested);
    }
    return raw;
  }

  @override
  Future<Result<ChatMessage, ChatFailure>> sendMessage(
    ChatMessage outbox,
  ) async {
    if (!env.isSupabaseConfigured) {
      return const Err<ChatMessage, ChatFailure>(ChatOfflineQueued());
    }
    try {
      final inserted = await _client
          .from('messages')
          .upsert(
            <String, Object?>{
              'space_id': outbox.spaceId,
              'sender_id': outbox.senderId,
              'client_id': outbox.clientId,
              'body': outbox.body,
              if (outbox.replyToId != null) 'reply_to_id': outbox.replyToId,
            },
            onConflict: 'space_id,client_id',
          )
          .select()
          .single();

      final confirmed = _rowToMessage(inserted);

      // Broadcast notification over private space channel without duplicating DB truth.
      final ch = _channel;
      if (ch != null) {
        unawaited(
          ch.sendBroadcastMessage(
            event: 'message:new',
            payload: <String, dynamic>{
              'id': confirmed.serverId,
              'client_id': confirmed.clientId,
              'space_id': confirmed.spaceId,
              'sender_id': confirmed.senderId,
              'seq': confirmed.seq,
              'body': confirmed.body,
              'reply_to_id': confirmed.replyToId,
              'created_at': confirmed.createdAtUtc.toIso8601String(),
            },
          ),
        );
      }

      logger.info('chat', 'message.sent', <String, Object?>{
        'client_id': confirmed.clientId,
        'seq': confirmed.seq,
      });
      return Ok<ChatMessage, ChatFailure>(confirmed);
    } on PostgrestException catch (e) {
      logger.warn('chat', 'message.send_rejected', <String, Object?>{
        'code': e.code,
      });
      return const Err<ChatMessage, ChatFailure>(ChatSendRejected());
    } on Exception {
      return const Err<ChatMessage, ChatFailure>(ChatOfflineQueued());
    }
  }

  @override
  Future<Result<List<ChatMessage>, ChatFailure>> fetchCatchUp({
    required String spaceId,
    required int afterSeq,
  }) async {
    if (!env.isSupabaseConfigured) {
      return const Ok<List<ChatMessage>, ChatFailure>(<ChatMessage>[]);
    }
    try {
      final rows = await _client
          .from('messages')
          .select()
          .eq('space_id', spaceId)
          .gt('seq', afterSeq)
          .order('seq', ascending: true)
          .limit(200);
      return Ok<List<ChatMessage>, ChatFailure>(
        rows.map(_rowToMessage).toList(growable: false),
      );
    } on Exception {
      return const Err<List<ChatMessage>, ChatFailure>(ChatOfflineQueued());
    }
  }

  @override
  Future<Result<List<ChatMessage>, ChatFailure>> fetchOlder({
    required String spaceId,
    required int beforeSeq,
    int limit = 40,
  }) async {
    if (!env.isSupabaseConfigured) {
      return const Ok<List<ChatMessage>, ChatFailure>(<ChatMessage>[]);
    }
    try {
      final rows = await _client
          .from('messages')
          .select()
          .eq('space_id', spaceId)
          .lt('seq', beforeSeq)
          .order('seq', ascending: false)
          .limit(limit);
      return Ok<List<ChatMessage>, ChatFailure>(
        rows.map(_rowToMessage).toList(growable: false).reversed.toList(),
      );
    } on Exception {
      return const Err<List<ChatMessage>, ChatFailure>(ChatOfflineQueued());
    }
  }

  @override
  Future<Result<void, ChatFailure>> markDelivered({
    required String spaceId,
    required List<String> clientIds,
    required DateTime atUtc,
  }) async {
    if (!env.isSupabaseConfigured || clientIds.isEmpty) {
      return const Ok<void, ChatFailure>(null);
    }
    try {
      final iso = atUtc.toUtc().toIso8601String();
      await _client
          .from('messages')
          .update(<String, Object?>{'delivered_at': iso})
          .eq('space_id', spaceId)
          .inFilter('client_id', clientIds)
          .isFilter('delivered_at', null);

      final ch = _channel;
      if (ch != null) {
        unawaited(
          ch.sendBroadcastMessage(
            event: 'message:receipt',
            payload: <String, dynamic>{
              'client_ids': clientIds,
              'delivered_at': iso,
            },
          ),
        );
      }
      return const Ok<void, ChatFailure>(null);
    } on Exception {
      return const Err<void, ChatFailure>(ChatOfflineQueued());
    }
  }

  @override
  Future<Result<void, ChatFailure>> markRead({
    required String spaceId,
    required List<String> clientIds,
    required DateTime atUtc,
  }) async {
    if (!env.isSupabaseConfigured || clientIds.isEmpty) {
      return const Ok<void, ChatFailure>(null);
    }
    try {
      final iso = atUtc.toUtc().toIso8601String();
      await _client
          .from('messages')
          .update(<String, Object?>{'delivered_at': iso, 'read_at': iso})
          .eq('space_id', spaceId)
          .inFilter('client_id', clientIds)
          .isFilter('read_at', null);

      final ch = _channel;
      if (ch != null) {
        unawaited(
          ch.sendBroadcastMessage(
            event: 'message:receipt',
            payload: <String, dynamic>{
              'client_ids': clientIds,
              'delivered_at': iso,
              'read_at': iso,
            },
          ),
        );
      }
      return const Ok<void, ChatFailure>(null);
    } on Exception {
      return const Err<void, ChatFailure>(ChatOfflineQueued());
    }
  }

  @override
  Future<Result<void, ChatFailure>> deleteForEveryone({
    required String spaceId,
    required String clientId,
    required DateTime deletedAtUtc,
  }) async {
    if (!env.isSupabaseConfigured) {
      return const Err<void, ChatFailure>(ChatOfflineQueued());
    }
    try {
      final iso = deletedAtUtc.toUtc().toIso8601String();
      await _client
          .from('messages')
          .update(<String, Object?>{'deleted_for_everyone_at': iso})
          .eq('space_id', spaceId)
          .eq('client_id', clientId);

      final ch = _channel;
      if (ch != null) {
        unawaited(
          ch.sendBroadcastMessage(
            event: 'message:deleted',
            payload: <String, dynamic>{
              'client_id': clientId,
              'deleted_at': iso,
            },
          ),
        );
      }
      return const Ok<void, ChatFailure>(null);
    } on Exception {
      return const Err<void, ChatFailure>(ChatOfflineQueued());
    }
  }

  @override
  Future<void> sendTyping({
    required String spaceId,
    required String senderId,
    required bool isTyping,
  }) async {
    final ch = _channel;
    if (!env.isSupabaseConfigured || ch == null) return;
    try {
      await ch.sendBroadcastMessage(
        event: 'typing',
        payload: <String, dynamic>{
          'sender_id': senderId,
          'is_typing': isTyping,
        },
      );
    } on Exception {
      // Ephemeral typing indicator failures never surface to the user.
    }
  }

  @override
  Stream<ChatRealtimeEvent> subscribeSpace({
    required String spaceId,
    required String currentUserId,
  }) {
    unawaited(unsubscribeSpace());
    // ignore: close_sinks, Closed explicitly in unsubscribeSpace() and provider ref.onDispose.
    final controller = StreamController<ChatRealtimeEvent>.broadcast();
    _controller = controller;

    if (!env.isSupabaseConfigured) {
      controller.add(
        const ChatChannelStatusEvent(ConnectionBannerState.offline),
      );
      return controller.stream;
    }

    controller.add(
      const ChatChannelStatusEvent(ConnectionBannerState.connecting),
    );

    final channel = _client.channel(
      'space:$spaceId',
      opts: const RealtimeChannelConfig(private: true),
    );

    channel
      ..onBroadcast(
        event: 'message:new',
        callback: (raw) {
          final map = _extractBroadcastPayload(raw);
          if (map['sender_id'] == currentUserId) return;
          if (map['client_id'] is String && map['body'] is String) {
            controller.add(ChatMessageBroadcast(_rowToMessage(map)));
          }
        },
      )
      ..onBroadcast(
        event: 'message:receipt',
        callback: (raw) {
          final map = _extractBroadcastPayload(raw);
          final ids = (map['client_ids'] as List<dynamic>?)
              ?.whereType<String>()
              .toList(growable: false);
          if (ids == null || ids.isEmpty) return;
          controller.add(
            ChatReceiptBroadcast(
              clientIds: ids,
              deliveredAtUtc: map['delivered_at'] is String
                  ? DateTime.parse(map['delivered_at'] as String).toUtc()
                  : null,
              readAtUtc: map['read_at'] is String
                  ? DateTime.parse(map['read_at'] as String).toUtc()
                  : null,
            ),
          );
        },
      )
      ..onBroadcast(
        event: 'message:deleted',
        callback: (raw) {
          final map = _extractBroadcastPayload(raw);
          final clientId = map['client_id'];
          final deletedAt = map['deleted_at'];
          if (clientId is String && deletedAt is String) {
            controller.add(
              ChatDeletedBroadcast(
                clientId: clientId,
                deletedAtUtc: DateTime.parse(deletedAt).toUtc(),
              ),
            );
          }
        },
      )
      ..onBroadcast(
        event: 'typing',
        callback: (raw) {
          final map = _extractBroadcastPayload(raw);
          final senderId = map['sender_id'];
          final isTyping = map['is_typing'];
          if (senderId is String &&
              senderId != currentUserId &&
              isTyping is bool) {
            controller.add(
              ChatTypingBroadcast(senderId: senderId, isTyping: isTyping),
            );
          }
        },
      )
      ..onPresenceSync((_) {
        final states = channel.presenceState();
        final partnerOnline = states.any(
          (s) => s.presences.any(
            (p) =>
                p.payload['user_id'] != null &&
                p.payload['user_id'] != currentUserId,
          ),
        );
        controller.add(ChatPartnerPresence(isOnline: partnerOnline));
      })
      ..subscribe((status, error) {
        if (controller.isClosed) return;
        switch (status) {
          case RealtimeSubscribeStatus.subscribed:
            controller.add(
              const ChatChannelStatusEvent(ConnectionBannerState.connected),
            );
            unawaited(
              channel.track(<String, dynamic>{'user_id': currentUserId}),
            );
          case RealtimeSubscribeStatus.channelError:
          case RealtimeSubscribeStatus.timedOut:
            logger.warn('chat', 'realtime.status', <String, Object?>{
              'status': status.name,
            });
            controller.add(
              const ChatChannelStatusEvent(ConnectionBannerState.reconnecting),
            );
          case RealtimeSubscribeStatus.closed:
            controller.add(
              const ChatChannelStatusEvent(ConnectionBannerState.offline),
            );
        }
      });

    _channel = channel;
    return controller.stream;
  }

  @override
  Future<void> unsubscribeSpace() async {
    final ch = _channel;
    _channel = null;
    if (ch != null) {
      await _client.removeChannel(ch);
    }
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null && !ctrl.isClosed) {
      await ctrl.close();
    }
  }
}

/// Deterministic in-memory chat transport for ChatController & widget tests.
final class FakeChatRepository implements ChatRepository {
  FakeChatRepository({Clock? clock, this.isOnline = true})
    : _clock = clock ?? const Clock();

  final Clock _clock;
  bool isOnline;
  int _nextSeq = 1;
  final Map<String, ChatMessage> _serverMessages = <String, ChatMessage>{};
  final _events = StreamController<ChatRealtimeEvent>.broadcast();
  final List<bool> typingSignals = <bool>[];

  void emitEvent(ChatRealtimeEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  void injectRemotePartnerMessage(ChatMessage msg) {
    final assigned = ChatMessage(
      clientId: msg.clientId,
      serverId: msg.serverId ?? 'srv-${msg.clientId}',
      spaceId: msg.spaceId,
      senderId: msg.senderId,
      seq: msg.seq ?? _nextSeq++,
      body: msg.body,
      replyToId: msg.replyToId,
      replyPreview: msg.replyPreview,
      createdAtUtc: msg.createdAtUtc,
      status: MessageDeliveryStatus.sent,
    );
    _serverMessages[assigned.clientId] = assigned;
    emitEvent(ChatMessageBroadcast(assigned));
  }

  @override
  Future<Result<ChatMessage, ChatFailure>> sendMessage(
    ChatMessage outbox,
  ) async {
    if (!isOnline) {
      return const Err<ChatMessage, ChatFailure>(ChatOfflineQueued());
    }
    final existing = _serverMessages[outbox.clientId];
    if (existing != null) {
      return Ok<ChatMessage, ChatFailure>(existing);
    }
    final confirmed = outbox.copyWith(
      serverId: 'srv-${outbox.clientId}',
      seq: _nextSeq++,
      status: MessageDeliveryStatus.sent,
    );
    _serverMessages[confirmed.clientId] = confirmed;
    return Ok<ChatMessage, ChatFailure>(confirmed);
  }

  @override
  Future<Result<List<ChatMessage>, ChatFailure>> fetchCatchUp({
    required String spaceId,
    required int afterSeq,
  }) async {
    if (!isOnline) {
      return const Err<List<ChatMessage>, ChatFailure>(ChatOfflineQueued());
    }
    final items =
        _serverMessages.values
            .where(
              (m) => m.spaceId == spaceId && (m.seq ?? 0) > afterSeq,
            )
            .toList()
          ..sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
    return Ok<List<ChatMessage>, ChatFailure>(items);
  }

  @override
  Future<Result<List<ChatMessage>, ChatFailure>> fetchOlder({
    required String spaceId,
    required int beforeSeq,
    int limit = 40,
  }) async {
    final items =
        _serverMessages.values
            .where((m) => m.spaceId == spaceId && (m.seq ?? 0) < beforeSeq)
            .toList()
          ..sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
    if (items.length <= limit) {
      return Ok<List<ChatMessage>, ChatFailure>(items);
    }
    return Ok<List<ChatMessage>, ChatFailure>(
      items.sublist(items.length - limit),
    );
  }

  @override
  Future<Result<void, ChatFailure>> markDelivered({
    required String spaceId,
    required List<String> clientIds,
    required DateTime atUtc,
  }) async {
    for (final cid in clientIds) {
      final m = _serverMessages[cid];
      if (m != null) {
        _serverMessages[cid] = m.copyWith(
          deliveredAtUtc: atUtc,
          status: m.readAtUtc != null
              ? MessageDeliveryStatus.read
              : MessageDeliveryStatus.delivered,
        );
      }
    }
    return const Ok<void, ChatFailure>(null);
  }

  @override
  Future<Result<void, ChatFailure>> markRead({
    required String spaceId,
    required List<String> clientIds,
    required DateTime atUtc,
  }) async {
    for (final cid in clientIds) {
      final m = _serverMessages[cid];
      if (m != null) {
        _serverMessages[cid] = m.copyWith(
          deliveredAtUtc: m.deliveredAtUtc ?? atUtc,
          readAtUtc: atUtc,
          status: MessageDeliveryStatus.read,
        );
      }
    }
    return const Ok<void, ChatFailure>(null);
  }

  @override
  Future<Result<void, ChatFailure>> deleteForEveryone({
    required String spaceId,
    required String clientId,
    required DateTime deletedAtUtc,
  }) async {
    final m = _serverMessages[clientId];
    if (m != null) {
      _serverMessages[clientId] = m.copyWith(
        deletedForEveryoneAtUtc: _clock.now().toUtc(),
      );
    }
    return const Ok<void, ChatFailure>(null);
  }

  @override
  Future<void> sendTyping({
    required String spaceId,
    required String senderId,
    required bool isTyping,
  }) async {
    typingSignals.add(isTyping);
  }

  @override
  Stream<ChatRealtimeEvent> subscribeSpace({
    required String spaceId,
    required String currentUserId,
  }) => _events.stream;

  @override
  Future<void> unsubscribeSpace() async {}

  Future<void> dispose() => _events.close();
}
