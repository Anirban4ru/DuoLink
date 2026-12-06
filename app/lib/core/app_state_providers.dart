import 'dart:async';

import 'package:duolink/core/providers.dart';
import 'package:duolink/data/local/app_database.dart';
import 'package:duolink/data/local/chat_local_store.dart';
import 'package:duolink/data/local/settings_store.dart';
import 'package:duolink/data/platform/connectivity_monitor.dart';
import 'package:duolink/data/security/app_lock_service.dart';
import 'package:duolink/data/security/credential_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Holds pre-loaded settings read before `runApp()` so initial theme never flickers.
final initialAppSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

final credentialStoreProvider = Provider<CredentialStore>(
  (ref) => CredentialStore(),
);

final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => SettingsStore(),
);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.persistent();
  ref.onDispose(() {
    unawaited(db.close());
  });
  return db;
});

final chatLocalStoreProvider = Provider<ChatLocalStore>(
  (ref) => ChatLocalStore(ref.watch(appDatabaseProvider)),
);

final connectivityMonitorProvider = Provider<ConnectivityMonitor>(
  (ref) => PlusConnectivityMonitor(),
);

final reachabilityProvider = StreamProvider<NetworkReachability>(
  (ref) => ref.watch(connectivityMonitorProvider).watch(),
);

final biometricAuthenticatorProvider = Provider<BiometricAuthenticator>(
  (ref) => LocalAuthBiometricAuthenticator(),
);

final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

/// Mutable application preferences synced to `SettingsStore`.
class AppSettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(initialAppSettingsProvider);

  SettingsStore get _store => ref.read(settingsStoreProvider);

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _store.save(state);
  }

  Future<void> setReadReceipts({required bool enabled}) async {
    state = state.copyWith(readReceiptsEnabled: enabled);
    await _store.save(state);
  }

  Future<void> setTypingIndicators({required bool enabled}) async {
    state = state.copyWith(typingIndicatorsEnabled: enabled);
    await _store.save(state);
  }

  Future<void> setShowLockScreenPreview({required bool enabled}) async {
    state = state.copyWith(showLockScreenPreview: enabled);
    await _store.save(state);
  }

  Future<void> setAppLockEnabled({required bool enabled}) async {
    state = state.copyWith(appLockEnabled: enabled);
    await _store.save(state);
  }

  Future<void> setRetentionDays(int? days) async {
    state = state.copyWith(
      retentionDays: days,
      clearRetentionDays: days == null,
    );
    await _store.save(state);
  }

  Future<void> setForceRelayOnly({required bool enabled}) async {
    state = state.copyWith(forceRelayOnly: enabled);
    await _store.save(state);
  }

  Future<void> markBatteryGuideSeen() async {
    state = state.copyWith(batteryGuideSeen: true);
    await _store.save(state);
  }

  Future<void> setDataModeName(AppSettings updated) async {
    state = updated;
    await _store.save(state);
  }
}

@immutable
final class AppLockState {
  const AppLockState({
    required this.isLocked,
    this.lastStatus,
    this.isAuthenticating = false,
  });

  final bool isLocked;
  final AppUnlockStatus? lastStatus;
  final bool isAuthenticating;

  AppLockState copyWith({
    bool? isLocked,
    AppUnlockStatus? lastStatus,
    bool? isAuthenticating,
  }) {
    return AppLockState(
      isLocked: isLocked ?? this.isLocked,
      lastStatus: lastStatus ?? this.lastStatus,
      isAuthenticating: isAuthenticating ?? this.isAuthenticating,
    );
  }
}

final appLockProvider = NotifierProvider<AppLockNotifier, AppLockState>(
  AppLockNotifier.new,
);

/// Enforces optional biometric / device-PIN lock on cold launch and resume.
class AppLockNotifier extends Notifier<AppLockState> {
  @override
  AppLockState build() {
    final enabled = ref.watch(
      appSettingsProvider.select((s) => s.appLockEnabled),
    );
    return AppLockState(isLocked: enabled);
  }

  void lockIfEnabled() {
    final enabled = ref.read(appSettingsProvider).appLockEnabled;
    if (enabled && !state.isLocked) {
      state = state.copyWith(isLocked: true);
    }
  }

  Future<AppUnlockStatus> unlock() async {
    if (state.isAuthenticating) {
      return state.lastStatus ?? AppUnlockStatus.cancelled;
    }
    state = state.copyWith(isAuthenticating: true);
    final auth = ref.read(biometricAuthenticatorProvider);
    final result = await auth.authenticate(
      reason: 'Unlock your private DuoLink conversation',
    );
    ref.read(appLoggerProvider).info(
      'security',
      'app_lock.attempt',
      <String, Object?>{
        'status': result.name,
      },
    );
    state = state.copyWith(
      isLocked: result != AppUnlockStatus.unlocked,
      lastStatus: result,
      isAuthenticating: false,
    );
    return result;
  }
}
