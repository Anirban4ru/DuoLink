import 'dart:async';

import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified empty, error, offline, and delayed-loading state view.
class DuoStateView extends StatelessWidget {
  const DuoStateView.empty({
    required this.title,
    required this.description,
    super.key,
    this.icon = LucideIcons.messageCircle,
    this.actionLabel,
    this.onAction,
  }) : isError = false;

  const DuoStateView.error({
    required this.title,
    required this.description,
    super.key,
    this.icon = LucideIcons.alertCircle,
    this.actionLabel = 'Retry',
    this.onAction,
  }) : isError = true;

  final String title;
  final String description;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final iconColor = isError ? c.statusDanger : c.accentPrimary;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: EdgeInsets.all(t.space24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.hairline),
                  ),
                  child: Icon(icon, size: 24, color: iconColor),
                ),
                SizedBox(height: t.space16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SizedBox(height: t.space8),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: c.textSecondary),
                ),
                if (actionLabel != null && onAction != null) ...<Widget>[
                  SizedBox(height: t.space24),
                  DuoButton(
                    label: actionLabel!,
                    onPressed: onAction,
                    variant: isError
                        ? DuoButtonVariant.primary
                        : DuoButtonVariant.secondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-intrusive shaped skeleton delayed slightly to prevent fast-load flicker.
class DuoDelayedSkeleton extends StatefulWidget {
  const DuoDelayedSkeleton({
    super.key,
    this.delay = const Duration(milliseconds: 180),
  });

  final Duration delay;

  @override
  State<DuoDelayedSkeleton> createState() => _DuoDelayedSkeletonState();
}

class _DuoDelayedSkeletonState extends State<DuoDelayedSkeleton> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final c = AppColors.of(context);
    final t = AppTokens.of(context);

    return Semantics(
      label: 'Loading conversation',
      child: Padding(
        padding: EdgeInsets.all(t.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _SkeletonBar(
              color: c.surfaceSunken,
              radius: t.radius12,
              widthFactor: 0.65,
            ),
            SizedBox(height: t.space12),
            Align(
              alignment: Alignment.centerRight,
              child: _SkeletonBar(
                color: c.surfaceSunken,
                radius: t.radius12,
                widthFactor: 0.55,
              ),
            ),
            SizedBox(height: t.space12),
            _SkeletonBar(
              color: c.surfaceSunken,
              radius: t.radius12,
              widthFactor: 0.72,
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({
    required this.color,
    required this.radius,
    required this.widthFactor,
  });

  final Color color;
  final double radius;
  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}
