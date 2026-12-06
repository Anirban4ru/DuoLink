import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/data/platform/fcm_gateway.dart';
import 'package:duolink/design_system/app_theme.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:duolink/routing/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final fcmGatewayProvider = Provider<FcmGateway>((ref) {
  final gateway = FcmGateway(
    env: ref.watch(appEnvProvider),
    logger: ref.watch(appLoggerProvider),
    bridge: ref.watch(callPlatformBridgeProvider),
  );
  ref.onDispose(() {
    unawaited(gateway.dispose());
  });
  return gateway;
});

/// Root DuoLink MaterialApp.router wired to live light/dark themes, AppLock, and Pairing.
class DuoLinkApp extends ConsumerStatefulWidget {
  const DuoLinkApp({super.key});

  @override
  ConsumerState<DuoLinkApp> createState() => _DuoLinkAppState();
}

class _DuoLinkAppState extends ConsumerState<DuoLinkApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(_bootstrapSession).ignore();
  }

  Future<void> _bootstrapSession() async {
    await ref.read(pairingControllerProvider.notifier).initialize();
    await _bindActiveSpaceServices();
  }

  Future<void> _bindActiveSpaceServices() async {
    final pairing = ref.read(pairingControllerProvider);
    final spaceId = pairing.space?.id;
    final uid = pairing.userId;
    if (spaceId == null || uid == null) return;

    ref
        .read(callControllerProvider.notifier)
        .bindSpace(spaceId: spaceId, localUserId: uid);

    final deviceId = await ref
        .read(credentialStoreProvider)
        .getOrCreateDeviceId();
    unawaited(
      ref
          .read(fcmGatewayProvider)
          .syncDeviceToken(
            spaceId: spaceId,
            userId: uid,
            deviceId: deviceId,
            deviceLabel: 'Android Device',
          ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(appLockProvider.notifier).lockIfEnabled();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PairingState>(pairingControllerProvider, (prev, next) {
      if (prev?.space?.id != next.space?.id && next.space != null) {
        unawaited(_bindActiveSpaceServices());
      }
    });

    final settings = ref.watch(appSettingsProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'DuoLink',
      debugShowCheckedModeBanner: false,
      theme: buildDuoTheme(Brightness.light),
      darkTheme: buildDuoTheme(Brightness.dark),
      themeMode: settings.themeMode,
      routerConfig: router,
    );
  }
}
