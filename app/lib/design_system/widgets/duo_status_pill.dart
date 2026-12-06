import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:flutter/material.dart';

enum DuoStatusTone { neutral, ok, warn, danger }

/// Redundant non-color status indicator pairing a Lucide glyph with a concise label.
class DuoStatusPill extends StatelessWidget {
  const DuoStatusPill({
    required this.icon,
    required this.label,
    super.key,
    this.tone = DuoStatusTone.neutral,
  });

  final IconData icon;
  final String label;
  final DuoStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final fg = switch (tone) {
      DuoStatusTone.neutral => c.textSecondary,
      DuoStatusTone.ok => c.statusOk,
      DuoStatusTone.warn => c.statusWarn,
      DuoStatusTone.danger => c.statusDanger,
    };

    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: t.space8, vertical: t.space4),
        decoration: BoxDecoration(
          color: c.surfaceRaised,
          borderRadius: BorderRadius.circular(t.radiusFull),
          border: Border.all(color: c.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: fg),
            SizedBox(width: t.space4),
            Flexible(
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: c.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
