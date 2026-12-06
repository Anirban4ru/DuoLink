import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_status_pill.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:permission_handler/permission_handler.dart';

/// Contextual permission status, Android 14+ full-screen intent check, battery optimization,
/// and honest Android force-stop reliability documentation.
class PermissionsReliabilityScreen extends ConsumerStatefulWidget {
  const PermissionsReliabilityScreen({super.key});

  @override
  ConsumerState<PermissionsReliabilityScreen> createState() =>
      _PermissionsReliabilityScreenState();
}

class _PermissionsReliabilityScreenState
    extends ConsumerState<PermissionsReliabilityScreen> {
  PermissionStatus? _mic;
  PermissionStatus? _cam;
  PermissionStatus? _notif;
  bool _canUseFsi = true;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    try {
      final mic = await Permission.microphone.status;
      final cam = await Permission.camera.status;
      final notif = await Permission.notification.status;
      final fsi = await ref
          .read(callPlatformBridgeProvider)
          .canUseFullScreenIntent();
      if (!mounted) return;
      setState(() {
        _mic = mic;
        _cam = cam;
        _notif = notif;
        _canUseFsi = fsi;
      });
    } on Exception {
      // Non-Android / headless test host.
    }
  }

  Future<void> _request(Permission perm) async {
    try {
      await perm.request();
    } on Exception {
      // Ignore on unsupported host.
    }
    await _refresh();
  }

  DuoStatusTone _toneFor(PermissionStatus? status) {
    if (status == null) return DuoStatusTone.neutral;
    if (status.isGranted) return DuoStatusTone.ok;
    if (status.isPermanentlyDenied) return DuoStatusTone.danger;
    return DuoStatusTone.warn;
  }

  String _labelFor(PermissionStatus? status) {
    if (status == null) return 'Unknown';
    if (status.isGranted) return 'Granted';
    if (status.isPermanentlyDenied) return 'Denied in settings';
    return 'Not granted';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final bridge = ref.read(callPlatformBridgeProvider);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Permissions & Call Reliability')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space16),
          children: <Widget>[
            const DuoBanner(
              message:
                  'Android force-stop note: If you manually Force Stop DuoLink in system settings, Android blocks push delivery (FCM) until you open DuoLink again.',
              tone: DuoBannerTone.warn,
            ),
            SizedBox(height: t.space16),
            Text('Contextual Permissions', style: text.titleMedium),
            SizedBox(height: t.space8),
            _PermissionRow(
              title: 'Microphone',
              subtitle: 'Required for voice & video calls.',
              statusLabel: _labelFor(_mic),
              tone: _toneFor(_mic),
              onTap: () => unawaited(_request(Permission.microphone)),
            ),
            _PermissionRow(
              title: 'Camera',
              subtitle: 'Required for QR invite scanning and video calls.',
              statusLabel: _labelFor(_cam),
              tone: _toneFor(_cam),
              onTap: () => unawaited(_request(Permission.camera)),
            ),
            _PermissionRow(
              title: 'Notifications (Android 13+)',
              subtitle: 'Required to ring for incoming calls and new messages.',
              statusLabel: _labelFor(_notif),
              tone: _toneFor(_notif),
              onTap: () => unawaited(_request(Permission.notification)),
            ),
            SizedBox(height: t.space16),
            Text(
              'Android Incoming Call & Background Delivery',
              style: text.titleMedium,
            ),
            SizedBox(height: t.space8),
            Container(
              padding: EdgeInsets.all(t.space16),
              decoration: BoxDecoration(
                color: c.surfaceRaised,
                borderRadius: BorderRadius.circular(t.radius16),
                border: Border.all(color: c.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DuoStatusPill(
                    icon: _canUseFsi
                        ? LucideIcons.shieldCheck
                        : LucideIcons.alertTriangle,
                    label: _canUseFsi
                        ? 'Full-screen incoming calls permitted'
                        : 'Full-screen call permission off (heads-up fallback)',
                    tone: _canUseFsi ? DuoStatusTone.ok : DuoStatusTone.warn,
                  ),
                  SizedBox(height: t.space12),
                  Text(
                    'On Android 14+, full-screen lock-screen ringing for sideloaded APKs may require enabling "Use full screen intent" in App Info -> Notifications.',
                    style: text.bodyMedium?.copyWith(color: c.textSecondary),
                  ),
                  SizedBox(height: t.space12),
                  DuoButton(
                    label: 'Open Full-Screen Call Settings',
                    icon: LucideIcons.settings,
                    variant: DuoButtonVariant.secondary,
                    expand: true,
                    onPressed: () =>
                        unawaited(bridge.openFullScreenIntentSettings()),
                  ),
                ],
              ),
            ),
            SizedBox(height: t.space16),
            Container(
              padding: EdgeInsets.all(t.space16),
              decoration: BoxDecoration(
                color: c.surfaceRaised,
                borderRadius: BorderRadius.circular(t.radius16),
                border: Border.all(color: c.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Battery Optimization (OEM Doze)',
                    style: text.titleMedium,
                  ),
                  SizedBox(height: t.space8),
                  Text(
                    'Some Android manufacturers delay background wake-ups when battery optimization is strict. Set DuoLink to Unrestricted if calls arrive late.',
                    style: text.bodyMedium?.copyWith(color: c.textSecondary),
                  ),
                  SizedBox(height: t.space12),
                  DuoButton(
                    label: settings.batteryGuideSeen
                        ? 'Review Battery Optimization Settings'
                        : 'Open Battery Settings & Mark Reviewed',
                    icon: LucideIcons.slidersHorizontal,
                    variant: DuoButtonVariant.secondary,
                    expand: true,
                    onPressed: () async {
                      await ref
                          .read(appSettingsProvider.notifier)
                          .markBatteryGuideSeen();
                      await bridge.openBatteryOptimizationSettings();
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: t.space16),
            DuoButton(
              label: 'Open App Notification Settings',
              variant: DuoButtonVariant.ghost,
              expand: true,
              onPressed: () => unawaited(bridge.openAppNotificationSettings()),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.tone,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String statusLabel;
  final DuoStatusTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(vertical: t.space12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.bodyLarge),
                Text(
                  subtitle,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: c.textSecondary),
                ),
                SizedBox(height: t.space4),
                DuoStatusPill(
                  icon: tone == DuoStatusTone.ok
                      ? LucideIcons.check
                      : LucideIcons.alertCircle,
                  label: statusLabel,
                  tone: tone,
                ),
              ],
            ),
          ),
          SizedBox(width: t.space8),
          DuoButton(
            label: 'Grant',
            variant: DuoButtonVariant.secondary,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}
