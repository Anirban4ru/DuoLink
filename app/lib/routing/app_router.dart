import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/design_system/widgets/gallery_screen.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:duolink/features/calls/presentation/call_history_screen.dart';
import 'package:duolink/features/calls/presentation/call_screens.dart';
import 'package:duolink/features/chat/presentation/conversation_screen.dart';
import 'package:duolink/features/diagnostics/presentation/diagnostics_screen.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:duolink/features/pairing/presentation/invite_partner_screen.dart';
import 'package:duolink/features/pairing/presentation/onboarding_screen.dart';
import 'package:duolink/features/pairing/presentation/recovery_code_screen.dart';
import 'package:duolink/features/settings/presentation/app_lock_screen.dart';
import 'package:duolink/features/settings/presentation/devices_sessions_screen.dart';
import 'package:duolink/features/settings/presentation/encryption_disclosure_screen.dart';
import 'package:duolink/features/settings/presentation/permissions_reliability_screen.dart';
import 'package:duolink/features/settings/presentation/settings_privacy_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref
    ..listen<AppLockState>(appLockProvider, (_, _) => refreshNotifier.refresh())
    ..listen<PairingState>(
      pairingControllerProvider,
      (_, _) => refreshNotifier.refresh(),
    )
    ..listen<CallSnapshot>(
      callControllerProvider,
      (_, _) => refreshNotifier.refresh(),
    )
    ..onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final path = state.uri.path;
      final lock = ref.read(appLockProvider);
      if (lock.isLocked) {
        return path == '/lock' ? null : '/lock';
      }
      if (path == '/lock') return '/';

      final pairing = ref.read(pairingControllerProvider);
      if (pairing.step == PairingStep.needsRecoveryAck) {
        return path == '/onboarding/recovery' ? null : '/onboarding/recovery';
      }
      final isSpaceReady =
          pairing.step == PairingStep.paired ||
          pairing.step == PairingStep.waitingForPartner;
      if (!isSpaceReady) {
        if (path == '/onboarding' ||
            path == '/settings/encryption' ||
            (kDebugMode && path == '/debug/gallery')) {
          return null;
        }
        return '/onboarding';
      }

      if (path == '/onboarding' || path == '/onboarding/recovery') {
        return '/';
      }

      final call = ref.read(callControllerProvider);
      if (call.state == CallLifecycleState.incomingRinging) {
        return path == '/calls/incoming' ? null : '/calls/incoming';
      }
      if (call.state == CallLifecycleState.outgoingRinging ||
          call.state == CallLifecycleState.connecting) {
        return path == '/calls/outgoing' ? null : '/calls/outgoing';
      }
      if (call.state == CallLifecycleState.connected ||
          call.state == CallLifecycleState.reconnecting) {
        final target = call.callType == CallType.video
            ? '/calls/video'
            : '/calls/voice';
        if (path != target && path != '/diagnostics') {
          return target;
        }
      }
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/lock',
        builder: (context, state) => const AppLockScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/onboarding/recovery',
        builder: (context, state) => const RecoveryCodeScreen(),
      ),
      GoRoute(
        path: '/invite',
        builder: (context, state) => const InvitePartnerScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => Consumer(
          builder: (ctx, wRef, _) => ConversationScreen(
            onStartCall: (type) => _initiateCall(ctx, wRef, type),
          ),
        ),
      ),
      GoRoute(
        path: '/calls/incoming',
        builder: (context, state) => Consumer(
          builder: (ctx, wRef, _) => IncomingCallScreen(
            onAccept: () async {
              final uid = wRef.read(pairingControllerProvider).userId ?? '';
              await _requestCallPermissions(
                ctx,
                wRef.read(callControllerProvider).callType,
              );
              await wRef
                  .read(callControllerProvider.notifier)
                  .acceptIncomingCall(localUserId: uid);
            },
            onDecline: () async {
              await wRef
                  .read(callControllerProvider.notifier)
                  .declineIncomingCall();
              wRef.read(callControllerProvider.notifier).resetToIdle();
              if (ctx.mounted) ctx.go('/');
            },
          ),
        ),
      ),
      GoRoute(
        path: '/calls/outgoing',
        builder: (context, state) => Consumer(
          builder: (ctx, wRef, _) => OutgoingCallScreen(
            onEndOrClose: () async {
              final ctrl = wRef.read(callControllerProvider.notifier);
              if (wRef.read(callControllerProvider).isActive) {
                await ctrl.endCall();
              }
              ctrl.resetToIdle();
              if (ctx.mounted) ctx.go('/');
            },
          ),
        ),
      ),
      GoRoute(
        path: '/calls/voice',
        builder: (context, state) => Consumer(
          builder: (ctx, wRef, _) => ActiveVoiceCallScreen(
            onEndCall: () async {
              final ctrl = wRef.read(callControllerProvider.notifier);
              await ctrl.endCall();
              ctrl.resetToIdle();
              if (ctx.mounted) ctx.go('/');
            },
          ),
        ),
      ),
      GoRoute(
        path: '/calls/video',
        builder: (context, state) => Consumer(
          builder: (ctx, wRef, _) => ActiveVideoCallScreen(
            onEndCall: () async {
              final ctrl = wRef.read(callControllerProvider.notifier);
              await ctrl.endCall();
              ctrl.resetToIdle();
              if (ctx.mounted) ctx.go('/');
            },
          ),
        ),
      ),
      GoRoute(
        path: '/calls/history',
        builder: (context, state) => Consumer(
          builder: (ctx, wRef, _) => CallHistoryScreen(
            onCallBack: (type) => _initiateCall(ctx, wRef, type),
          ),
        ),
      ),
      GoRoute(
        path: '/diagnostics',
        builder: (context, state) => const DiagnosticsScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPrivacyScreen(),
      ),
      GoRoute(
        path: '/settings/devices',
        builder: (context, state) => const DevicesSessionsScreen(),
      ),
      GoRoute(
        path: '/settings/permissions',
        builder: (context, state) => const PermissionsReliabilityScreen(),
      ),
      GoRoute(
        path: '/settings/encryption',
        builder: (context, state) => const EncryptionDisclosureScreen(),
      ),
      if (kDebugMode)
        GoRoute(
          path: '/debug/gallery',
          builder: (context, state) => Consumer(
            builder: (ctx, wRef, _) => DesignGalleryScreen(
              onToggleBrightness: () {
                final cur = wRef.read(appSettingsProvider).themeMode;
                final next = cur == ThemeMode.dark
                    ? ThemeMode.light
                    : ThemeMode.dark;
                unawaited(
                  wRef.read(appSettingsProvider.notifier).setThemeMode(next),
                );
              },
            ),
          ),
        ),
    ],
  );
});

