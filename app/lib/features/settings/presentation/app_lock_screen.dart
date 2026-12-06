import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/data/security/app_lock_service.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Biometric / device-credential gate protecting conversation access when enabled.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(appLockProvider.notifier).unlock());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final lock = ref.watch(appLockProvider);

    final statusNote = switch (lock.lastStatus) {
      AppUnlockStatus.cancelled =>
        'Unlock dismissed. Authenticate to view your messages.',
      AppUnlockStatus.unavailable =>
        'No device screen lock or biometrics configured on this phone.',
      AppUnlockStatus.failed => 'Authentication failed. Try again.',
      _ => null,
    };

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.all(t.space24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - t.space24 * 2).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (statusNote != null)
                    DuoBanner(message: statusNote, tone: DuoBannerTone.warn)
                  else
                    const SizedBox.shrink(),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: t.space24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: c.surfaceRaised,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.hairline),
                          ),
                          child: Icon(
                            LucideIcons.lock,
                            size: 32,
                            color: c.accentPrimary,
                          ),
                        ),
                        SizedBox(height: t.space16),
                        Text('DuoLink Locked', style: text.headlineMedium),
                        SizedBox(height: t.space8),
                        Text(
                          'Verify with your device biometrics or PIN to open your private space.',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: t.space16),
                    child: DuoButton(
                      label: 'Unlock DuoLink',
                      icon: LucideIcons.lockOpen,
                      expand: true,
                      isLoading: lock.isAuthenticating,
                      onPressed: () => unawaited(
                        ref.read(appLockProvider.notifier).unlock(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
