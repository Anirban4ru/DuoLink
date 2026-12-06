import 'package:duolink/data/platform/call_platform_bridge.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Top-level background FCM handler executed in its own Dart isolate.
/// Must process data-only high-priority wake-ups without message bodies or secrets.
@pragma('vm:entry-point')
Future<void> duoLinkFcmBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } on Exception {
    return;
  }

  final data = message.data;
  final type = data['type']?.toString();

  if (type == 'incoming_call') {
    final callId = data['call_id']?.toString() ?? '';
    final callerName = data['caller_name']?.toString() ?? 'Partner';
    final isVideo = data['call_type']?.toString() == 'video';
    if (callId.isNotEmpty) {
      await MethodChannelCallPlatformBridge().showIncomingCallNotification(
        callId: callId,
        callerName: callerName,
        isVideo: isVideo,
      );
    }
    return;
  }

  if (type == 'new_message') {
    final fln = FlutterLocalNotificationsPlugin();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await fln.initialize(
      settings: const InitializationSettings(android: androidInit),
    );
    await fln.show(
      id: 1002,
      title: 'DuoLink',
      body: 'New message',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'duolink_messages',
          'Messages',
          channelDescription: 'Private two-person messages',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
      ),
    );
  }
}
