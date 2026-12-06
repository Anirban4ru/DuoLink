import 'dart:async';

import 'package:clock/clock.dart';
import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/data/platform/call_platform_bridge.dart';
import 'package:duolink/data/platform/connectivity_monitor.dart';
import 'package:duolink/features/calls/application/adaptation_policy.dart';
import 'package:duolink/features/calls/data/call_signaling_repository.dart';
import 'package:duolink/features/calls/data/webrtc_call_engine.dart';
import 'package:duolink/features/calls/domain/call_engine.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final callSignalingRepositoryProvider = Provider<CallSignalingRepository>((
  ref,
) {
  final repo = SupabaseCallSignalingRepository(
    env: ref.watch(appEnvProvider),
    logger: ref.watch(appLoggerProvider),
  );
  ref.onDispose(() {
    unawaited(repo.leaveCallChannel());
  });
  return repo;
});

final callEngineProvider = Provider<CallEngine>((ref) {
  final engine = WebRtcCallEngine(
    logger: ref.watch(appLoggerProvider),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(() {
    unawaited(engine.disposeCall());
  });
  return engine;
});

final callPlatformBridgeProvider = Provider<CallPlatformBridge>(
  (ref) => MethodChannelCallPlatformBridge(),
);

@immutable
final class CallDiagnosticsHistory {
  const CallDiagnosticsHistory({this.samples = const <CallStatsSample>[]});
  final List<CallStatsSample> samples;
}

final callDiagnosticsHistoryProvider = Provider<List<CallStatsSample>>((ref) {
  return ref.watch(callControllerProvider.notifier).recentStats;
});

final callControllerProvider = NotifierProvider<CallController, CallSnapshot>(
  CallController.new,
);

/// Manages 1:1 call lifecycle, signaling, ICE restarts, adaptation, and history.
class CallController extends Notifier<CallSnapshot> {
  static const int _maxDiagnosticsHistory = 60;

  late AdaptationPolicy _policy;
  final List<CallStatsSample> _recentStats = <CallStatsSample>[];

  List<CallStatsSample> get recentStats =>
      List<CallStatsSample>.unmodifiable(_recentStats);

  StreamSubscription<IncomingCallInvite>? _ringSub;
  StreamSubscription<SignalPayload>? _signalSub;
  StreamSubscription<SignalPayload>? _engineOutgoingSub;
  StreamSubscription<EngineConnectionEvent>? _engineConnSub;
  StreamSubscription<CallStatsSample>? _statsSub;
  StreamSubscription<NetworkReachability>? _netSub;

  Timer? _ringTimeoutTimer;
  Timer? _iceRestartDebounceTimer;
  Timer? _reconnectFailTimer;

  String? _spaceId;
  String? _localUserId;
  bool _pendingVideo = false;
  IncomingCallInvite? _pendingInvite;

  @override
  CallSnapshot build() {
    _policy = AdaptationPolicy(clock: ref.read(clockProvider));
    final settings = ref.read(appSettingsProvider);

    ref.onDispose(() {
      _cancelCallTimers();
      unawaited(_ringSub?.cancel());
      unawaited(_tearDownStreamsOnly());
    });

    return CallSnapshot(
      dataMode: settings.dataMode,
      forceRelay: settings.forceRelayOnly,
    );
  }

  Clock get _clock => ref.read(clockProvider);
  CallEngine get _engine => ref.read(callEngineProvider);
  CallSignalingRepository get _signaling =>
      ref.read(callSignalingRepositoryProvider);
  CallPlatformBridge get _platform => ref.read(callPlatformBridgeProvider);
  AppLogger get _logger => ref.read(appLoggerProvider);

  void _cancelCallTimers() {
    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = null;
    _iceRestartDebounceTimer?.cancel();
    _iceRestartDebounceTimer = null;
    _reconnectFailTimer?.cancel();
    _reconnectFailTimer = null;
  }

  Future<void> _tearDownStreamsOnly() async {
    await _signalSub?.cancel();
    _signalSub = null;
    await _engineOutgoingSub?.cancel();
    _engineOutgoingSub = null;
    await _engineConnSub?.cancel();
    _engineConnSub = null;
    await _statsSub?.cancel();
    _statsSub = null;
    await _netSub?.cancel();
    _netSub = null;
  }

  void bindSpace({
    required String spaceId,
    required String localUserId,
  }) {
    if (_spaceId == spaceId && _localUserId == localUserId) return;
    _spaceId = spaceId;
    _localUserId = localUserId;
    unawaited(_ringSub?.cancel());
    _ringSub = _signaling
        .subscribeIncomingInvites(
          spaceId: spaceId,
          currentUserId: localUserId,
        )
        .listen(handleIncomingInvite);
  }

  Future<Result<void, CallFailure>> startOutgoingCall({
    required String spaceId,
    required String callerId,
    required String myDisplayName,
    required String partnerUserId,
    required String partnerName,
    required CallType type,
  }) async {
    if (state.isActive) {
      return const Err<void, CallFailure>(CallAlreadyActive());
    }

    _spaceId = spaceId;
    _localUserId = callerId;
    _recentStats.clear();
    final settings = ref.read(appSettingsProvider);
    final videoRequested = type == CallType.video;
    _pendingVideo = videoRequested;
    _policy.reset(settings.dataMode, videoRequested: videoRequested);

    final iceRes = await _signaling.fetchIceServers(
      forceRelay: settings.forceRelayOnly,
    );
    final iceServers = switch (iceRes) {
      Ok(:final value) => value,
      Err(:final failure) => () {
        state = state.copyWith(
          state: CallLifecycleState.failed,
          failureCode: failure.code,
        );
        return null;
      }(),
    };
    if (iceServers == null) {
      return Err<void, CallFailure>(
        (iceRes as Err<List<IceServerConfig>, CallFailure>).failure,
      );
    }

    final createRes = await _signaling.createOutgoingCall(
      spaceId: spaceId,
      callerId: callerId,
      callerName: myDisplayName,
      calleeId: partnerUserId,
      callType: type,
    );
    final callId = switch (createRes) {
      Ok(:final value) => value,
      Err(:final failure) => () {
        state = state.copyWith(
          state: CallLifecycleState.failed,
          failureCode: failure.code,
        );
        return null;
      }(),
    };
    if (callId == null) {
      return Err<void, CallFailure>(
        (createRes as Err<String, CallFailure>).failure,
      );
    }

    final initRes = await _engine.initialize(
      localUserId: callerId,
      isCaller: true,
      enableVideo: videoRequested,
      iceServers: iceServers,
      forceRelay: settings.forceRelayOnly,
    );
    if (initRes case Err(:final failure)) {
      await _signaling.updateCallState(
        callId: callId,
        state: CallLifecycleState.failed,
        endedAtUtc: _clock.now().toUtc(),
        endReason: failure.code,
      );
      state = state.copyWith(
        state: CallLifecycleState.failed,
        failureCode: failure.code,
      );
      return initRes;
    }

    await _engine.applyVideoRung(_policy.currentRung);

    final now = _clock.now().toUtc();
    state = CallSnapshot(
      callId: callId,
      partnerName: partnerName,
      callType: type,
      state: CallLifecycleState.outgoingRinging,
      isCaller: true,
      startedAtUtc: now,
      isCameraEnabled:
          videoRequested && _policy.currentRung != VideoRung.r0AudioOnly,
      audioRoute: videoRequested ? AudioRoute.speaker : AudioRoute.earpiece,
      activeRung: _policy.currentRung,
      dataMode: settings.dataMode,
      forceRelay: settings.forceRelayOnly,
    );
    await _engine.setAudioRoute(state.audioRoute);

    await _attachCallStreams(
      callId: callId,
      localUserId: callerId,
    );

    unawaited(
      _platform.startOngoingCallService(
        callId: callId,
        partnerName: partnerName,
        isVideo: videoRequested,
      ),
    );

    await _engine.startOffer();

    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = Timer(const Duration(seconds: 45), () {
      if (state.state == CallLifecycleState.outgoingRinging) {
        unawaited(_finishCall(CallLifecycleState.noAnswer, 'no_answer'));
      }
    });

    return const Ok<void, CallFailure>(null);
  }

  /// Surfaces an incoming call from realtime broadcast or high-priority FCM push.
  void handleIncomingInvite(IncomingCallInvite invite) {
    if (state.isActive) {
      // Single 1:1 call invariant: immediately notify caller that line is busy.
      if (state.callId != invite.callId) {
        unawaited(
          _signaling.updateCallState(
            callId: invite.callId,
            state: CallLifecycleState.busy,
            endedAtUtc: _clock.now().toUtc(),
            endReason: 'busy',
          ),
        );
      }
      return;
    }

    _pendingInvite = invite;
    _spaceId = invite.spaceId;
    final settings = ref.read(appSettingsProvider);
    _pendingVideo = invite.callType == CallType.video;
    _policy.reset(settings.dataMode, videoRequested: _pendingVideo);

    state = CallSnapshot(
      callId: invite.callId,
      partnerName: invite.callerName,
      callType: invite.callType,
      state: CallLifecycleState.incomingRinging,
      startedAtUtc: invite.createdAtUtc,
      activeRung: _policy.currentRung,
      dataMode: settings.dataMode,
      forceRelay: settings.forceRelayOnly,
      audioRoute: _pendingVideo ? AudioRoute.speaker : AudioRoute.earpiece,
    );

    // Subscribe immediately to pre-accept offers/ICE/cancel signals on call channel.
    final uid = _localUserId;
    if (uid != null) {
      unawaited(
        _signaling
            .joinCallChannel(invite.callId)
            .first
            .then(_onRemoteSignal)
            .catchError((Object _) {}),
      );
    }
  }

  Future<Result<void, CallFailure>> acceptIncomingCall({
    required String localUserId,
  }) async {
    final invite = _pendingInvite;
    final callId = state.callId;
    if (state.state != CallLifecycleState.incomingRinging ||
        callId == null ||
        invite == null) {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }

    _localUserId = localUserId;
    _recentStats.clear();
    final settings = ref.read(appSettingsProvider);
    final videoRequested = invite.callType == CallType.video;
    _pendingVideo = videoRequested;
    _policy.reset(settings.dataMode, videoRequested: videoRequested);

    state = state.copyWith(state: CallLifecycleState.connecting);

    final iceRes = await _signaling.fetchIceServers(
      forceRelay: settings.forceRelayOnly,
    );
    final iceServers = switch (iceRes) {
      Ok(:final value) => value,
      Err(:final failure) => () {
        unawaited(_finishCall(CallLifecycleState.failed, failure.code));
        return null;
      }(),
    };
    if (iceServers == null) {
      return Err<void, CallFailure>(
        (iceRes as Err<List<IceServerConfig>, CallFailure>).failure,
      );
    }

    final initRes = await _engine.initialize(
      localUserId: localUserId,
      isCaller: false,
      enableVideo: videoRequested,
      iceServers: iceServers,
      forceRelay: settings.forceRelayOnly,
    );
    if (initRes case Err(:final failure)) {
      await _finishCall(CallLifecycleState.failed, failure.code);
      return initRes;
    }

    await _engine.applyVideoRung(_policy.currentRung);
    await _engine.setAudioRoute(state.audioRoute);
    await _attachCallStreams(callId: callId, localUserId: localUserId);
    await _signaling.updateCallState(
      callId: callId,
      state: CallLifecycleState.connecting,
    );
    unawaited(
      _platform.startOngoingCallService(
        callId: callId,
        partnerName: state.partnerName,
        isVideo: videoRequested,
      ),
    );
    unawaited(_platform.dismissIncomingCallNotification());

    state = state.copyWith(
      isCameraEnabled:
          videoRequested && _policy.currentRung != VideoRung.r0AudioOnly,
      activeRung: _policy.currentRung,
    );

    return const Ok<void, CallFailure>(null);
  }

  Future<void> declineIncomingCall() async {
    final callId = state.callId;
    final uid = _localUserId ?? 'local';
    if (callId == null) return;
    await _signaling.sendSignal(
      callId: callId,
      payload: SignalPayload(type: 'decline', senderId: uid),
    );
    unawaited(_platform.dismissIncomingCallNotification());
    await _finishCall(CallLifecycleState.declined, 'declined');
  }

  Future<void> endCall() async {
    final callId = state.callId;
    final uid = _localUserId ?? 'local';
    if (callId != null && state.isActive) {
      await _signaling.sendSignal(
        callId: callId,
        payload: SignalPayload(type: 'hangup', senderId: uid),
      );
    }
    await _finishCall(CallLifecycleState.ended, 'hangup');
  }

  Future<void> _attachCallStreams({
    required String callId,
    required String localUserId,
  }) async {
    await _tearDownStreamsOnly();

    _engineOutgoingSub = _engine.outgoingSignals.listen((signal) {
      unawaited(_signaling.sendSignal(callId: callId, payload: signal));
    });

    _engineConnSub = _engine.connectionEvents.listen(_onEngineConnection);
    _statsSub = _engine.statsSamples.listen(_onStatsSample);

    _signalSub = _signaling.joinCallChannel(callId).listen(_onRemoteSignal);

    _netSub = ref.read(connectivityMonitorProvider).watch().listen((net) {
      if (net == NetworkReachability.online &&
          (state.state == CallLifecycleState.reconnecting ||
              state.state == CallLifecycleState.connected)) {
        _logger.info('calls', 'network.recovered_restart_ice');
        unawaited(_engine.restartIce());
      }
    });
  }

  void _onRemoteSignal(SignalPayload signal) {
    if (signal.senderId == _localUserId) return;
    switch (signal.type) {
      case 'hangup':
        unawaited(_finishCall(CallLifecycleState.ended, 'remote_hangup'));
      case 'decline':
        unawaited(_finishCall(CallLifecycleState.declined, 'remote_declined'));
      case 'busy':
        unawaited(_finishCall(CallLifecycleState.busy, 'remote_busy'));
      default:
        _ringTimeoutTimer?.cancel();
        if (state.state == CallLifecycleState.outgoingRinging) {
          state = state.copyWith(state: CallLifecycleState.connecting);
        }
        unawaited(_engine.handleIncomingSignal(signal));
    }
  }

  void _onEngineConnection(EngineConnectionEvent event) {
    switch (event) {
      case EngineConnectionEvent.connecting:
        if (state.state == CallLifecycleState.outgoingRinging) {
          state = state.copyWith(state: CallLifecycleState.connecting);
        }
      case EngineConnectionEvent.connected:
        _ringTimeoutTimer?.cancel();
        _iceRestartDebounceTimer?.cancel();
        _reconnectFailTimer?.cancel();
        final connectedAt = state.connectedAtUtc ?? _clock.now().toUtc();
        state = state.copyWith(
          state: CallLifecycleState.connected,
          connectedAtUtc: connectedAt,
        );
        final callId = state.callId;
        if (callId != null) {
          unawaited(
            _signaling.updateCallState(
              callId: callId,
              state: CallLifecycleState.connected,
              connectedAtUtc: connectedAt,
            ),
          );
        }
      case EngineConnectionEvent.disconnected:
        if (!state.isActive) return;
        state = state.copyWith(state: CallLifecycleState.reconnecting);
        _iceRestartDebounceTimer?.cancel();
        _iceRestartDebounceTimer = Timer(const Duration(seconds: 3), () {
          if (state.state == CallLifecycleState.reconnecting) {
            unawaited(_engine.restartIce());
          }
        });
        _reconnectFailTimer?.cancel();
        _reconnectFailTimer = Timer(const Duration(seconds: 30), () {
          if (state.state == CallLifecycleState.reconnecting) {
            unawaited(_finishCall(CallLifecycleState.failed, 'ice_timeout'));
          }
        });
      case EngineConnectionEvent.failed:
        unawaited(_finishCall(CallLifecycleState.failed, 'ice_failed'));
      case EngineConnectionEvent.closed:
        if (state.isActive) {
          unawaited(_finishCall(CallLifecycleState.ended, 'closed'));
        }
    }
  }

  void _onStatsSample(CallStatsSample sample) {
    _recentStats.add(sample);
    if (_recentStats.length > _maxDiagnosticsHistory) {
      _recentStats.removeAt(0);
    }

    final decision = _policy.evaluate(
      mode: state.dataMode,
      videoRequested: _pendingVideo,
      sample: sample,
    );

    if (decision.targetRung != state.activeRung ||
        decision.pauseVideoForAudio != state.isVideoPausedForAudio) {
      _logger.info('calls', 'adaptation.rung_changed', <String, Object?>{
        'from': state.activeRung.name,
        'to': decision.targetRung.name,
        'reason': decision.reason,
        'paused_for_audio': decision.pauseVideoForAudio,
      });
      unawaited(_engine.applyVideoRung(decision.targetRung));
    }

    state = state.copyWith(
      latestStats: sample,
      activeRung: decision.targetRung,
      isVideoPausedForAudio: decision.pauseVideoForAudio,
      isCameraEnabled:
          _pendingVideo &&
          !decision.pauseVideoForAudio &&
          decision.targetRung != VideoRung.r0AudioOnly,
    );
  }

  Future<void> toggleMute() async {
    final next = !state.isMuted;
    await _engine.setMicrophoneMuted(muted: next);
    state = state.copyWith(isMuted: next);
  }

  Future<void> toggleCamera() async {
    final next = !state.isCameraEnabled;
    _pendingVideo = next;
    _policy.reset(state.dataMode, videoRequested: next);
    await _engine.applyVideoRung(_policy.currentRung);
    await _engine.setVideoEnabled(enabled: next);
    state = state.copyWith(
      isCameraEnabled: next && _policy.currentRung != VideoRung.r0AudioOnly,
      isVideoPausedForAudio: false,
      activeRung: _policy.currentRung,
    );
  }

  Future<void> switchCamera() async {
    await _engine.switchCamera();
    state = state.copyWith(isFrontCamera: !state.isFrontCamera);
  }

  Future<void> setAudioRoute(AudioRoute route) async {
    await _engine.setAudioRoute(route);
    state = state.copyWith(audioRoute: route);
  }

  Future<void> setDataMode(DataMode mode) async {
    await ref
        .read(appSettingsProvider.notifier)
        .setDataModeName(
          ref.read(appSettingsProvider).copyWith(dataMode: mode),
        );
    _policy.reset(mode, videoRequested: _pendingVideo);
    await _engine.applyVideoRung(_policy.currentRung);
    state = state.copyWith(
      dataMode: mode,
      activeRung: _policy.currentRung,
      isCameraEnabled:
          _pendingVideo && _policy.currentRung != VideoRung.r0AudioOnly,
      isVideoPausedForAudio: false,
    );
  }

  Future<void> resumeVideoAfterPause() async {
    _pendingVideo = true;
    final d = _policy.resumeVideo(state.dataMode);
    await _engine.applyVideoRung(d.targetRung);
    state = state.copyWith(
      isVideoPausedForAudio: false,
      isCameraEnabled: true,
      activeRung: d.targetRung,
    );
  }

  Future<void> triggerManualIceRestart() => _engine.restartIce();

  Future<void> _finishCall(
    CallLifecycleState outcome,
    String reason,
  ) async {
    _cancelCallTimers();
    await _tearDownStreamsOnly();

    final callId = state.callId;
    final spaceId = _spaceId;
    final endedAt = _clock.now().toUtc();
    final bytes = state.latestStats?.bytesUsedTotal ?? 0;

    if (callId != null) {
      await _signaling.updateCallState(
        callId: callId,
        state: outcome,
        endedAtUtc: endedAt,
        endReason: reason,
      );
      await _signaling.leaveCallChannel();

      if (spaceId != null) {
        await ref
            .read(chatLocalStoreProvider)
            .upsertCallRecord(
              spaceId: spaceId,
              record: CallHistoryRecord(
                callId: callId,
                callType: state.callType,
                isOutgoing: state.isCaller,
                outcome: outcome,
                startedAtUtc: state.startedAtUtc ?? endedAt,
                connectedAtUtc: state.connectedAtUtc,
                endedAtUtc: endedAt,
                bytesUsed: bytes,
              ),
            );
      }
    }

    await _engine.disposeCall();
    await _platform.stopOngoingCallService();
    _pendingInvite = null;

    state = state.copyWith(
      state: outcome,
      failureCode: outcome == CallLifecycleState.failed ? reason : null,
    );
  }

  void resetToIdle() {
    if (!state.isActive) {
      state = CallSnapshot(
        dataMode: ref.read(appSettingsProvider).dataMode,
        forceRelay: ref.read(appSettingsProvider).forceRelayOnly,
      );
    }
  }
}
