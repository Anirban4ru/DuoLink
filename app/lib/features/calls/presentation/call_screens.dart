import 'dart:async';

import 'package:duolink/core/providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_status_pill.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _formatElapsed(DateTime? connectedAtUtc, DateTime nowUtc) {
  if (connectedAtUtc == null) return '00:00';
  final d = nowUtc.difference(connectedAtUtc);
  if (d.isNegative) return '00:00';
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

String _qualityLabel(CallSnapshot snap) {
  final stats = snap.latestStats;
  if (snap.state == CallLifecycleState.reconnecting) return 'Reconnecting…';
  if (stats == null) {
    return snap.state == CallLifecycleState.connected
        ? 'Connected'
        : 'Establishing media…';
  }
  final rtt = stats.rttMs != null
      ? '${stats.rttMs!.round()} ms RTT'
      : 'Measured';
  final path = switch (stats.icePath) {
    IcePathKind.direct => 'Direct',
    IcePathKind.relay => 'Relay',
    IcePathKind.unknown => 'ICE',
  };
  return '$rtt · $path';
}

DuoStatusTone _qualityTone(CallSnapshot snap) {
  if (snap.state == CallLifecycleState.reconnecting) return DuoStatusTone.warn;
  final stats = snap.latestStats;
  if (stats == null) return DuoStatusTone.neutral;
  if ((stats.packetLossPercent ?? 0) > 5 || (stats.rttMs ?? 0) > 350) {
    return DuoStatusTone.warn;
  }
  return DuoStatusTone.ok;
}

/// Ensures tall/2.0x-scaled or landscape call views remain centered when roomy
/// and scroll smoothly without overflow when constrained.
class _CenteredCallScroll extends StatelessWidget {
  const _CenteredCallScroll({
    required this.header,
    required this.center,
    required this.footer,
    required this.padding,
  });

  final Widget? header;
  final Widget center;
  final Widget footer;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - padding.vertical).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              header ?? const SizedBox.shrink(),
              center,
              footer,
            ],
          ),
        ),
      ),
    );
  }
}

/// Incoming full-screen / calm call screen with well-separated Accept & Decline actions.
class IncomingCallScreen extends ConsumerWidget {
  const IncomingCallScreen({
    required this.onAccept,
    required this.onDecline,
    super.key,
  });

