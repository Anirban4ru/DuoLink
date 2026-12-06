import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:duolink/features/pairing/domain/pairing_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Displays paired members, registered push devices, and remote session/device revocation.
class DevicesSessionsScreen extends ConsumerStatefulWidget {
  const DevicesSessionsScreen({super.key});

  @override
  ConsumerState<DevicesSessionsScreen> createState() =>
      _DevicesSessionsScreenState();
}

class _DevicesSessionsScreenState extends ConsumerState<DevicesSessionsScreen> {
  List<DeviceSessionInfo> _devices = const <DeviceSessionInfo>[];
  String? _currentDeviceId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final creds = ref.read(credentialStoreProvider);
    final deviceId = await creds.getOrCreateDeviceId();
    final spaceId = ref.read(pairingControllerProvider).space?.id;
    if (spaceId == null) {
      if (!mounted) return;
      setState(() {
        _currentDeviceId = deviceId;
        _devices = const <DeviceSessionInfo>[];
        _loading = false;
      });
      return;
    }

    final res = await ref
        .read(pairingRepositoryProvider)
        .listDeviceSessions(spaceId);
    if (!mounted) return;
    switch (res) {
      case Ok(:final value):
        setState(() {
          _currentDeviceId = deviceId;
          _devices = value;
          _loading = false;
        });
      case Err(:final failure):
        setState(() {
          _currentDeviceId = deviceId;
          _error = 'Could not load registered devices (${failure.code}).';
          _loading = false;
        });
    }
  }

  Future<void> _revokeDevice(DeviceSessionInfo dev) async {
    final res = await ref
        .read(pairingRepositoryProvider)
        .revokeDeviceToken(dev.id);
    if (!mounted) return;
    if (res case Err(:final failure)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Revoke failed (${failure.code})')),
      );
      return;
    }
    await _refresh();
  }

  Future<void> _revokeMySessions() async {
    final uid = ref.read(pairingControllerProvider).userId;
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke All Sessions?'),
        content: const Text(
          'This signs out every active DuoLink session for your account and revokes its push tokens.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(pairingRepositoryProvider).revokeAllOtherSessions(uid);
    if (!mounted) return;
    await ref.read(pairingControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final pairing = ref.watch(pairingControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Devices & Sessions'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh devices',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: () => unawaited(_refresh()),
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space16),
          children: <Widget>[
            if (_error != null) ...<Widget>[
              DuoBanner(message: _error!, tone: DuoBannerTone.danger),
              SizedBox(height: t.space12),
            ],
            Text('Paired Members (Max 2)', style: text.titleMedium),
            SizedBox(height: t.space8),
            for (final m in pairing.space?.members ?? const <SpaceMember>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.user),
                title: Text(m.displayName),
                subtitle: Text(
                  '${m.role.name} · ${m.userId == pairing.userId ? "You" : "Partner"}',
                  style: text.bodySmall?.copyWith(color: c.textSecondary),
                ),
              ),
            SizedBox(height: t.space16),
            Text('Registered Push Devices', style: text.titleMedium),
            SizedBox(height: t.space8),
            if (_loading)
              const DuoDelayedSkeleton()
            else if (_devices.isEmpty)
              const DuoStateView.empty(
                icon: LucideIcons.phone,
                title: 'No push devices registered',
                description:
                    'Devices appear here once Firebase Cloud Messaging registers a push token.',
              )
            else
              for (final dev in _devices)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    dev.isRevoked
                        ? LucideIcons.shieldAlert
                        : LucideIcons.shieldCheck,
                    color: dev.isRevoked ? c.statusDanger : c.statusOk,
                  ),
                  title: Text(
                    dev.deviceId == _currentDeviceId
                        ? '${dev.deviceLabel} (This phone)'
                        : dev.deviceLabel,
                  ),
                  subtitle: Text(
                    dev.isRevoked
                        ? 'Revoked'
                        : 'Updated ${dev.updatedAtUtc.toLocal()}',
                    style: text.bodySmall?.copyWith(color: c.textSecondary),
                  ),
                  trailing: dev.isRevoked
                      ? null
                      : TextButton(
                          onPressed: () => unawaited(_revokeDevice(dev)),
                          child: const Text('Revoke'),
                        ),
                ),
            SizedBox(height: t.space24),
            DuoButton(
              label: 'Sign Out & Revoke All My Sessions',
              icon: LucideIcons.logOut,
              variant: DuoButtonVariant.destructive,
              expand: true,
              onPressed: () => unawaited(_revokeMySessions()),
            ),
          ],
        ),
      ),
    );
  }
}
