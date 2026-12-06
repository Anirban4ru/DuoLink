import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Calm asymmetrical message bubble with grouped corners, reply quote, and status ticks.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.isMine,
    required this.isGroupedWithPrevious,
    required this.onLongPress,
    super.key,
    this.onRetryTap,
  });

  final ChatMessage message;
  final bool isMine;
  final bool isGroupedWithPrevious;
  final VoidCallback onLongPress;
  final VoidCallback? onRetryTap;

  String _formatClock(DateTime dtUtc) {
    final local = dtUtc.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final maxBubbleWidth = (MediaQuery.sizeOf(context).width * 0.78).clamp(
      200.0,
      420.0,
    );

    final bg = isMine ? c.bubbleOutgoing : c.bubbleIncoming;
    final fg = isMine ? c.bubbleOutgoingText : c.textPrimary;
    final metaColor = isMine ? c.bubbleOutgoingText : c.textSecondary;

    final radius = BorderRadius.only(
      topLeft: Radius.circular(
        (!isMine && isGroupedWithPrevious) ? t.radius8 : t.radius16,
      ),
      topRight: Radius.circular(
        (isMine && isGroupedWithPrevious) ? t.radius8 : t.radius16,
      ),
      bottomLeft: Radius.circular(isMine ? t.radius16 : t.radius4),
      bottomRight: Radius.circular(isMine ? t.radius4 : t.radius16),
    );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        child: Padding(
          padding: EdgeInsets.only(
            top: isGroupedWithPrevious ? t.space4 : t.space12,
          ),
          child: Semantics(
            container: true,
            label:
                '${isMine ? "Sent" : "Received"} message at ${_formatClock(message.createdAtUtc)}',
            child: InkWell(
              onLongPress: onLongPress,
              borderRadius: radius,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space12,
                  vertical: t.space8,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: radius,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (message.replyPreview != null &&
                        !message.isDeletedForEveryone) ...<Widget>[
                      Container(
                        padding: EdgeInsets.all(t.space8),
                        margin: EdgeInsets.only(bottom: t.space8),
                        decoration: BoxDecoration(
                          color: isMine ? c.videoOverlayScrim : c.surfaceRaised,
                          borderRadius: BorderRadius.circular(t.radius8),
                        ),
                        child: Text(
                          message.replyPreview!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(color: fg),
                        ),
                      ),
                    ],
                    if (message.isDeletedForEveryone)
                      Text(
                        'Message deleted',
                        style: textTheme.bodyMedium?.copyWith(
                          color: metaColor,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else
                      Text(
                        message.body,
                        style: textTheme.bodyLarge?.copyWith(color: fg),
                      ),
                    SizedBox(height: t.space4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          _formatClock(message.createdAtUtc),
                          style: textTheme.bodySmall?.copyWith(
                            color: metaColor,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        if (isMine &&
                            !message.isDeletedForEveryone) ...<Widget>[
                          SizedBox(width: t.space4),
                          _DeliveryStatusGlyph(
                            status: message.status,
                            color: metaColor,
                            readColor: fg,
                            dangerColor: c.statusDanger,
                          ),
                        ],
                      ],
                    ),
                    if (isMine &&
                        message.status == MessageDeliveryStatus.failed &&
                        onRetryTap != null) ...<Widget>[
                      SizedBox(height: t.space4),
                      InkWell(
                        onTap: onRetryTap,
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: t.space4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                LucideIcons.refreshCw,
                                size: 14,
                                color: fg,
                              ),
                              SizedBox(width: t.space4),
                              Text(
                                'Tap to retry',
                                style: textTheme.bodySmall?.copyWith(
                                  color: fg,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeliveryStatusGlyph extends StatelessWidget {
  const _DeliveryStatusGlyph({
    required this.status,
    required this.color,
    required this.readColor,
    required this.dangerColor,
  });

  final MessageDeliveryStatus status;
  final Color color;
  final Color readColor;
  final Color dangerColor;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      MessageDeliveryStatus.sending => Semantics(
        label: 'Sending',
        child: Icon(LucideIcons.clock, size: 14, color: color),
      ),
      MessageDeliveryStatus.sent => Semantics(
        label: 'Sent',
        child: Icon(LucideIcons.check, size: 14, color: color),
      ),
      MessageDeliveryStatus.delivered => Semantics(
        label: 'Delivered',
        child: Icon(LucideIcons.checkCheck, size: 14, color: color),
      ),
      MessageDeliveryStatus.read => Semantics(
        label: 'Read',
        child: Icon(LucideIcons.checkCheck, size: 14, color: readColor),
      ),
      MessageDeliveryStatus.failed => Semantics(
        label: 'Failed to send',
        child: Icon(LucideIcons.alertCircle, size: 14, color: dangerColor),
      ),
    };
  }
}