Future<bool> _requestCallPermissions(
  BuildContext context,
  CallType type,
) async {
  try {
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) return false;
    if (type == CallType.video) {
      final cam = await Permission.camera.request();
      if (!cam.isGranted) return false;
    }
    return true;
  } on Exception {
    return false;
  }
}

Future<void> _initiateCall(
  BuildContext context,
  WidgetRef ref,
  CallType type,
) async {
  final pairing = ref.read(pairingControllerProvider);
  final space = pairing.space;
  final uid = pairing.userId;
  final partner = pairing.partner;
  if (space == null || uid == null || partner == null) return;

  final granted = await _requestCallPermissions(context, type);
  if (!context.mounted) return;
  if (!granted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Microphone${type == CallType.video ? " and camera permissions are" : " permission is"} required to place a call.',
        ),
        action: SnackBarAction(
          label: 'Permissions',
          onPressed: () =>
              GoRouter.maybeOf(context)?.push('/settings/permissions'),
        ),
      ),
    );
    return;
  }

  final myName =
      space.members.where((m) => m.userId == uid).firstOrNull?.displayName ??
      'You';

  final res = await ref
      .read(callControllerProvider.notifier)
      .startOutgoingCall(
        spaceId: space.id,
        callerId: uid,
        myDisplayName: myName,
        partnerUserId: partner.userId,
        partnerName: partner.displayName,
        type: type,
      );
  if (res case Err(:final failure) when context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not start call (${failure.code})')),
    );
  }
}
