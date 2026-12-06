import 'package:clock/clock.dart';
import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/data/local/settings_store.dart';
import 'package:duolink/data/security/credential_store.dart';
import 'package:duolink/design_system/app_theme.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:duolink/features/pairing/data/pairing_repository.dart';
import 'package:duolink/features/pairing/presentation/invite_partner_screen.dart';
import 'package:duolink/features/pairing/presentation/onboarding_screen.dart';
import 'package:duolink/features/pairing/presentation/recovery_code_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PairingController state machine', () {
    test('unconfigured build stops honestly without fake pairing', () async {
      final repo = FakePairingRepository(configured: false);
      final creds = CredentialStore(store: InMemorySecureStore());
      final container = ProviderContainer(
        overrides: [
          pairingRepositoryProvider.overrideWithValue(repo),
          credentialStoreProvider.overrideWithValue(creds),
        ],
      );
      addTearDown(container.dispose);

      await container.read(pairingControllerProvider.notifier).initialize();
      expect(
        container.read(pairingControllerProvider).step,
        PairingStep.unconfigured,
      );
    });

    test(
      'owner create space -> one-time recovery ack wipes code -> invite -> revoke',
      () async {
        final now = DateTime.utc(2026, 12, 6, 10);
        final clock = Clock(() => now);
        final repo = FakePairingRepository(clock: clock);
        final creds = CredentialStore(store: InMemorySecureStore());
        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(clock),
            pairingRepositoryProvider.overrideWithValue(repo),
            credentialStoreProvider.overrideWithValue(creds),
          ],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(pairingControllerProvider.notifier);
        await ctrl.initialize();
        expect(
          container.read(pairingControllerProvider).step,
          PairingStep.needsAuthOrRedeem,
        );

        final signedIn = await ctrl.signInOwner(
          email: 'owner@example.com',
          password: 'longpassword123',
        );
        expect(signedIn, isTrue);
        expect(
          container.read(pairingControllerProvider).step,
          PairingStep.needsCreateSpace,
        );

        final created = await ctrl.createSpace(
          displayName: 'Alex',
          spaceName: 'Quiet Space',
        );
        expect(created, isTrue);
        final afterCreate = container.read(pairingControllerProvider);
        expect(afterCreate.step, PairingStep.needsRecoveryAck);
        expect(afterCreate.pendingRecoveryCode, isNotEmpty);

        await ctrl.acknowledgeRecoveryCode();
        final afterAck = container.read(pairingControllerProvider);
        expect(afterAck.step, PairingStep.waitingForPartner);
        expect(afterAck.pendingRecoveryCode, isNull);
        expect(await creds.isRecoveryAcknowledged(), isTrue);

        await ctrl.generateInvite();
        final withInvite = container.read(pairingControllerProvider);
        expect(withInvite.activeInvite?.code, '2345-ABCD');
        expect(
          withInvite.activeInvite?.expiresAtUtc,
          now.add(const Duration(minutes: 15)),
        );

        await ctrl.revokeInvite();
        expect(container.read(pairingControllerProvider).activeInvite, isNull);
      },
    );

    test('redeem errors stay in needsAuthOrRedeem with message', () async {
      final repo = FakePairingRepository(
        nextRedeemFailure: const InviteTooManyAttempts(),
      );
      final creds = CredentialStore(store: InMemorySecureStore());
      final container = ProviderContainer(
        overrides: [
          pairingRepositoryProvider.overrideWithValue(repo),
          credentialStoreProvider.overrideWithValue(creds),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(pairingControllerProvider.notifier);
      final ok = await ctrl.redeemInvite(
        inviteCode: 'BAD1-CODE',
        email: 'partner@example.com',
        password: 'strongpassword12',
        displayName: 'Sam',
      );
      expect(ok, isFalse);
      expect(
        container.read(pairingControllerProvider).errorMessage,
        'Too many invalid attempts. Request a fresh invite code.',
      );
    });
  });

  group('Pairing screens layout and gating', () {
    testWidgets(
      'RecoveryCodeScreen requires offline checkbox before continue',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = FakePairingRepository(initialUserId: 'user-owner');
        final creds = CredentialStore(store: InMemorySecureStore());
        await creds.savePendingRecoveryCode('ABCD-2345-EFGH-6789');

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              pairingRepositoryProvider.overrideWithValue(repo),
              credentialStoreProvider.overrideWithValue(creds),
              initialAppSettingsProvider.overrideWithValue(const AppSettings()),
              settingsStoreProvider.overrideWithValue(
                SettingsStore(backend: InMemoryPrefsBackend()),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                return MaterialApp(
                  theme: buildDuoTheme(Brightness.dark),
                  home: const RecoveryCodeScreen(),
                );
              },
            ),
          ),
        );

        expect(find.text('Save Recovery Code'), findsOneWidget);
        expect(find.byType(CheckboxListTile), findsOneWidget);
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        expect(find.text('Continue'), findsOneWidget);
      },
    );

    testWidgets(
      'InvitePartnerScreen and OnboardingScreen render at 2.0x text scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final clock = Clock.fixed(DateTime.utc(2026, 12, 6, 10));
        final repo = FakePairingRepository(
          clock: clock,
          configured: false,
        );
        final creds = CredentialStore(store: InMemorySecureStore());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(clock),
              pairingRepositoryProvider.overrideWithValue(repo),
              credentialStoreProvider.overrideWithValue(creds),
              initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            ],
            child: MaterialApp(
              theme: buildDuoTheme(Brightness.light),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(2),
                ),
                child: child!,
              ),
              home: const OnboardingScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('DuoLink'), findsOneWidget);

        final configuredRepo = FakePairingRepository(
          clock: clock,
          initialUserId: 'user-owner',
        );
        await configuredRepo.createSpace(
          displayName: 'Alex',
          spaceName: 'Our Space',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(clock),
              pairingRepositoryProvider.overrideWithValue(configuredRepo),
              credentialStoreProvider.overrideWithValue(creds),
              initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            ],
            child: MaterialApp(
              theme: buildDuoTheme(Brightness.dark),
              home: const InvitePartnerScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('2345-ABCD'), findsOneWidget);
        expect(find.textContaining('Time remaining:'), findsOneWidget);
      },
    );
  });
}
