import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Immutable snapshot of non-secret user preferences.
@immutable
final class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.dataMode = DataMode.auto,
    this.readReceiptsEnabled = true,
    this.typingIndicatorsEnabled = true,
    this.showLockScreenPreview = false,
    this.appLockEnabled = false,
    this.retentionDays,
    this.forceRelayOnly = false,
    this.batteryGuideSeen = false,
  });

  final ThemeMode themeMode;
  final DataMode dataMode;
  final bool readReceiptsEnabled;
  final bool typingIndicatorsEnabled;
  final bool showLockScreenPreview;
  final bool appLockEnabled;
  final int? retentionDays;
  final bool forceRelayOnly;
  final bool batteryGuideSeen;

  AppSettings copyWith({
    ThemeMode? themeMode,
    DataMode? dataMode,
    bool? readReceiptsEnabled,
    bool? typingIndicatorsEnabled,
    bool? showLockScreenPreview,
    bool? appLockEnabled,
    int? retentionDays,
    bool clearRetentionDays = false,
    bool? forceRelayOnly,
    bool? batteryGuideSeen,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      dataMode: dataMode ?? this.dataMode,
      readReceiptsEnabled: readReceiptsEnabled ?? this.readReceiptsEnabled,
      typingIndicatorsEnabled:
          typingIndicatorsEnabled ?? this.typingIndicatorsEnabled,
      showLockScreenPreview:
          showLockScreenPreview ?? this.showLockScreenPreview,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      retentionDays: clearRetentionDays
          ? null
          : (retentionDays ?? this.retentionDays),
      forceRelayOnly: forceRelayOnly ?? this.forceRelayOnly,
      batteryGuideSeen: batteryGuideSeen ?? this.batteryGuideSeen,
    );
  }
}

/// Abstract preference store so tests avoid SharedPreferences platform setup.
abstract interface class KeyValuePrefs {
  Future<String?> getString(String key);
  Future<bool?> getBool(String key);
  Future<int?> getInt(String key);
  Future<void> setString(String key, String value);
  Future<void> setBool(String key, {required bool value});
  Future<void> setInt(String key, int value);
  Future<void> remove(String key);
  Future<void> clear();
}

final class SharedPrefsBackend implements KeyValuePrefs {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<String?> getString(String key) async => (await _prefs).getString(key);

  @override
  Future<bool?> getBool(String key) async => (await _prefs).getBool(key);

  @override
  Future<int?> getInt(String key) async => (await _prefs).getInt(key);

  @override
  Future<void> setString(String key, String value) async =>
      (await _prefs).setString(key, value);

  @override
  Future<void> setBool(String key, {required bool value}) async =>
      (await _prefs).setBool(key, value);

  @override
  Future<void> setInt(String key, int value) async =>
      (await _prefs).setInt(key, value);

  @override
  Future<void> remove(String key) async => (await _prefs).remove(key);

  @override
  Future<void> clear() async => (await _prefs).clear();
}

final class InMemoryPrefsBackend implements KeyValuePrefs {
  final Map<String, Object> _map = <String, Object>{};

  @override
  Future<String?> getString(String key) async => _map[key] as String?;

  @override
  Future<bool?> getBool(String key) async => _map[key] as bool?;

  @override
  Future<int?> getInt(String key) async => _map[key] as int?;

  @override
  Future<void> setString(String key, String value) async => _map[key] = value;

  @override
  Future<void> setBool(String key, {required bool value}) async =>
      _map[key] = value;

  @override
  Future<void> setInt(String key, int value) async => _map[key] = value;

  @override
  Future<void> remove(String key) async => _map.remove(key);

  @override
  Future<void> clear() async => _map.clear();
}

/// Reads and writes typed DuoLink user settings.
class SettingsStore {
  SettingsStore({KeyValuePrefs? backend})
    : _backend = backend ?? SharedPrefsBackend();

  final KeyValuePrefs _backend;

  static const _kTheme = 'duolink.pref.theme_mode';
  static const _kDataMode = 'duolink.pref.data_mode';
  static const _kReadReceipts = 'duolink.pref.read_receipts';
  static const _kTyping = 'duolink.pref.typing_indicators';
  static const _kLockPreview = 'duolink.pref.lock_preview';
  static const _kAppLock = 'duolink.pref.app_lock';
  static const _kRetention = 'duolink.pref.retention_days';
  static const _kForceRelay = 'duolink.pref.force_relay';
  static const _kBatteryGuide = 'duolink.pref.battery_guide_seen';

  Future<AppSettings> load() async {
    final themeRaw = await _backend.getString(_kTheme);
    final dataRaw = await _backend.getString(_kDataMode);
    final readReceipts = await _backend.getBool(_kReadReceipts);
    final typing = await _backend.getBool(_kTyping);
    final lockPreview = await _backend.getBool(_kLockPreview);
    final appLock = await _backend.getBool(_kAppLock);
    final retention = await _backend.getInt(_kRetention);
    final forceRelay = await _backend.getBool(_kForceRelay);
    final batterySeen = await _backend.getBool(_kBatteryGuide);

    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == themeRaw,
        orElse: () => ThemeMode.system,
      ),
      dataMode: DataMode.values.firstWhere(
        (m) => m.name == dataRaw,
        orElse: () => DataMode.auto,
      ),
      readReceiptsEnabled: readReceipts ?? true,
      typingIndicatorsEnabled: typing ?? true,
      showLockScreenPreview: lockPreview ?? false,
      appLockEnabled: appLock ?? false,
      retentionDays: retention,
      forceRelayOnly: forceRelay ?? false,
      batteryGuideSeen: batterySeen ?? false,
    );
  }

  Future<void> save(AppSettings settings) async {
    await _backend.setString(_kTheme, settings.themeMode.name);
    await _backend.setString(_kDataMode, settings.dataMode.name);
    await _backend.setBool(_kReadReceipts, value: settings.readReceiptsEnabled);
    await _backend.setBool(_kTyping, value: settings.typingIndicatorsEnabled);
    await _backend.setBool(
      _kLockPreview,
      value: settings.showLockScreenPreview,
    );
    await _backend.setBool(_kAppLock, value: settings.appLockEnabled);
    if (settings.retentionDays == null) {
      await _backend.remove(_kRetention);
    } else {
      await _backend.setInt(_kRetention, settings.retentionDays!);
    }
    await _backend.setBool(_kForceRelay, value: settings.forceRelayOnly);
    await _backend.setBool(_kBatteryGuide, value: settings.batteryGuideSeen);
  }

  Future<void> clearAll() => _backend.clear();
}
