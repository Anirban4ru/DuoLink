import 'package:duolink/core/providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shows one-time account recovery code and requires explicit offline save acknowledgement.
class RecoveryCodeScreen extends ConsumerStatefulWidget {
  const RecoveryCodeScreen({super.key});

  @override
  ConsumerState<RecoveryCodeScreen> createState() => _RecoveryCodeScreenState();
}

class _RecoveryCodeScreenState extends ConsumerState<RecoveryCodeScreen> {
  bool _confirmedOffline = false;
  bool _copied = false;

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    ref.read(appLoggerProvider).info('pairing', 'recovery_code.copied');
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recovery code copied to clipboard')),
    );
  }

  Future<void> _continue() async {
    final pairing = ref.read(pairingControllerProvider.notifier);
    await pairing.acknowledgeRecoveryCode();
    if (!mounted) return;
    final step = ref.read(pairingControllerProvider).step;
    if (step == PairingStep.paired) {
      context.go('/');
    } else {
      context.go('/invite');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final state = ref.watch(pairingControllerProvider);
    final code = state.pendingRecoveryCode ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Save Recovery Code')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space24),
          children: <Widget>[
            const DuoBanner(
              message:
                  'Shown once only. Store this code offline outside DuoLink so you can recover access if you lose this phone.',
              tone: DuoBannerTone.warn,
            ),
            SizedBox(height: t.space24),
            Text('Your One-Time Recovery Code', style: text.titleLarge),
            SizedBox(height: t.space8),
            Text(
              'DuoLink stores only a cryptographic hash on the server and deletes this code from this phone as soon as you continue.',
              style: text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
            SizedBox(height: t.space24),
            Container(
              padding: EdgeInsets.all(t.space24),
              decoration: BoxDecoration(
                color: c.surfaceRaised,
                borderRadius: BorderRadius.circular(t.radius16),
                border: Border.all(color: c.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SelectableText(
                    code.isEmpty ? '—' : code,
                    textAlign: TextAlign.center,
                    style: text.titleLarge?.copyWith(
                      letterSpacing: 1.5,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  SizedBox(height: t.space16),
                  DuoButton(
                    label: _copied ? 'Copied' : 'Copy Recovery Code',
                    icon: _copied ? LucideIcons.check : LucideIcons.copy,
                    variant: DuoButtonVariant.secondary,
                    onPressed: code.isEmpty ? null : () => _copyCode(code),
                  ),
                ],
              ),
            ),
            SizedBox(height: t.space24),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmedOffline,
              onChanged: (value) {
                setState(() => _confirmedOffline = value ?? false);
              },
              title: Text(
                'I saved this recovery code offline in a safe place',
                style: text.bodyMedium,
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            SizedBox(height: t.space24),
            DuoButton(
              label: 'Continue',
              expand: true,
              isLoading: state.isBusy,
              onPressed: _confirmedOffline && code.isNotEmpty
                  ? _continue
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
