import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum DuoBannerTone { info, ok, warn, danger }

/// Persistent status banner pairing icon + text + optional recovery action (never color-only).
class DuoBanner extends StatelessWidget {
  const DuoBanner({
    required this.message,
    required this.tone,
    super.key,
    this.actionLabel,
    this.onAction,
    this.isLiveAnnouncement = false,
  });

  final String message;
  final DuoBannerTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isLiveAnnouncement;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);

    final (icon, stripeColor) = switch (tone) {
      DuoBannerTone.info => (LucideIcons.info, c.accentPrimary),
      DuoBannerTone.ok => (LucideIcons.checkCircle2, c.statusOk),
      DuoBannerTone.warn => (LucideIcons.alertTriangle, c.statusWarn),
      DuoBannerTone.danger => (LucideIcons.alertCircle, c.statusDanger),
    };

    final child = Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: t.space16, vertical: t.space12),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        border: Border(
          bottom: BorderSide(color: c.hairline),
          left: BorderSide(color: stripeColor, width: 4),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: stripeColor),
          SizedBox(width: t.space12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: c.textPrimary),
            ),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            SizedBox(width: t.space8),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: t.minTapTarget),
              child: TextButton(
                onPressed: onAction,
                child: Text(
                  actionLabel!,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: c.accentPrimary),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!isLiveAnnouncement) return child;
    return Semantics(container: true, liveRegion: true, child: child);
  }
}
