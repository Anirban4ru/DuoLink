import 'dart:async';
import 'dart:convert';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/data/security/app_lock_service.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Appearance, privacy, retention, export/delete controls, and reliability entrypoints.
class SettingsPrivacyScreen extends ConsumerStatefulWidget {
  const SettingsPrivacyScreen({super.key});

  @override
  ConsumerState<SettingsPrivacyScreen> createState() =>
      _SettingsPrivacyScreenState();
}

class _SettingsPrivacyScreenState extends ConsumerState<SettingsPrivacyScreen> {
  String _versionLabel = '0.1.0+1';

  @override
  void initState() {
    super.initState();
    unawaited(_loadVersion());
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _versionLabel = '${info.version}+${info.buildNumber}');
    } on Exception {
      // Keep fallback in headless tests.
    }
  }

  Future<void> _toggleAppLock(bool wantEnabled) async {
    if (!wantEnabled) {
      await ref
          .read(appSettingsProvider.notifier)
          .setAppLockEnabled(enabled: false);
      return;
    }
    final status = await ref
        .read(biometricAuthenticatorProvider)
        .authenticate(
          reason: 'Confirm biometrics or device PIN to enable App Lock',
        );
    if (!mounted) return;
    if (status == AppUnlockStatus.unlocked) {
      await ref
          .read(appSettingsProvider.notifier)
          .setAppLockEnabled(enabled: true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not verify biometrics/PIN to enable App Lock.'),
        ),
      );
    }
  }

  Future<void> _exportMessagesJson() async {
    final spaceId = ref.read(pairingControllerProvider).space?.id;
    if (spaceId == null) return;
    final rows = await ref
        .read(chatLocalStoreProvider)
        .exportAllMessages(spaceId);
    final encoded = const JsonEncoder.withIndent('  ').convert(
      rows
          .map(
            (m) => <String, Object?>{
              'client_id': m.clientId,
              'seq': m.seq,
              'sender_id': m.senderId,
              'body': m.isDeletedForEveryone ? null : m.body,
              'created_at_utc': m.createdAtUtc.toIso8601String(),
              'deleted': m.isDeletedForEveryone,
            },
          )
          .toList(growable: false),
    );
    await Clipboard.setData(ClipboardData(text: encoded));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ${rows.length} message(s) as JSON to clipboard.'),
      ),
    );
  }

  Future<void> _deleteMySentMessages() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Your Sent Messages?'),
        content: const Text(
          'Removes messages sent by your account from the server.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(pairingRepositoryProvider)
        .deleteRemoteData(mode: 'my_messages');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Deleted your remote sent messages.')),
    );
  }

  Future<void> _deleteAllSpaceHistory() async {
    final spaceId = ref.read(pairingControllerProvider).space?.id;
    if (spaceId == null) return;
    final confirmCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All History'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Deletes all local and server messages and completed call logs for this space. Type DELETE to confirm.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmCtrl,
              decoration: const InputDecoration(hintText: 'DELETE'),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(
              confirmCtrl.text.trim().toUpperCase() == 'DELETE',
            ),
            child: const Text('Erase Everything'),
          ),
        ],
      ),
    );
    confirmCtrl.dispose();
    if (ok != true) return;
    await ref
        .read(pairingRepositoryProvider)
        .deleteRemoteData(mode: 'all_history');
    await ref.read(chatLocalStoreProvider).deleteAllForSpace(spaceId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All chat and call history deleted.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final settings = ref.watch(appSettingsProvider);
    final spaceId = ref.watch(pairingControllerProvider).space?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Privacy')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space16),
          children: <Widget>[
            Text('Appearance', style: text.titleMedium),
            SizedBox(height: t.space8),
            SegmentedButton<ThemeMode>(
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  label: Text('System'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  label: Text('Light'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                ),
              ],
              selected: <ThemeMode>{settings.themeMode},
              onSelectionChanged: (set) => unawaited(
                ref.read(appSettingsProvider.notifier).setThemeMode(set.first),
              ),
            ),
            SizedBox(height: t.space24),
            Text('Privacy & Access', style: text.titleMedium),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.appLockEnabled,
              onChanged: (v) => unawaited(_toggleAppLock(v)),
              title: const Text('Biometric / PIN App Lock'),
              subtitle: const Text('Require unlock when opening DuoLink.'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.showLockScreenPreview,
              onChanged: (v) => unawaited(
                ref
                    .read(appSettingsProvider.notifier)
                    .setShowLockScreenPreview(enabled: v),
              ),
              title: const Text('Show Sender Name on Notifications'),
              subtitle: const Text(
                'Off hides names and never displays message text in notifications.',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.readReceiptsEnabled,
              onChanged: (v) => unawaited(
                ref
                    .read(appSettingsProvider.notifier)
                    .setReadReceipts(enabled: v),
              ),
              title: const Text('Read Receipts'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.typingIndicatorsEnabled,
              onChanged: (v) => unawaited(
                ref
                    .read(appSettingsProvider.notifier)
                    .setTypingIndicators(enabled: v),
              ),
              title: const Text('Typing Indicators'),
            ),
            SizedBox(height: t.space16),
            Text('Local Retention Window', style: text.titleMedium),
            SizedBox(height: t.space8),
            DropdownButtonFormField<int?>(
              initialValue: settings.retentionDays,
              items: const <DropdownMenuItem<int?>>[
                DropdownMenuItem<int?>(child: Text('Keep forever')),
                DropdownMenuItem<int?>(value: 7, child: Text('7 days')),
                DropdownMenuItem<int?>(value: 30, child: Text('30 days')),
                DropdownMenuItem<int?>(value: 90, child: Text('90 days')),
              ],
              onChanged: (days) async {
                await ref
                    .read(appSettingsProvider.notifier)
                    .setRetentionDays(days);
                if (days != null && spaceId != null) {
                  final cutoff = ref
                      .read(clockProvider)
                      .now()
                      .toUtc()
                      .subtract(Duration(days: days));
                  await ref
                      .read(chatLocalStoreProvider)
                      .pruneOlderThan(spaceId: spaceId, cutoffUtc: cutoff);
                }
              },
            ),
            SizedBox(height: t.space24),
            Text('Security & System', style: text.titleMedium),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.shieldCheck),
              title: const Text('What Is & Is Not Encrypted'),
              trailing: const Icon(LucideIcons.info),
              onTap: () =>
                  GoRouter.maybeOf(context)?.push('/settings/encryption'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.user),
              title: const Text('Devices & Sessions'),
              onTap: () => GoRouter.maybeOf(context)?.push('/settings/devices'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.phoneCall),
              title: const Text('Permissions & Call Reliability'),
              onTap: () =>
                  GoRouter.maybeOf(context)?.push('/settings/permissions'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.wifi),
              title: const Text('Call Diagnostics & Data Saver'),
              onTap: () => GoRouter.maybeOf(context)?.push('/diagnostics'),
            ),
            if (kDebugMode)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.slidersHorizontal),
                title: const Text('Design Gallery (Debug Only)'),
                onTap: () => GoRouter.maybeOf(context)?.push('/debug/gallery'),
              ),
            SizedBox(height: t.space16),
            Text('Your Data', style: text.titleMedium),
            SizedBox(height: t.space8),
            DuoButton(
              label: 'Export My Messages (JSON)',
              icon: LucideIcons.download,
              variant: DuoButtonVariant.secondary,
              expand: true,
              onPressed: spaceId == null
                  ? null
                  : () => unawaited(_exportMessagesJson()),
            ),
            SizedBox(height: t.space12),
            DuoButton(
              label: 'Delete My Sent Messages',
              icon: LucideIcons.trash2,
              variant: DuoButtonVariant.secondary,
              expand: true,
              onPressed: spaceId == null
                  ? null
                  : () => unawaited(_deleteMySentMessages()),
            ),
            SizedBox(height: t.space12),
            DuoButton(
              label: 'Delete All Chat & Call History',
              icon: LucideIcons.trash2,
              variant: DuoButtonVariant.destructive,
              expand: true,
              onPressed: spaceId == null
                  ? null
                  : () => unawaited(_deleteAllSpaceHistory()),
            ),
            SizedBox(height: t.space12),
            DuoButton(
              label: 'Sign Out',
              icon: LucideIcons.logOut,
              variant: DuoButtonVariant.ghost,
              expand: true,
              onPressed: () => unawaited(
                ref.read(pairingControllerProvider.notifier).signOut(),
              ),
            ),
            SizedBox(height: t.space16),
            Center(
              child: Text(
                'DuoLink $_versionLabel',
                style: text.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
