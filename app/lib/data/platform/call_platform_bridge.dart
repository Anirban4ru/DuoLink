import 'package:flutter/services.dart';

/// Platform bridge to Android CallForegroundService, CallStyle incoming UI, and OS reliability settings.
abstract interface class CallPlatformBridge {
  Future<bool> startOngoingCallService({
    required String callId,
    required String partnerName,
    required bool isVideo,
  });

  Future<void> stopOngoingCallService();

  Future<bool> showIncomingCallNotification({
    required String callId,
    required String callerName,
    required bool isVideo,
  });

  Future<void> dismissIncomingCallNotification();

  Future<bool> canUseFullScreenIntent();

  Future<void> openFullScreenIntentSettings();

  Future<void> openBatteryOptimizationSettings();

  Future<void> openAppNotificationSettings();
}

/// MethodChannel implementation backed by native Kotlin on Android; safe no-op elsewhere.
final class MethodChannelCallPlatformBridge implements CallPlatformBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.duolink/call_platform',
  );

  @override
  Future<bool> startOngoingCallService({
    required String callId,
    required String partnerName,
    required bool isVideo,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'startCallService',
        <String, Object?>{
          'callId': callId,
          'partnerName': partnerName,
          'isVideo': isVideo,
        },
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> stopOngoingCallService() async {
    try {
      await _channel.invokeMethod<void>('stopCallService');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<bool> showIncomingCallNotification({
    required String callId,
    required String callerName,
    required bool isVideo,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'showIncomingCallNotification',
        <String, Object?>{
          'callId': callId,
          'callerName': callerName,
          'isVideo': isVideo,
        },
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> dismissIncomingCallNotification() async {
    try {
      await _channel.invokeMethod<void>('dismissIncomingCallNotification');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<bool> canUseFullScreenIntent() async {
    try {
      return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ??
          true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Future<void> openFullScreenIntentSettings() async {
    try {
      await _channel.invokeMethod<void>('openFullScreenIntentSettings');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _channel.invokeMethod<void>('openBatteryOptimizationSettings');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<void> openAppNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppNotificationSettings');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}

/// Deterministic test fake tracking Android call platform calls.
final class FakeCallPlatformBridge implements CallPlatformBridge {
  bool serviceRunning = false;
  bool incomingVisible = false;
  bool fullScreenAllowed = true;

  @override
  Future<bool> startOngoingCallService({
    required String callId,
    required String partnerName,
    required bool isVideo,
  }) async {
    serviceRunning = true;
    return true;
  }

  @override
  Future<void> stopOngoingCallService() async {
    serviceRunning = false;
  }

  @override
  Future<bool> showIncomingCallNotification({
    required String callId,
    required String callerName,
    required bool isVideo,
  }) async {
    incomingVisible = true;
    return true;
  }

  @override
  Future<void> dismissIncomingCallNotification() async {
    incomingVisible = false;
  }

  @override
  Future<bool> canUseFullScreenIntent() async => fullScreenAllowed;

  @override
  Future<void> openFullScreenIntentSettings() async {}

  @override
  Future<void> openBatteryOptimizationSettings() async {}

  @override
  Future<void> openAppNotificationSettings() async {}
}
