import 'dart:async';
import 'dart:ui';

import 'package:duolink/app.dart';
import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/env.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/data/local/settings_store.dart';
import 'package:duolink/data/platform/call_platform_bridge.dart';
import 'package:duolink/data/platform/fcm_gateway.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Bootstraps settings, error reporting, Supabase, FCM gateway, and ProviderScope before `runApp`.
Future<void> bootstrapAndRun() async {
  WidgetsFlutterBinding.ensureInitialized();

  final logger = AppLogger();
  final env = AppEnv.fromDefines();
  final settingsStore = SettingsStore();
  final initialSettings = await settingsStore.load();

  FlutterError.onError = (details) {
    logger.error(
      'flutter',
      'unhandled_flutter_error',
      details.exception,
      details.stack,
      <String, Object?>{'library': details.library},
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    logger.error('dart', 'unhandled_platform_error', error, stack);
    return true;
  };

  if (env.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: env.supabaseUrl,
        publishableKey: env.supabaseAnonKey,
      );
      logger.info('boot', 'supabase.initialized');
    } on Exception catch (e, stack) {
      logger.error('boot', 'supabase.init_failed', e, stack);
    }
  } else {
    logger.warn('boot', 'supabase.not_configured');
  }

  final fcmGateway = FcmGateway(
    env: env,
    logger: logger,
    bridge: MethodChannelCallPlatformBridge(),
  );

  final container = ProviderContainer(
    overrides: [
      appLoggerProvider.overrideWithValue(logger),
      appEnvProvider.overrideWithValue(env),
      settingsStoreProvider.overrideWithValue(settingsStore),
      initialAppSettingsProvider.overrideWithValue(initialSettings),
    ],
  );

  unawaited(
    fcmGateway.initializeSafely(
      onIncomingCall: (invite) => container
          .read(callControllerProvider.notifier)
          .handleIncomingInvite(invite),
    ),
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DuoLinkApp(),
    ),
  );
}