  final Future<void> Function() onAccept;
  final Future<void> Function() onDecline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final snap = ref.watch(callControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: _CenteredCallScroll(
          padding: EdgeInsets.all(t.space24),
          header: null,
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.hairline),
                ),
                child: Icon(
                  snap.callType == CallType.video
                      ? LucideIcons.video
                      : LucideIcons.phoneIncoming,
                  size: 32,
                  color: c.accentPrimary,
                ),
              ),
              SizedBox(height: t.space16),
              Text(
                snap.partnerName,
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
              SizedBox(height: t.space8),
              Text(
                snap.callType == CallType.video
                    ? 'Incoming video call'
                    : 'Incoming voice call',
                style: text.bodyLarge?.copyWith(color: c.textSecondary),
              ),
              SizedBox(height: t.space16),
              const DuoStatusPill(
                icon: LucideIcons.shieldCheck,
                label: 'Media encrypted via WebRTC DTLS-SRTP',
                tone: DuoStatusTone.ok,
              ),
            ],
          ),
          footer: Padding(
            padding: EdgeInsets.only(top: t.space24, bottom: t.space16),
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: t.space32,
              runSpacing: t.space16,
              children: <Widget>[
                DuoCallCircleButton(
                  icon: LucideIcons.phoneOff,
                  label: 'Decline',
                  isDestructive: true,
                  size: 64,
                  onPressed: () => unawaited(onDecline()),
                ),
                DuoCallCircleButton(
                  icon: snap.callType == CallType.video
                      ? LucideIcons.video
                      : LucideIcons.phoneCall,
                  label: 'Accept',
                  isConfirm: true,
                  size: 64,
                  onPressed: () => unawaited(onAccept()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Outgoing / ringing / terminal status call screen.
class OutgoingCallScreen extends ConsumerWidget {
  const OutgoingCallScreen({
    required this.onEndOrClose,
    super.key,
  });

  final Future<void> Function() onEndOrClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final snap = ref.watch(callControllerProvider);

    final statusText = switch (snap.state) {
      CallLifecycleState.outgoingRinging => 'Ringing…',
      CallLifecycleState.connecting => 'Connecting…',
      CallLifecycleState.reconnecting => 'Reconnecting…',
      CallLifecycleState.busy => 'Busy',
      CallLifecycleState.declined => 'Call declined',
      CallLifecycleState.noAnswer => 'No answer',
      CallLifecycleState.failed => 'Could not connect',
      CallLifecycleState.ended => 'Call ended',
      _ => 'Preparing call…',
    };

    return Scaffold(
      body: SafeArea(
        child: _CenteredCallScroll(
          padding: EdgeInsets.all(t.space24),
          header: null,
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                snap.callType == CallType.video
                    ? LucideIcons.video
                    : LucideIcons.phoneOutgoing,
                size: 40,
                color: c.accentPrimary,
              ),
              SizedBox(height: t.space16),
              Text(
                snap.partnerName,
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
              SizedBox(height: t.space8),
              Text(
                statusText,
                style: text.bodyLarge?.copyWith(color: c.textSecondary),
              ),
              SizedBox(height: t.space16),
              const DuoStatusPill(
                icon: LucideIcons.shieldCheck,
                label: 'Calls DTLS-SRTP',
                tone: DuoStatusTone.ok,
              ),
            ],
          ),
          footer: Padding(
            padding: EdgeInsets.only(top: t.space24, bottom: t.space16),
            child: DuoCallCircleButton(
              icon: LucideIcons.phoneOff,
              label: snap.isActive ? 'Cancel' : 'Close',
              isDestructive: true,
              size: 64,
              onPressed: () => unawaited(onEndOrClose()),
            ),
          ),
        ),
      ),
    );
  }
}

/// Active 1:1 voice call surface with duration timer, audio routing, and video upgrade.
class ActiveVoiceCallScreen extends ConsumerStatefulWidget {
  const ActiveVoiceCallScreen({
    required this.onEndCall,
    super.key,
  });

  final Future<void> Function() onEndCall;

  @override
  ConsumerState<ActiveVoiceCallScreen> createState() =>
      _ActiveVoiceCallScreenState();
}

class _ActiveVoiceCallScreenState extends ConsumerState<ActiveVoiceCallScreen> {
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _showAudioRouteSheet(AudioRoute current) async {
    final chosen = await showModalBottomSheet<AudioRoute>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(LucideIcons.phone),
              title: const Text('Earpiece'),
              trailing: current == AudioRoute.earpiece
                  ? const Icon(LucideIcons.check)
                  : null,
              onTap: () => Navigator.of(ctx).pop(AudioRoute.earpiece),
            ),
            ListTile(
              leading: const Icon(LucideIcons.volume2),
              title: const Text('Speaker'),
              trailing: current == AudioRoute.speaker
                  ? const Icon(LucideIcons.check)
                  : null,
              onTap: () => Navigator.of(ctx).pop(AudioRoute.speaker),
            ),
            ListTile(
              leading: const Icon(LucideIcons.bluetooth),
              title: const Text('Bluetooth headset'),
              trailing: current == AudioRoute.bluetooth
                  ? const Icon(LucideIcons.check)
                  : null,
              onTap: () => Navigator.of(ctx).pop(AudioRoute.bluetooth),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await ref.read(callControllerProvider.notifier).setAudioRoute(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final snap = ref.watch(callControllerProvider);
    final nowUtc = ref.read(clockProvider).now().toUtc();

    final routeIcon = switch (snap.audioRoute) {
      AudioRoute.speaker => LucideIcons.volume2,
      AudioRoute.bluetooth => LucideIcons.bluetoothConnected,
      AudioRoute.earpiece => LucideIcons.phone,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Voice Call'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Call diagnostics',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: () => GoRouter.maybeOf(context)?.push('/diagnostics'),
            icon: const Icon(LucideIcons.info),
          ),
        ],
      ),
      body: SafeArea(
        child: _CenteredCallScroll(
          padding: EdgeInsets.all(t.space24),
          header: snap.state == CallLifecycleState.reconnecting
              ? const DuoBanner(
                  message: 'Reconnecting media path…',
                  tone: DuoBannerTone.warn,
                  isLiveAnnouncement: true,
                )
              : null,
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                snap.partnerName,
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
              SizedBox(height: t.space8),
              Text(
                _formatElapsed(snap.connectedAtUtc, nowUtc),
                style: text.titleLarge?.copyWith(
                  color: c.textSecondary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              SizedBox(height: t.space16),
              DuoStatusPill(
                icon: LucideIcons.wifi,
                label: _qualityLabel(snap),
                tone: _qualityTone(snap),
              ),
            ],
          ),
          footer: Padding(
            padding: EdgeInsets.only(top: t.space24, bottom: t.space16),
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: t.space16,
              runSpacing: t.space16,
              children: <Widget>[
                DuoCallCircleButton(
                  icon: snap.isMuted ? LucideIcons.micOff : LucideIcons.mic,
                  label: snap.isMuted ? 'Unmute' : 'Mute',
                  isActive: snap.isMuted,
                  onPressed: () => unawaited(
                    ref.read(callControllerProvider.notifier).toggleMute(),
                  ),
                ),
                DuoCallCircleButton(
                  icon: routeIcon,
                  label: 'Audio',
                  isActive: snap.audioRoute != AudioRoute.earpiece,
                  onPressed: () => unawaited(
                    _showAudioRouteSheet(snap.audioRoute),
                  ),
                ),
                DuoCallCircleButton(
                  icon: snap.isCameraEnabled
                      ? LucideIcons.video
                      : LucideIcons.videoOff,
                  label: 'Video',
                  isActive: snap.isCameraEnabled,
                  onPressed: () => unawaited(
                    ref.read(callControllerProvider.notifier).toggleCamera(),
                  ),
                ),
                DuoCallCircleButton(
                  icon: LucideIcons.phoneOff,
                  label: 'End',
                  isDestructive: true,
                  onPressed: () => unawaited(widget.onEndCall()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Active 1:1 video call screen with full-bleed remote surface, draggable PiP preview,
/// auto-hiding controls, audio-first pause banner, and Data Saver rung badge.
class ActiveVideoCallScreen extends ConsumerStatefulWidget {
  const ActiveVideoCallScreen({
    required this.onEndCall,
    super.key,
  });

  final Future<void> Function() onEndCall;

  @override
  ConsumerState<ActiveVideoCallScreen> createState() =>
      _ActiveVideoCallScreenState();
}

class _ActiveVideoCallScreenState extends ConsumerState<ActiveVideoCallScreen> {
  bool _controlsVisible = true;
  Offset _pipOffset = const Offset(16, 16);
  Timer? _tickTimer;
  Timer? _autoHideTimer;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _scheduleAutoHide();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _autoHideTimer?.cancel();
    super.dispose();
  }

  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    _autoHideTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      final snap = ref.read(callControllerProvider);
      if (snap.state == CallLifecycleState.connected &&
          !snap.isVideoPausedForAudio &&
          snap.isCameraEnabled) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleAutoHide();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final snap = ref.watch(callControllerProvider);
    final engine = ref.watch(callEngineProvider);
    final nowUtc = ref.read(clockProvider).now().toUtc();

    final remoteRenderer = engine.remoteRenderer;
    final localRenderer = engine.localRenderer;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          const pipW = 108.0;
          const pipH = 152.0;
          final maxX = (constraints.maxWidth - pipW - 12).clamp(12.0, 2000.0);
          final maxY = (constraints.maxHeight - pipH - 120).clamp(12.0, 2000.0);
          final clampedX = _pipOffset.dx.clamp(12.0, maxX);
          final clampedY = _pipOffset.dy.clamp(68.0, maxY);

          return GestureDetector(
            onTap: _toggleControls,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ColoredBox(
                  color: c.surfaceSunken,
                  child: remoteRenderer is RTCVideoRenderer
                      ? RTCVideoView(
                          remoteRenderer,
                          objectFit:
                              RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        )
                      : Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                LucideIcons.video,
                                size: 42,
                                color: c.textSecondary,
                              ),
                              SizedBox(height: t.space12),
                              Text(
                                snap.partnerName,
                                style: text.titleLarge,
                              ),
                              SizedBox(height: t.space4),
                              Text(
                                snap.isVideoPausedForAudio
                                    ? 'Audio only — protecting voice clarity'
                                    : 'Video stream',
                                style: text.bodyMedium?.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                if (snap.isCameraEnabled && localRenderer is RTCVideoRenderer)
                  Positioned(
                    left: clampedX,
                    top: clampedY,
                    width: pipW,
                    height: pipH,
                    child: GestureDetector(
                      onPanUpdate: (details) {
                        setState(() {
                          _pipOffset = Offset(
                            (_pipOffset.dx + details.delta.dx).clamp(
                              12.0,
                              maxX,
                            ),
                            (_pipOffset.dy + details.delta.dy).clamp(
                              68.0,
                              maxY,
                            ),
                          );
                        });
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(t.radius12),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.surfaceRaised,
                            border: Border.all(color: c.hairline),
                          ),
                          child: RTCVideoView(
                            localRenderer,
                            mirror: snap.isFrontCamera,
                            objectFit: RTCVideoViewObjectFit
                                .RTCVideoViewObjectFitCover,
                          ),
                        ),
                      ),
                    ),
                  ),
                SafeArea(
                  child: Column(
                    children: <Widget>[
                      if (snap.isVideoPausedForAudio)
                        DuoBanner(
                          message:
                              'Video paused to protect audio quality (${snap.activeRung.label}).',
                          tone: DuoBannerTone.warn,
                          actionLabel: 'Resume',
                          isLiveAnnouncement: true,
                          onAction: () => unawaited(
                            ref
                                .read(callControllerProvider.notifier)
                                .resumeVideoAfterPause(),
                          ),
                        )
                      else if (snap.state == CallLifecycleState.reconnecting)
                        const DuoBanner(
                          message: 'Reconnecting call…',
                          tone: DuoBannerTone.warn,
                          isLiveAnnouncement: true,
                        ),
                      if (_controlsVisible)
                        Padding(
                          padding: EdgeInsets.all(t.space12),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: DuoStatusPill(
                                    icon: LucideIcons.wifi,
                                    label:
                                        '${_formatElapsed(snap.connectedAtUtc, nowUtc)} · ${snap.activeRung.label}',
                                    tone: _qualityTone(snap),
                                  ),
                                ),
                              ),
                              SizedBox(width: t.space8),
                              IconButton(
                                tooltip: 'Diagnostics',
                                constraints: BoxConstraints(
                                  minWidth: t.minTapTarget,
                                  minHeight: t.minTapTarget,
                                ),
                                onPressed: () => GoRouter.maybeOf(
                                  context,
                                )?.push('/diagnostics'),
                                icon: const Icon(LucideIcons.info),
                              ),
                            ],
                          ),
                        ),
                      if (_controlsVisible)
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: SingleChildScrollView(
                              child: Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(
                                  horizontal: t.space16,
                                  vertical: t.space16,
                                ),
                                color: c.videoOverlayScrim,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceEvenly,
                                  spacing: t.space12,
                                  runSpacing: t.space12,
                                  children: <Widget>[
                                    DuoCallCircleButton(
                                      icon: snap.isMuted
                                          ? LucideIcons.micOff
                                          : LucideIcons.mic,
                                      label: snap.isMuted ? 'Unmute' : 'Mute',
                                      isActive: snap.isMuted,
                                      onPressed: () {
                                        _scheduleAutoHide();
                                        unawaited(
                                          ref
                                              .read(
                                                callControllerProvider.notifier,
                                              )
                                              .toggleMute(),
                                        );
                                      },
                                    ),
                                    DuoCallCircleButton(
                                      icon: snap.isCameraEnabled
                                          ? LucideIcons.video
                                          : LucideIcons.videoOff,
                                      label: 'Camera',
                                      isActive: snap.isCameraEnabled,
                                      onPressed: () {
                                        _scheduleAutoHide();
                                        unawaited(
                                          ref
                                              .read(
                                                callControllerProvider.notifier,
                                              )
                                              .toggleCamera(),
                                        );
                                      },
                                    ),
                                    DuoCallCircleButton(
                                      icon: LucideIcons.switchCamera,
                                      label: 'Flip',
                                      onPressed: snap.isCameraEnabled
                                          ? () {
                                              _scheduleAutoHide();
                                              unawaited(
                                                ref
                                                    .read(
                                                      callControllerProvider
                                                          .notifier,
                                                    )
                                                    .switchCamera(),
                                              );
                                            }
                                          : null,
                                    ),
                                    DuoCallCircleButton(
                                      icon: snap.dataMode == DataMode.dataSaver
                                          ? LucideIcons.shieldCheck
                                          : LucideIcons.slidersHorizontal,
                                      label: snap.dataMode == DataMode.dataSaver
                                          ? 'Saver On'
                                          : 'Data Mode',
                                      isActive:
                                          snap.dataMode == DataMode.dataSaver,
                                      onPressed: () {
                                        _scheduleAutoHide();
                                        final next =
                                            snap.dataMode == DataMode.dataSaver
                                            ? DataMode.auto
                                            : DataMode.dataSaver;
                                        unawaited(
                                          ref
                                              .read(
                                                callControllerProvider.notifier,
                                              )
                                              .setDataMode(next),
                                        );
                                      },
                                    ),
                                    DuoCallCircleButton(
                                      icon: LucideIcons.phoneOff,
                                      label: 'End',
                                      isDestructive: true,
                                      onPressed: () =>
                                          unawaited(widget.onEndCall()),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
