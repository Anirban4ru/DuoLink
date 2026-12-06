import 'dart:async';

import 'package:duolink/core/providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:duolink/features/chat/application/chat_controller.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';
import 'package:duolink/features/chat/presentation/message_bubble.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Single-conversation home screen: AppBar + message timeline + reply/retry + composer.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({
    super.key,
    this.onStartCall,
    this.onNavigateRoute,
  });

  final Future<void> Function(CallType type)? onStartCall;
  final void Function(String route)? onNavigateRoute;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _composerCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pairing = ref.read(pairingControllerProvider);
      final spaceId = pairing.space?.id;
      final uid = pairing.userId;
      if (spaceId != null && uid != null) {
        unawaited(
          ref
              .read(chatControllerProvider.notifier)
              .bindSpace(spaceId: spaceId, currentUserId: uid),
        );
      }
    });
  }

  @override
  void dispose() {
    _composerCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _navigate(String route) {
    if (widget.onNavigateRoute != null) {
      widget.onNavigateRoute!(route);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(route));
    }
  }

  Future<void> _sendCurrentText() async {
    final text = _composerCtrl.text.trim();
    if (text.isEmpty) return;
    _composerCtrl.clear();
    await ref.read(chatControllerProvider.notifier).sendText(text);
  }

  String _dateHeaderFor(DateTime localTime) {
    final now = ref.read(clockProvider).now().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(localTime.year, localTime.month, localTime.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[localTime.month - 1]} ${localTime.day}, ${localTime.year}';
  }

  Future<void> _showMessageActions(ChatMessage msg, {required bool isMine}) {
    final t = AppTokens.of(context);
    return showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: t.space8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!msg.isDeletedForEveryone) ...<Widget>[
                ListTile(
                  leading: const Icon(LucideIcons.reply),
                  title: const Text('Reply'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    ref
                        .read(chatControllerProvider.notifier)
                        .setReplyingTo(msg);
                  },
                ),
                ListTile(
                  leading: const Icon(LucideIcons.copy),
                  title: const Text('Copy text'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await Clipboard.setData(ClipboardData(text: msg.body));
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Message copied')),
                      );
                    }
                  },
                ),
              ],
              if (isMine && msg.status == MessageDeliveryStatus.failed)
                ListTile(
                  leading: const Icon(LucideIcons.refreshCw),
                  title: const Text('Retry send'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    unawaited(
                      ref
                          .read(chatControllerProvider.notifier)
                          .retryFailedMessage(msg),
                    );
                  },
                ),
              ListTile(
                leading: const Icon(LucideIcons.trash2),
                title: const Text('Delete for me'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  unawaited(
                    ref.read(chatControllerProvider.notifier).deleteForMe(msg),
                  );
                },
              ),
              if (isMine && !msg.isDeletedForEveryone)
                ListTile(
                  leading: const Icon(LucideIcons.trash2),
                  title: const Text('Delete for everyone'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    unawaited(
                      ref
                          .read(chatControllerProvider.notifier)
                          .deleteForEveryone(msg),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    final pairing = ref.watch(pairingControllerProvider);
    final chat = ref.watch(chatControllerProvider);
    final partner = pairing.partner;
    final hasPartner = partner != null;

    final subtitle = switch ((
      hasPartner,
      chat.isPartnerTyping,
      chat.isPartnerOnline,
    )) {
      (false, _, _) => 'Waiting for partner',
      (true, true, _) => 'Typing…',
      (true, false, true) => 'Online',
      (true, false, false) => 'Private space',
    };

    final messages = chat.timeline;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: MediaQuery.textScalerOf(context).scale(1) > 1.3
            ? 84
            : null,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              partner?.displayName ?? pairing.space?.name ?? 'DuoLink',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium,
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: c.textSecondary),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Voice call',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: hasPartner && widget.onStartCall != null
                ? () => unawaited(widget.onStartCall!(CallType.voice))
                : null,
            icon: const Icon(LucideIcons.phone),
          ),
          IconButton(
            tooltip: 'Video call',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: hasPartner && widget.onStartCall != null
                ? () => unawaited(widget.onStartCall!(CallType.video))
                : null,
            icon: const Icon(LucideIcons.video),
          ),
          PopupMenuButton<String>(
            tooltip: 'Conversation menu',
            icon: const Icon(LucideIcons.ellipsisVertical),
            onSelected: _navigate,
            itemBuilder: (ctx) => <PopupMenuEntry<String>>[
              if (!hasPartner)
                const PopupMenuItem<String>(
                  value: '/invite',
                  child: Text('Invite partner'),
                ),
              const PopupMenuItem<String>(
                value: '/calls/history',
                child: Text('Call history'),
              ),
              const PopupMenuItem<String>(
                value: '/diagnostics',
                child: Text('Call diagnostics'),
              ),
              const PopupMenuItem<String>(
                value: '/settings',
                child: Text('Settings & privacy'),
              ),
              if (kDebugMode)
                const PopupMenuItem<String>(
                  value: '/debug/gallery',
                  child: Text('Debug design gallery'),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (!hasPartner)
            DuoBanner(
              message: 'Partner has not joined yet.',
              tone: DuoBannerTone.info,
              actionLabel: 'Invite',
              onAction: () => _navigate('/invite'),
            ),
          if (chat.connection == ConnectionBannerState.offline)
            const DuoBanner(
              message:
                  'Offline. Messages stay queued and will send when connected.',
              tone: DuoBannerTone.warn,
              isLiveAnnouncement: true,
            )
          else if (chat.connection == ConnectionBannerState.reconnecting)
            const DuoBanner(
              message: 'Reconnecting…',
              tone: DuoBannerTone.info,
              isLiveAnnouncement: true,
            ),
          Expanded(
            child: messages.isEmpty
                ? DuoStateView.empty(
                    title: 'No messages yet',
                    description: hasPartner
                        ? 'Send a quiet note to ${partner.displayName}.'
                        : 'Messages you draft before your partner joins will sync when connected.',
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space16,
                      vertical: t.space12,
                    ),
                    itemCount: messages.length + (chat.hasMoreOlder ? 1 : 0),
                    itemBuilder: (ctx, idx) {
                      if (chat.hasMoreOlder && idx == 0) {
                        return Center(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: t.space12),
                            child: TextButton(
                              onPressed: chat.isLoadingOlder
                                  ? null
                                  : () => unawaited(
                                      ref
                                          .read(
                                            chatControllerProvider.notifier,
                                          )
                                          .loadOlderMessages(),
                                    ),
                              child: Text(
                                chat.isLoadingOlder
                                    ? 'Loading older messages…'
                                    : 'Load older messages',
                              ),
                            ),
                          ),
                        );
                      }

                      final msgIdx = chat.hasMoreOlder ? idx - 1 : idx;
                      final msg = messages[msgIdx];
                      final prev = msgIdx > 0 ? messages[msgIdx - 1] : null;
                      final localTime = msg.createdAtUtc.toLocal();
                      final prevLocal = prev?.createdAtUtc.toLocal();
                      final showDate =
                          prevLocal == null ||
                          prevLocal.year != localTime.year ||
                          prevLocal.month != localTime.month ||
                          prevLocal.day != localTime.day;

                      final isMine = msg.senderId == chat.currentUserId;
                      final grouped =
                          !showDate &&
                          prev != null &&
                          prev.senderId == msg.senderId &&
                          localTime.difference(prevLocal).inMinutes < 4;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (showDate)
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: t.space12,
                              ),
                              child: Center(
                                child: Text(
                                  _dateHeaderFor(localTime),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          MessageBubble(
                            message: msg,
                            isMine: isMine,
                            isGroupedWithPrevious: grouped,
                            onLongPress: () => unawaited(
                              _showMessageActions(msg, isMine: isMine),
                            ),
                            onRetryTap:
                                isMine &&
                                    msg.status == MessageDeliveryStatus.failed
                                ? () => unawaited(
                                    ref
                                        .read(chatControllerProvider.notifier)
                                        .retryFailedMessage(msg),
                                  )
                                : null,
                          ),
                        ],
                      );
                    },
                  ),
          ),
          if (chat.replyingTo != null)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: t.space16,
                vertical: t.space8,
              ),
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                border: Border(top: BorderSide(color: c.hairline)),
              ),
              child: Row(
                children: <Widget>[
                  Icon(LucideIcons.reply, size: 16, color: c.accentPrimary),
                  SizedBox(width: t.space8),
                  Expanded(
                    child: Text(
                      chat.replyingTo!.body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cancel reply',
                    constraints: BoxConstraints(
                      minWidth: t.minTapTarget,
                      minHeight: t.minTapTarget,
                    ),
                    onPressed: () => ref
                        .read(chatControllerProvider.notifier)
                        .setReplyingTo(null),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: t.space12,
                vertical: t.space8,
              ),
              decoration: BoxDecoration(
                color: c.surfaceRaised,
                border: Border(top: BorderSide(color: c.hairline)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _composerCtrl,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: ref
                          .read(chatControllerProvider.notifier)
                          .onComposerTextChanged,
                      decoration: const InputDecoration(
                        hintText: 'Message',
                      ),
                    ),
                  ),
                  SizedBox(width: t.space8),
                  SizedBox(
                    width: t.minTapTarget,
                    height: t.minTapTarget,
                    child: IconButton.filled(
                      tooltip: 'Send message',
                      onPressed: () => unawaited(_sendCurrentText()),
                      icon: const Icon(LucideIcons.sendHorizontal),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
