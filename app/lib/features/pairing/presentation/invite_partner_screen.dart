import 'dart:async';

import 'package:duolink/core/providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Displays single-use QR + 8-character invite code with live 15-minute expiry countdown.
class InvitePartnerScreen extends ConsumerStatefulWidget {
  const InvitePartnerScreen({super.key});

  @override
  ConsumerState<InvitePartnerScreen> createState() =>
      _InvitePartnerScreenState();
}

class _InvitePartnerScreenState extends ConsumerState<InvitePartnerScreen> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(pairingControllerProvider);
      if (state.activeInvite == null && !state.isBusy) {
        unawaited(
          ref.read(pairingControllerProvider.notifier).generateInvite(),
        );
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String _formatRemaining(DateTime expiresAtUtc) {
    final now = ref.read(clockProvider).now().toUtc();
    final diff = expiresAtUtc.difference(now);
    if (diff <= Duration.zero) return 'Expired';
    final minutes = diff.inMinutes.toString().padLeft(2, '0');
    final seconds = (diff.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Invite code copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final state = ref.watch(pairingControllerProvider);
    final invite = state.activeInvite;
    final isPaired = state.step == PairingStep.paired;

    if (isPaired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/');
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invite Your Partner'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Check pairing status',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: () =>
                ref.read(pairingControllerProvider.notifier).refreshSpace(),
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space16),
          children: <Widget>[
            if (state.errorMessage != null) ...<Widget>[
              DuoBanner(
                message: state.errorMessage!,
                tone: DuoBannerTone.danger,
              ),
              SizedBox(height: t.space16),
            ],
            Text('Waiting for your partner', style: text.titleLarge),
            SizedBox(height: t.space8),
            Text(
              'Share this single-use QR or code in person or over a trusted channel. It expires in 15 minutes and locks after 5 wrong tries.',
              style: text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
            SizedBox(height: t.space24),
            if (invite == null && state.isBusy)
              const DuoDelayedSkeleton()
            else if (invite == null)
              DuoStateView.empty(
                icon: LucideIcons.qrCode,
                title: 'No active invite',
                description:
                    'Generate a single-use 8-character invite code for your partner.',
                actionLabel: 'Generate Invite Code',
                onAction: () => ref
                    .read(pairingControllerProvider.notifier)
                    .generateInvite(),
              )
            else ...<Widget>[
              Container(
                padding: EdgeInsets.all(t.space16),
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  borderRadius: BorderRadius.circular(t.radius16),
                  border: Border.all(color: c.hairline),
                ),
                child: Column(
                  children: <Widget>[
                    // High-contrast quiet zone guaranteed in both light and dark modes.
                    Container(
                      padding: EdgeInsets.all(t.space12),
                      decoration: BoxDecoration(
                        color: AppColors.light.surfaceRaised,
                        borderRadius: BorderRadius.circular(t.radius12),
                      ),
                      child: QrImageView(
                        data: invite.code,
                        size: 196,
                        backgroundColor: AppColors.light.surfaceRaised,
                        eyeStyle: QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppColors.light.textPrimary,
                        ),
                        dataModuleStyle: QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: AppColors.light.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(height: t.space16),
                    SelectableText(
                      invite.code,
                      style: text.headlineMedium?.copyWith(
                        letterSpacing: 2,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    SizedBox(height: t.space8),
                    Text(
                      'Time remaining: ${_formatRemaining(invite.expiresAtUtc)}',
                      style: text.bodyMedium?.copyWith(
                        color: c.textSecondary,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    SizedBox(height: t.space16),
                    DuoButton(
                      label: 'Copy Invite Code',
                      icon: LucideIcons.copy,
                      variant: DuoButtonVariant.secondary,
                      expand: true,
                      onPressed: () => _copyCode(invite.code),
                    ),
                  ],
                ),
              ),
              SizedBox(height: t.space16),
              DuoButton(
                label: 'Regenerate Code',
                icon: LucideIcons.refreshCw,
                variant: DuoButtonVariant.secondary,
                expand: true,
                isLoading: state.isBusy,
                onPressed: () => ref
                    .read(pairingControllerProvider.notifier)
                    .generateInvite(),
              ),
              SizedBox(height: t.space12),
              DuoButton(
                label: 'Revoke Code',
                icon: LucideIcons.trash2,
                variant: DuoButtonVariant.destructive,
                expand: true,
                isLoading: state.isBusy,
                onPressed: () =>
                    ref.read(pairingControllerProvider.notifier).revokeInvite(),
              ),
            ],
            SizedBox(height: t.space24),
            DuoButton(
              label: 'Check If Partner Joined',
              icon: LucideIcons.check,
              expand: true,
              isLoading: state.isBusy,
              onPressed: () =>
                  ref.read(pairingControllerProvider.notifier).refreshSpace(),
            ),
          ],
        ),
      ),
    );
  }
}
