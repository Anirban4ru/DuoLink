import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Displays local 1:1 call history rows (voice/video, outcome, duration, bytes used).
class CallHistoryScreen extends ConsumerWidget {
  const CallHistoryScreen({
    super.key,
    this.onCallBack,
  });

  final Future<void> Function(CallType type)? onCallBack;

  String _formatDuration(Duration d) {
    if (d == Duration.zero) return 'No connection';
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return m > 0 ? '${m}m ${s}s' : '${s}s';
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final spaceId = ref.watch(pairingControllerProvider).space?.id;
    final store = ref.watch(chatLocalStoreProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Call History')),
      body: spaceId == null
          ? const DuoStateView.empty(
              icon: LucideIcons.phone,
              title: 'No space active',
              description:
                  'Pair with your partner to make voice and video calls.',
            )
          : StreamBuilder<List<CallHistoryRecord>>(
              stream: store.watchCallHistory(spaceId),
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <CallHistoryRecord>[];
                if (items.isEmpty) {
                  return const DuoStateView.empty(
                    icon: LucideIcons.phone,
                    title: 'No calls yet',
                    description:
                        'Voice and video calls between you and your partner appear here.',
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.all(t.space16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => Divider(color: c.hairline),
                  itemBuilder: (ctx, idx) {
                    final item = items[idx];
                    final missed =
                        item.outcome == CallLifecycleState.noAnswer ||
                        item.outcome == CallLifecycleState.declined ||
                        item.outcome == CallLifecycleState.busy ||
                        item.outcome == CallLifecycleState.failed;

                    final icon = switch ((item.isOutgoing, missed)) {
                      (true, _) => LucideIcons.phoneOutgoing,
                      (false, true) => LucideIcons.phoneMissed,
                      (false, false) => LucideIcons.phoneIncoming,
                    };

                    final local = item.startedAtUtc.toLocal();
                    final ts =
                        '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
                        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        icon,
                        color: missed ? c.statusDanger : c.accentPrimary,
                      ),
                      title: Text(
                        '${item.callType == CallType.video ? "Video" : "Voice"} call · ${item.outcome.name}',
                      ),
                      subtitle: Text(
                        '$ts · ${_formatDuration(item.duration)} · ${_formatBytes(item.bytesUsed)}',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: c.textSecondary,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Call back',
                        constraints: BoxConstraints(
                          minWidth: t.minTapTarget,
                          minHeight: t.minTapTarget,
                        ),
                        onPressed: onCallBack != null
                            ? () => unawaited(onCallBack!(item.callType))
                            : null,
                        icon: Icon(
                          item.callType == CallType.video
                              ? LucideIcons.video
                              : LucideIcons.phone,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
