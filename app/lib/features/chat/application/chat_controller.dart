import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/data/platform/connectivity_monitor.dart';
import 'package:duolink/features/chat/data/chat_repository.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

@immutable
final class ChatState {
  const ChatState({
    this.spaceId,
    this.currentUserId,
    this.messages = const <ChatMessage>[],
    this.olderMessages = const <ChatMessage>[],
    this.replyingTo,
    this.connection = ConnectionBannerState.connecting,
    this.isPartnerOnline = false,
    this.isPartnerTyping = false,
    this.hasMoreOlder = true,
    this.isLoadingOlder = false,
    this.errorMessage,
  });

  final String? spaceId;
  final String? currentUserId;
  final List<ChatMessage> messages;
  final List<ChatMessage> olderMessages;
  final ChatMessage? replyingTo;
  final ConnectionBannerState connection;
  final bool isPartnerOnline;
  final bool isPartnerTyping;
  final bool hasMoreOlder;
  final bool isLoadingOlder;
  final String? errorMessage;

  /// Combined chronological message list deduplicating paginated older rows vs live window.
  List<ChatMessage> get timeline {
    if (olderMessages.isEmpty) return messages;
    final seen = <String>{for (final m in messages) m.clientId};
    final prefix = olderMessages
        .where((m) => !seen.contains(m.clientId))
        .toList(growable: false);
    return <ChatMessage>[...prefix, ...messages];
  }

