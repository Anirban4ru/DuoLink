import 'dart:async';

import 'package:duolink/core/env.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/data/platform/call_platform_bridge.dart';
import 'package:duolink/data/platform/fcm_background_handler.dart';
import 'package:duolink/features/calls/data/call_signaling_repository.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Manages Firebase Cloud Messaging initialization, token registration, and foreground wake-ups.
final class FcmGateway {
  FcmGateway({
    required this.env,
    required this.logger,
    required this.bridge,
  });

  final AppEnv env;
  final AppLogger logger;
  final CallPlatformBridge bridge;

  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<String>? _tokenRefreshSub;

  bool get isFirebaseInitialized => Firebase.apps.isNotEmpty;

  Future<bool> initializeSafely({
    required void Function(IncomingCallInvite invite) onIncomingCall,
  }) async {
    if (kIsWeb) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(duoLinkFcmBackgroundHandler);

      unawaited(_foregroundSub?.cancel());
      _foregroundSub = FirebaseMessaging.onMessage.listen((msg) {
        _handleForegroundMessage(msg, onIncomingCall);
      });

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _handleForegroundMessage(initial, onIncomingCall);
      }
      return true;
    } on Exception {
      logger.warn('push', 'firebase.unavailable_or_not_configured');
      return false;
    }
  }

  void _handleForegroundMessage(
    RemoteMessage msg,
    void Function(IncomingCallInvite invite) onIncomingCall,
  ) {
    final data = msg.data;
    if (data['type']?.toString() != 'incoming_call') return;
    final callId = data['call_id']?.toString() ?? '';
    final spaceId = data['space_id']?.toString() ?? '';
    final callerId = data['caller_id']?.toString() ?? '';
    if (callId.isEmpty || spaceId.isEmpty || callerId.isEmpty) return;

    onIncomingCall(
      IncomingCallInvite(
        callId: callId,
        spaceId: spaceId,
        callerId: callerId,
        callerName: data['caller_name']?.toString() ?? 'Partner',
        callType: data['call_type']?.toString() == 'video'
            ? CallType.video
            : CallType.voice,
        createdAtUtc: DateTime.now().toUtc(),
      ),
    );
  }

  Future<bool> syncDeviceToken({
    required String spaceId,
    required String userId,
    required String deviceId,
    required String deviceLabel,
  }) async {
    if (!env.isSupabaseConfigured || Firebase.apps.isEmpty) return false;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return false;
      await _upsertToken(
        spaceId: spaceId,
        userId: userId,
        deviceId: deviceId,
        deviceLabel: deviceLabel,
        fcmToken: token,
      );

      unawaited(_tokenRefreshSub?.cancel());
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen(
        (fresh) => unawaited(
          _upsertToken(
            spaceId: spaceId,
            userId: userId,
            deviceId: deviceId,
            deviceLabel: deviceLabel,
            fcmToken: fresh,
          ),
        ),
      );
      return true;
    } on Exception {
      logger.warn('push', 'fcm.token_sync_failed');
      return false;
    }
  }

  Future<void> _upsertToken({
    required String spaceId,
    required String userId,
    required String deviceId,
    required String deviceLabel,
    required String fcmToken,
  }) async {
    await Supabase.instance.client.from('device_tokens').upsert(
      <String, Object?>{
        'space_id': spaceId,
        'user_id': userId,
        'device_id': deviceId,
        'device_label': deviceLabel,
        'platform': 'android',
        'fcm_token': fcmToken,
        'revoked_at': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id,device_id',
    );
    logger.info('push', 'fcm.token_registered');
  }

  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    _foregroundSub = null;
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }
}
