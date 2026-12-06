import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Outcome of a biometric / device-credential unlock attempt.
enum AppUnlockStatus {
  unlocked,
  cancelled,
  unavailable,
  failed,
}

/// Abstract authenticator wrapper so AppLockNotifier is testable headlessly.
abstract interface class BiometricAuthenticator {
  Future<bool> isSupported();
  Future<AppUnlockStatus> authenticate({required String reason});
}

/// Device implementation using `local_auth` with biometric OR device PIN/pattern fallback.
final class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  LocalAuthBiometricAuthenticator({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<AppUnlockStatus> authenticate({required String reason}) async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return AppUnlockStatus.unavailable;
      final ok = await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
      return ok ? AppUnlockStatus.unlocked : AppUnlockStatus.cancelled;
    } on LocalAuthException catch (e) {
      if (e.code == LocalAuthExceptionCode.userCanceled ||
          e.code == LocalAuthExceptionCode.systemCanceled) {
        return AppUnlockStatus.cancelled;
      }
      if (e.code == LocalAuthExceptionCode.noBiometricsEnrolled ||
          e.code == LocalAuthExceptionCode.noCredentialsSet ||
          e.code ==
              LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable) {
        return AppUnlockStatus.unavailable;
      }
      return AppUnlockStatus.failed;
    } on PlatformException {
      return AppUnlockStatus.failed;
    } on MissingPluginException {
      return kDebugMode
          ? AppUnlockStatus.unlocked
          : AppUnlockStatus.unavailable;
    }
  }
}

/// Deterministic test fake for App Lock unit and widget tests.
final class FakeBiometricAuthenticator implements BiometricAuthenticator {
  FakeBiometricAuthenticator({
    this.supported = true,
    this.nextResult = AppUnlockStatus.unlocked,
  });

  bool supported;
  AppUnlockStatus nextResult;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<AppUnlockStatus> authenticate({required String reason}) async =>
      nextResult;
}