  ChatState copyWith({
    String? spaceId,
    String? currentUserId,
    List<ChatMessage>? messages,
    List<ChatMessage>? olderMessages,
    ChatMessage? replyingTo,
    bool clearReplyingTo = false,
    ConnectionBannerState? connection,
    bool? isPartnerOnline,
    bool? isPartnerTyping,
    bool? hasMoreOlder,
    bool? isLoadingOlder,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatState(
      spaceId: spaceId ?? this.spaceId,
      currentUserId: currentUserId ?? this.currentUserId,
      messages: messages ?? this.messages,
      olderMessages: olderMessages ?? this.olderMessages,
      replyingTo: clearReplyingTo ? null : (replyingTo ?? this.replyingTo),
      connection: connection ?? this.connection,
      isPartnerOnline: isPartnerOnline ?? this.isPartnerOnline,
      isPartnerTyping: isPartnerTyping ?? this.isPartnerTyping,
      hasMoreOlder: hasMoreOlder ?? this.hasMoreOlder,
      isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final repo = SupabaseChatRepository(
    env: ref.watch(appEnvProvider),
    logger: ref.watch(appLoggerProvider),
  );
  ref.onDispose(() {
    unawaited(repo.unsubscribeSpace());
  });
  return repo;
});

final chatControllerProvider = NotifierProvider<ChatController, ChatState>(
  ChatController.new,
);

/// Coordinates local Drift outbox, realtime sync, catch-up pagination, and receipts.
class ChatController extends Notifier<ChatState> {
  static const Uuid _uuid = Uuid();

  StreamSubscription<List<ChatMessage>>? _localSub;
  StreamSubscription<ChatRealtimeEvent>? _realtimeSub;
  StreamSubscription<NetworkReachability>? _reachabilitySub;
  Timer? _typingIdleTimer;
  Timer? _partnerTypingClearTimer;
  bool _sendingTypingState = false;

  @override
  ChatState build() {
    ref.onDispose(() {
      unawaited(_localSub?.cancel());
      unawaited(_realtimeSub?.cancel());
      unawaited(_reachabilitySub?.cancel());
      _typingIdleTimer?.cancel();
      _partnerTypingClearTimer?.cancel();
    });
    return const ChatState();
  }

  Future<void> bindSpace({
    required String spaceId,
    required String currentUserId,
  }) async {
    if (state.spaceId == spaceId && state.currentUserId == currentUserId) {
      return;
    }

    await _localSub?.cancel();
    await _realtimeSub?.cancel();
    await _reachabilitySub?.cancel();

    state = ChatState(
      spaceId: spaceId,
      currentUserId: currentUserId,
    );

    final local = ref.read(chatLocalStoreProvider);
    final repo = ref.read(chatRepositoryProvider);
    final reachability = await ref.read(connectivityMonitorProvider).current();

    if (reachability == NetworkReachability.offline) {
      state = state.copyWith(connection: ConnectionBannerState.offline);
    }

    _localSub = local.watchLatestMessages(spaceId: spaceId).listen((rows) {
      state = state.copyWith(messages: rows);
      unawaited(_acknowledgeIncoming(rows));
    });

    _reachabilitySub = ref.read(connectivityMonitorProvider).watch().listen((
      net,
    ) {
      if (net == NetworkReachability.offline) {
        state = state.copyWith(connection: ConnectionBannerState.offline);
      } else {
        state = state.copyWith(connection: ConnectionBannerState.reconnecting);
        unawaited(_syncAfterReconnect());
      }
    });

    _realtimeSub = repo
        .subscribeSpace(spaceId: spaceId, currentUserId: currentUserId)
        .listen(_handleRealtimeEvent);

    await _syncAfterReconnect();
  }

  Future<void> _handleRealtimeEvent(ChatRealtimeEvent event) async {
    final spaceId = state.spaceId;
    if (spaceId == null) return;
    final local = ref.read(chatLocalStoreProvider);

    switch (event) {
      case ChatMessageBroadcast(:final message):
        await local.upsertServerMessages(<ChatMessage>[message]);
        unawaited(_acknowledgeIncoming(<ChatMessage>[message]));
      case ChatReceiptBroadcast(
        :final clientIds,
        :final deliveredAtUtc,
        :final readAtUtc,
      ):
        final current = state.messages
            .where((m) => clientIds.contains(m.clientId))
            .map(
              (m) => m.copyWith(
                deliveredAtUtc: deliveredAtUtc ?? m.deliveredAtUtc,
                readAtUtc: readAtUtc ?? m.readAtUtc,
                status: (readAtUtc != null || m.readAtUtc != null)
                    ? MessageDeliveryStatus.read
                    : MessageDeliveryStatus.delivered,
              ),
            )
            .toList(growable: false);
        await local.upsertServerMessages(current);
      case ChatDeletedBroadcast(:final clientId, :final deletedAtUtc):
        await local.markDeletedForEveryone(
          clientId: clientId,
          deletedAtUtc: deletedAtUtc,
        );
      case ChatTypingBroadcast(:final isTyping):
        _partnerTypingClearTimer?.cancel();
        state = state.copyWith(isPartnerTyping: isTyping);
        if (isTyping) {
          _partnerTypingClearTimer = Timer(
            const Duration(seconds: 4),
            () => state = state.copyWith(isPartnerTyping: false),
          );
        }
      case ChatPartnerPresence(:final isOnline):
        state = state.copyWith(isPartnerOnline: isOnline);
      case ChatChannelStatusEvent(:final status):
        state = state.copyWith(connection: status);
        if (status == ConnectionBannerState.connected) {
          await _syncAfterReconnect();
        }
    }
  }

  Future<void> _syncAfterReconnect() async {
    final spaceId = state.spaceId;
    if (spaceId == null) return;
    await _flushOutbox(spaceId);
    final local = ref.read(chatLocalStoreProvider);
    final repo = ref.read(chatRepositoryProvider);
    final lastSeq = await local.highestServerSeq(spaceId);
    final catchUp = await repo.fetchCatchUp(
      spaceId: spaceId,
      afterSeq: lastSeq,
    );
    switch (catchUp) {
      case Ok(:final value):
        await local.upsertServerMessages(value);
        state = state.copyWith(
          connection: ConnectionBannerState.connected,
          clearError: true,
        );
      case Err():
        state = state.copyWith(connection: ConnectionBannerState.offline);
    }
  }

  Future<void> _flushOutbox(String spaceId) async {
    final local = ref.read(chatLocalStoreProvider);
    final repo = ref.read(chatRepositoryProvider);
    final pending = await local.pendingOutbox(spaceId);
    for (final msg in pending) {
      final res = await repo.sendMessage(msg);
      switch (res) {
        case Ok(:final value):
          await local.upsertServerMessages(<ChatMessage>[value]);
        case Err():
          await local.markFailed(msg.clientId);
      }
    }
  }

  Future<void> _acknowledgeIncoming(List<ChatMessage> rows) async {
    final spaceId = state.spaceId;
    final uid = state.currentUserId;
    if (spaceId == null || uid == null) return;

    final repo = ref.read(chatRepositoryProvider);
    final now = ref.read(clockProvider).now().toUtc();
    final readReceipts = ref.read(appSettingsProvider).readReceiptsEnabled;

    final toDeliver = rows
        .where(
          (m) => m.senderId != uid && m.seq != null && m.deliveredAtUtc == null,
        )
        .map((m) => m.clientId)
        .toList(growable: false);

    if (toDeliver.isNotEmpty) {
      await repo.markDelivered(
        spaceId: spaceId,
        clientIds: toDeliver,
        atUtc: now,
      );
    }

    if (readReceipts) {
      final toRead = rows
          .where(
            (m) => m.senderId != uid && m.seq != null && m.readAtUtc == null,
          )
          .map((m) => m.clientId)
          .toList(growable: false);
      if (toRead.isNotEmpty) {
        await repo.markRead(
          spaceId: spaceId,
          clientIds: toRead,
          atUtc: now,
        );
      }
    }
  }

  Future<void> sendText(String rawText) async {
    final spaceId = state.spaceId;
    final uid = state.currentUserId;
    final trimmed = rawText.trim();
    if (spaceId == null || uid == null || trimmed.isEmpty) return;

    _stopTypingSignal();
    final now = ref.read(clockProvider).now().toUtc();
    final reply = state.replyingTo;
    final outbox = ChatMessage(
      clientId: _uuid.v4(),
      spaceId: spaceId,
      senderId: uid,
      body: trimmed,
      replyToId: reply?.serverId,
      replyPreview: reply?.body,
      createdAtUtc: now,
      status: MessageDeliveryStatus.sending,
    );

    state = state.copyWith(clearReplyingTo: true, clearError: true);
    final local = ref.read(chatLocalStoreProvider);
    await local.enqueueOutgoing(outbox);

    final repo = ref.read(chatRepositoryProvider);
    final res = await repo.sendMessage(outbox);
    switch (res) {
      case Ok(:final value):
        await local.upsertServerMessages(<ChatMessage>[value]);
      case Err():
        await local.markFailed(outbox.clientId);
    }
  }

  Future<void> retryFailedMessage(ChatMessage msg) async {
    final local = ref.read(chatLocalStoreProvider);
    final repo = ref.read(chatRepositoryProvider);
    await local.markSending(msg.clientId);
    final res = await repo.sendMessage(
      msg.copyWith(status: MessageDeliveryStatus.sending),
    );
    switch (res) {
      case Ok(:final value):
        await local.upsertServerMessages(<ChatMessage>[value]);
      case Err():
        await local.markFailed(msg.clientId);
    }
  }

  Future<void> deleteForMe(ChatMessage msg) async {
    await ref.read(chatLocalStoreProvider).markDeletedForMe(msg.clientId);
  }

  Future<void> deleteForEveryone(ChatMessage msg) async {
    final spaceId = state.spaceId;
    if (spaceId == null) return;
    final now = ref.read(clockProvider).now().toUtc();
    await ref
        .read(chatLocalStoreProvider)
        .markDeletedForEveryone(
          clientId: msg.clientId,
          deletedAtUtc: now,
        );
    await ref
        .read(chatRepositoryProvider)
        .deleteForEveryone(
          spaceId: spaceId,
          clientId: msg.clientId,
          deletedAtUtc: now,
        );
  }

  Future<void> loadOlderMessages() async {
    final spaceId = state.spaceId;
    if (spaceId == null || state.isLoadingOlder || !state.hasMoreOlder) return;

    final all = state.timeline;
    final firstSeq = all.where((m) => m.seq != null).firstOrNull?.seq;
    if (firstSeq == null || firstSeq <= 1) {
      state = state.copyWith(hasMoreOlder: false);
      return;
    }

    state = state.copyWith(isLoadingOlder: true);
    final local = ref.read(chatLocalStoreProvider);
    var older = await local.fetchOlderPage(
      spaceId: spaceId,
      beforeSeq: firstSeq,
    );
    if (older.isEmpty) {
      final remote = await ref
          .read(chatRepositoryProvider)
          .fetchOlder(
            spaceId: spaceId,
            beforeSeq: firstSeq,
          );
      if (remote case Ok(:final value)) {
        older = value;
        await local.upsertServerMessages(value);
      }
    }

    state = state.copyWith(
      olderMessages: <ChatMessage>[...older, ...state.olderMessages],
      isLoadingOlder: false,
      hasMoreOlder: older.isNotEmpty,
    );
  }

  void setReplyingTo(ChatMessage? msg) {
    state = state.copyWith(
      replyingTo: msg,
      clearReplyingTo: msg == null,
    );
  }

  void onComposerTextChanged(String text) {
    final spaceId = state.spaceId;
    final uid = state.currentUserId;
    final allowTyping = ref.read(appSettingsProvider).typingIndicatorsEnabled;
    if (spaceId == null || uid == null || !allowTyping) return;

    if (text.trim().isEmpty) {
      _stopTypingSignal();
      return;
    }

    if (!_sendingTypingState) {
      _sendingTypingState = true;
      unawaited(
        ref
            .read(chatRepositoryProvider)
            .sendTyping(
              spaceId: spaceId,
              senderId: uid,
              isTyping: true,
            ),
      );
    }

    _typingIdleTimer?.cancel();
    _typingIdleTimer = Timer(const Duration(seconds: 2), _stopTypingSignal);
  }

  void _stopTypingSignal() {
    _typingIdleTimer?.cancel();
    if (!_sendingTypingState) return;
    _sendingTypingState = false;
    final spaceId = state.spaceId;
    final uid = state.currentUserId;
    if (spaceId == null || uid == null) return;
    unawaited(
      ref
          .read(chatRepositoryProvider)
          .sendTyping(
            spaceId: spaceId,
            senderId: uid,
            isTyping: false,
          ),
    );
  }
}
