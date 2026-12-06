import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:flutter/material.dart';

enum DuoButtonVariant { primary, secondary, destructive, ghost }

/// Accessible button enforcing >= 48 dp (or >= 56 dp for call actions) and inline busy state.
class DuoButton extends StatelessWidget {
  const DuoButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.variant = DuoButtonVariant.primary,
    this.isLoading = false,
    this.isLargeCallTarget = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final DuoButtonVariant variant;
  final bool isLoading;
  final bool isLargeCallTarget;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final minHeight = isLargeCallTarget ? t.callTapTarget : t.minTapTarget;

    final (bg, fg, borderColor) = switch (variant) {
      DuoButtonVariant.primary => (
        c.accentPrimary,
        c.accentOnPrimary,
        c.accentPrimary,
      ),
      DuoButtonVariant.secondary => (
        c.surfaceRaised,
        c.textPrimary,
        c.hairline,
      ),
      DuoButtonVariant.destructive => (
        c.statusDanger,
        c.accentOnPrimary,
        c.statusDanger,
      ),
      DuoButtonVariant.ghost => (
        Colors.transparent,
        c.accentPrimary,
        Colors.transparent,
      ),
    };

    final effectiveTap = isLoading ? null : onPressed;

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (isLoading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        else if (icon != null)
          Icon(icon, size: 18, color: fg),
        if (isLoading || icon != null) SizedBox(width: t.space8),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: fg,
              fontWeight: MediaQuery.boldTextOf(context)
                  ? FontWeight.w600
                  : FontWeight.w500,
            ),
          ),
        ),
      ],
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minHeight,
        minWidth: minHeight,
      ),
      child: Material(
        color: effectiveTap == null ? bg.withValues(alpha: 0.6) : bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radius12),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: effectiveTap,
          borderRadius: BorderRadius.circular(t.radius12),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.space16,
              vertical: t.space12,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Circular >= 56 dp call action button with explicit semantic label and visible caption.
class DuoCallCircleButton extends StatelessWidget {
  const DuoCallCircleButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
    this.isActive = false,
    this.isDestructive = false,
    this.isConfirm = false,
    this.size,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isActive;
  final bool isDestructive;
  final bool isConfirm;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final dim = size ?? t.callTapTarget;

    final Color bg;
    final Color fg;
    if (isDestructive) {
      bg = c.statusDanger;
      fg = c.accentOnPrimary;
    } else if (isConfirm) {
      bg = c.statusOk;
      fg = c.accentOnPrimary;
    } else if (isActive) {
      bg = c.accentPrimary;
      fg = c.accentOnPrimary;
    } else {
      bg = c.surfaceRaised;
      fg = c.textPrimary;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          button: true,
          label: label,
          child: SizedBox(
            width: dim,
            height: dim,
            child: Material(
              color: bg,
              shape: CircleBorder(side: BorderSide(color: c.hairline)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: Icon(icon, size: 22, color: fg),
              ),
            ),
          ),
        ),
        SizedBox(height: t.space4),
        ExcludeSemantics(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: c.textPrimary),
          ),
        ),
      ],
    );
  }
}
