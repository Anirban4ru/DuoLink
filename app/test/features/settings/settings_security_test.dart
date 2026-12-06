import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/data/local/app_database.dart';
import 'package:duolink/data/local/chat_local_store.dart';
import 'package:duolink/data/local/settings_store.dart';
import 'package:duolink/data/platform/call_platform_bridge.dart';
import 'package:duolink/data/security/app_lock_service.dart';
import 'package:duolink/data/security/credential_store.dart';
import 'package:duolink/design_system/app_theme.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:duolink/features/pairing/data/pairing_repository.dart';
import 'package:duolink/features/settings/presentation/app_lock_screen.dart';
import 'package:duolink/features/settings/presentation/encryption_disclosure_screen.dart';
import 'package:duolink/features/settings/presentation/permissions_reliability_screen.dart';
import 'package:duolink/features/settings/presentation/settings_privacy_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Security & Settings screens', () {
    test(
      'AppLockNotifier locks on demand and unlocks via authenticator',
      () async {
        final auth = FakeBiometricAuthenticator();
        final container = ProviderContainer(
          overrides: [
            initialAppSettingsProvider.overrideWithValue(
              const AppSettings(appLockEnabled: true),
            ),
            settingsStoreProvider.overrideWithValue(
              SettingsStore(backend: InMemoryPrefsBackend()),
            ),
            biometricAuthenticatorProvider.overrideWithValue(auth),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(appLockProvider).isLocked, isTrue);

        auth.nextResult = AppUnlockStatus.cancelled;
        await container.read(appLockProvider.notifier).unlock();
        expect(container.read(appLockProvider).isLocked, isTrue);

        auth.nextResult = AppUnlockStatus.unlocked;
        await container.read(appLockProvider.notifier).unlock();
        expect(container.read(appLockProvider).isLocked, isFalse);

        container.read(appLockProvider.notifier).lockIfEnabled();
        expect(container.read(appLockProvider).isLocked, isTrue);
      },
    );

    testWidgets(
      'EncryptionDisclosureScreen states honest non-E2EE MVP text behavior',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: buildDuoTheme(Brightness.dark),
            home: const EncryptionDisclosureScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('What Is & Is Not Encrypted'), findsOneWidget);
        expect(
          find.textContaining('NOT end-to-end encrypted'),
          findsOneWidget,
        );
        expect(
          find.textContaining('WebRTC DTLS-SRTP'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PermissionsReliabilityScreen & SettingsPrivacyScreen & AppLockScreen render at 2.0x text',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final db = AppDatabase.memory();
        addTearDown(() async => db.close());

        final overrides = [
          appDatabaseProvider.overrideWithValue(db),
          chatLocalStoreProvider.overrideWithValue(ChatLocalStore(db)),
          pairingRepositoryProvider.overrideWithValue(FakePairingRepository()),
          credentialStoreProvider.overrideWithValue(
            CredentialStore(store: InMemorySecureStore()),
          ),
          callPlatformBridgeProvider.overrideWithValue(
            FakeCallPlatformBridge()..fullScreenAllowed = false,
          ),
          initialAppSettingsProvider.overrideWithValue(const AppSettings()),
          settingsStoreProvider.overrideWithValue(
            SettingsStore(backend: InMemoryPrefsBackend()),
          ),
          biometricAuthenticatorProvider.overrideWithValue(
            FakeBiometricAuthenticator(nextResult: AppUnlockStatus.cancelled),
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: overrides,
            child: MaterialApp(
              theme: buildDuoTheme(Brightness.light),
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(
                  textScaler: const TextScaler.linear(2),
                ),
                child: child!,
              ),
              home: const PermissionsReliabilityScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Permissions & Call Reliability'), findsOneWidget);
        expect(find.textContaining('Force Stop'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: overrides,
            child: MaterialApp(
              theme: buildDuoTheme(Brightness.dark),
              home: const SettingsPrivacyScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Settings & Privacy'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: overrides,
            child: MaterialApp(
              theme: buildDuoTheme(Brightness.dark),
              home: const AppLockScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('DuoLink Locked'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      },
    );
  });
}
