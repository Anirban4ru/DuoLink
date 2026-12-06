import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

enum _OnboardingTab { joinWithInvite, ownerSignIn }

/// Private space onboarding: owner sign-in, space creation, or partner invite redemption.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _OnboardingTab _tab = _OnboardingTab.joinWithInvite;

  final _inviteCodeCtrl = TextEditingController();
  final _partnerEmailCtrl = TextEditingController();
  final _partnerPasswordCtrl = TextEditingController();
  final _partnerNameCtrl = TextEditingController();

  final _ownerEmailCtrl = TextEditingController();
  final _ownerPasswordCtrl = TextEditingController();

  final _spaceNameCtrl = TextEditingController(text: 'Our Space');
  final _ownerDisplayNameCtrl = TextEditingController();

  @override
  void dispose() {
    _inviteCodeCtrl.dispose();
    _partnerEmailCtrl.dispose();
    _partnerPasswordCtrl.dispose();
    _partnerNameCtrl.dispose();
    _ownerEmailCtrl.dispose();
    _ownerPasswordCtrl.dispose();
    _spaceNameCtrl.dispose();
    _ownerDisplayNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQrScanner() async {
    final scanned = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _QrScannerSheet(),
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      setState(() {
        _inviteCodeCtrl.text = scanned.trim().toUpperCase();
      });
    }
  }

  Future<void> _submitRedeem() async {
    await ref
        .read(pairingControllerProvider.notifier)
        .redeemInvite(
          inviteCode: _inviteCodeCtrl.text,
          email: _partnerEmailCtrl.text,
          password: _partnerPasswordCtrl.text,
          displayName: _partnerNameCtrl.text,
        );
  }

  Future<void> _submitOwnerSignIn() async {
    await ref
        .read(pairingControllerProvider.notifier)
        .signInOwner(
          email: _ownerEmailCtrl.text,
          password: _ownerPasswordCtrl.text,
        );
  }

  Future<void> _submitCreateSpace() async {
    await ref
        .read(pairingControllerProvider.notifier)
        .createSpace(
          displayName: _ownerDisplayNameCtrl.text,
          spaceName: _spaceNameCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final state = ref.watch(pairingControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('DuoLink'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Encryption details',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: () => context.push('/settings/encryption'),
            icon: const Icon(LucideIcons.shieldCheck),
          ),
          if (kDebugMode)
            IconButton(
              tooltip: 'Design gallery',
              constraints: BoxConstraints(
                minWidth: t.minTapTarget,
                minHeight: t.minTapTarget,
              ),
              onPressed: () => context.push('/debug/gallery'),
              icon: const Icon(LucideIcons.slidersHorizontal),
            ),
        ],
      ),
      body: SafeArea(
        child: switch (state.step) {
          PairingStep.loading => const Padding(
            padding: EdgeInsets.all(24),
            child: DuoDelayedSkeleton(),
          ),
          PairingStep.unconfigured => ListView(
            padding: EdgeInsets.all(t.space16),
            children: <Widget>[
              const DuoBanner(
                message:
                    'Supabase backend credentials are not injected in this build. Pass --dart-define-from-file=dart_defines.json to connect to your instance.',
                tone: DuoBannerTone.warn,
              ),
              SizedBox(height: t.space24),
              const DuoStateView.empty(
                icon: LucideIcons.lock,
                title: 'Two-Person Private Space',
                description:
                    'DuoLink connects directly to your self-hosted or managed Supabase project and TURN relay. Configure your public project URL and publishable key at build time to begin.',
              ),
              SizedBox(height: t.space16),
              DuoButton(
                label: 'What Is & Is Not Encrypted',
                icon: LucideIcons.shieldCheck,
                variant: DuoButtonVariant.secondary,
                expand: true,
                onPressed: () => context.push('/settings/encryption'),
              ),
              if (kDebugMode) ...<Widget>[
                SizedBox(height: t.space12),
                DuoButton(
                  label: 'Open Debug Design Gallery',
                  icon: LucideIcons.slidersHorizontal,
                  variant: DuoButtonVariant.ghost,
                  expand: true,
                  onPressed: () => context.push('/debug/gallery'),
                ),
              ],
            ],
          ),
          PairingStep.needsCreateSpace => ListView(
            padding: EdgeInsets.all(t.space16),
            children: <Widget>[
              if (state.errorMessage != null) ...<Widget>[
                DuoBanner(
                  message: state.errorMessage!,
                  tone: DuoBannerTone.danger,
                ),
                SizedBox(height: t.space16),
              ],
              Text('Create Your Private Space', style: text.titleLarge),
              SizedBox(height: t.space8),
              Text(
                'Only two active people can ever join this space. After creating it, you will save your one-time recovery code and invite your partner.',
                style: text.bodyMedium?.copyWith(color: c.textSecondary),
              ),
              SizedBox(height: t.space24),
              TextField(
                controller: _spaceNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Space name',
                  hintText: 'Our Space',
                ),
              ),
              SizedBox(height: t.space12),
              TextField(
                controller: _ownerDisplayNameCtrl,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Your display name',
                  hintText: 'e.g., Alex',
                ),
              ),
              SizedBox(height: t.space24),
              DuoButton(
                label: 'Create Private Space',
                icon: LucideIcons.lock,
                expand: true,
                isLoading: state.isBusy,
                onPressed: _submitCreateSpace,
              ),
              SizedBox(height: t.space12),
              DuoButton(
                label: 'Sign Out',
                variant: DuoButtonVariant.ghost,
                expand: true,
                onPressed: () =>
                    ref.read(pairingControllerProvider.notifier).signOut(),
              ),
            ],
          ),
          _ => ListView(
            padding: EdgeInsets.all(t.space16),
            children: <Widget>[
              if (state.errorMessage != null) ...<Widget>[
                DuoBanner(
                  message: state.errorMessage!,
                  tone: DuoBannerTone.danger,
                ),
                SizedBox(height: t.space16),
              ],
              Text('Quiet. Private. Two of You.', style: text.titleLarge),
              SizedBox(height: t.space8),
              Text(
                'Public sign-ups are disabled. Join using your partner’s single-use invite code, or sign in with your pre-provisioned owner account.',
                style: text.bodyMedium?.copyWith(color: c.textSecondary),
              ),
              SizedBox(height: t.space24),
              SegmentedButton<_OnboardingTab>(
                segments: const <ButtonSegment<_OnboardingTab>>[
                  ButtonSegment<_OnboardingTab>(
                    value: _OnboardingTab.joinWithInvite,
                    label: Text('Join with Invite'),
                    icon: Icon(LucideIcons.qrCode),
                  ),
                  ButtonSegment<_OnboardingTab>(
                    value: _OnboardingTab.ownerSignIn,
                    label: Text('Owner Sign In'),
                    icon: Icon(LucideIcons.user),
                  ),
                ],
                selected: <_OnboardingTab>{_tab},
                onSelectionChanged: (set) {
                  setState(() => _tab = set.first);
                },
              ),
              SizedBox(height: t.space24),
              if (_tab == _OnboardingTab.joinWithInvite) ...<Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _inviteCodeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: '8-character invite code',
                          hintText: 'ABCD-2345',
                        ),
                      ),
                    ),
                    SizedBox(width: t.space8),
                    DuoButton(
                      label: 'Scan QR',
                      icon: LucideIcons.qrCode,
                      variant: DuoButtonVariant.secondary,
                      onPressed: _openQrScanner,
                    ),
                  ],
                ),
                SizedBox(height: t.space12),
                TextField(
                  controller: _partnerNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Your display name',
                  ),
                ),
                SizedBox(height: t.space12),
                TextField(
                  controller: _partnerEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email address',
                  ),
                ),
                SizedBox(height: t.space12),
                TextField(
                  controller: _partnerPasswordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Create password (min 10 characters)',
                  ),
                ),
                SizedBox(height: t.space24),
                DuoButton(
                  label: 'Join Private Space',
                  icon: LucideIcons.lock,
                  expand: true,
                  isLoading: state.isBusy,
                  onPressed: _submitRedeem,
                ),
              ] else ...<Widget>[
                TextField(
                  controller: _ownerEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Owner email address',
                  ),
                ),
                SizedBox(height: t.space12),
                TextField(
                  controller: _ownerPasswordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                  ),
                ),
                SizedBox(height: t.space24),
                DuoButton(
                  label: 'Sign In',
                  icon: LucideIcons.lockOpen,
                  expand: true,
                  isLoading: state.isBusy,
                  onPressed: _submitOwnerSignIn,
                ),
              ],
            ],
          ),
        },
      ),
    );
  }
}

class _QrScannerSheet extends StatefulWidget {
  const _QrScannerSheet();

  @override
  State<_QrScannerSheet> createState() => _QrScannerSheetState();
}

class _QrScannerSheetState extends State<_QrScannerSheet> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SafeArea(
      child: SizedBox(
        height: 420,
        child: Column(
          children: <Widget>[
            Padding(
              padding: EdgeInsets.all(t.space16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Scan Partner QR Code',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close scanner',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(t.radius16),
                child: MobileScanner(
                  onDetect: (capture) {
                    if (_handled) return;
                    final value = capture.barcodes.firstOrNull?.rawValue;
                    if (value != null && value.trim().isNotEmpty) {
                      _handled = true;
                      Navigator.of(context).pop(value.trim());
                    }
                  },
                ),
              ),
            ),
            SizedBox(height: t.space16),
          ],
        ),
      ),
    );
  }
}
