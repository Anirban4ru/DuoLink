import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// Abstraction over encrypted key-value storage so tests never require platform channels.
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
}

/// Production Android Keystore-backed implementation using flutter_secure_storage.
final class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// Deterministic in-memory secure store for unit and widget tests.
final class InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }
}

/// Manages local identity, active space binding, and one-time recovery code visibility.
class CredentialStore {
  CredentialStore({SecureKeyValueStore? store})
    : _store = store ?? FlutterSecureKeyValueStore();

  final SecureKeyValueStore _store;
  static const Uuid _uuid = Uuid();

  static const _kDeviceId = 'duolink.device_id';
  static const _kSpaceId = 'duolink.space_id';
  static const _kUserId = 'duolink.user_id';
  static const _kPartnerUserId = 'duolink.partner_user_id';
  static const _kPartnerName = 'duolink.partner_name';
  static const _kMyName = 'duolink.my_name';
  static const _kRole = 'duolink.role';
  static const _kPendingRecoveryCode = 'duolink.pending_recovery_code';
  static const _kRecoveryAcked = 'duolink.recovery_acked';
  static const _kDemoAuthEmail = 'duolink.auth_email';

  Future<String> getOrCreateDeviceId() async {
    final existing = await _store.read(_kDeviceId);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = _uuid.v4();
    await _store.write(_kDeviceId, created);
    return created;
  }

  Future<String?> readSpaceId() => _store.read(_kSpaceId);
  Future<String?> readUserId() => _store.read(_kUserId);
  Future<String?> readPartnerUserId() => _store.read(_kPartnerUserId);
  Future<String?> readPartnerName() => _store.read(_kPartnerName);
  Future<String?> readMyName() => _store.read(_kMyName);
  Future<String?> readRole() => _store.read(_kRole);
  Future<String?> readPendingRecoveryCode() =>
      _store.read(_kPendingRecoveryCode);
  Future<String?> readAuthEmail() => _store.read(_kDemoAuthEmail);

  Future<bool> isRecoveryAcknowledged() async =>
      (await _store.read(_kRecoveryAcked)) == 'true';

  Future<void> saveAuthEmail(String email) =>
      _store.write(_kDemoAuthEmail, email);

  Future<void> saveSpaceBinding({
    required String spaceId,
    required String userId,
    required String role,
    required String myName,
    String? partnerUserId,
    String? partnerName,
  }) async {
    await _store.write(_kSpaceId, spaceId);
    await _store.write(_kUserId, userId);
    await _store.write(_kRole, role);
    await _store.write(_kMyName, myName);
    if (partnerUserId != null) {
      await _store.write(_kPartnerUserId, partnerUserId);
    }
    if (partnerName != null) {
      await _store.write(_kPartnerName, partnerName);
    }
  }

  Future<void> savePendingRecoveryCode(String code) async {
    await _store.write(_kPendingRecoveryCode, code);
    await _store.write(_kRecoveryAcked, 'false');
  }

  /// Clears the one-time recovery code from device storage once saved offline.
  Future<void> acknowledgeRecoveryCode() async {
    await _store.delete(_kPendingRecoveryCode);
    await _store.write(_kRecoveryAcked, 'true');
  }

  Future<void> clearSpaceBinding() async {
    await _store.delete(_kSpaceId);
    await _store.delete(_kPartnerUserId);
    await _store.delete(_kPartnerName);
    await _store.delete(_kRole);
    await _store.delete(_kPendingRecoveryCode);
    await _store.delete(_kRecoveryAcked);
  }

  Future<void> wipeAll() => _store.deleteAll();
}
