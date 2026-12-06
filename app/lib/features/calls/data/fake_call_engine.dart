import 'dart:async';

import 'package:duolink/core/failure.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/features/calls/domain/call_engine.dart';
import 'package:duolink/features/calls/domain/call_models.dart';

/// Deterministic headless `CallEngine` double for unit & widget tests.
final class FakeCallEngine implements CallEngine {
  FakeCallEngine({this.permissionDeniedCapability});

  String? permissionDeniedCapability;

  final _outgoing = StreamController<SignalPayload>.broadcast();
  final _connections = StreamController<EngineConnectionEvent>.broadcast();
  final _stats = StreamController<CallStatsSample>.broadcast();

  String? _localUserId;
  bool? lastForceRelay;
  bool isMuted = false;
  bool isVideoEnabled = false;
  bool isFrontCamera = true;
  AudioRoute currentRoute = AudioRoute.earpiece;
  int iceRestartCount = 0;
  final List<VideoRung> appliedRungs = <VideoRung>[];
  final List<SignalPayload> receivedSignals = <SignalPayload>[];

  @override
  Stream<SignalPayload> get outgoingSignals => _outgoing.stream;

  @override
  Stream<EngineConnectionEvent> get connectionEvents => _connections.stream;

  @override
  Stream<CallStatsSample> get statsSamples => _stats.stream;

  @override
  Object? get localRenderer => null;

  @override
  Object? get remoteRenderer => null;

  void emitConnection(EngineConnectionEvent event) {
    if (!_connections.isClosed) _connections.add(event);
  }

  void emitStats(CallStatsSample sample) {
    if (!_stats.isClosed) _stats.add(sample);
  }

  @override
  Future<Result<void, CallFailure>> initialize({
    required String localUserId,
    required bool isCaller,
    required bool enableVideo,
    required List<IceServerConfig> iceServers,
    required bool forceRelay,
  }) async {
    if (permissionDeniedCapability != null) {
      return Err<void, CallFailure>(
        CallPermissionDenied(permissionDeniedCapability!),
      );
    }
    _localUserId = localUserId;
    isVideoEnabled = enableVideo;
    lastForceRelay = forceRelay;
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> startOffer() async {
    _connections.add(EngineConnectionEvent.connecting);
    _outgoing.add(
      SignalPayload(
        type: 'offer',
        senderId: _localUserId ?? 'local',
        sdp: 'fake-offer-sdp',
        sdpType: 'offer',
      ),
    );
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> handleIncomingSignal(
    SignalPayload signal,
  ) async {
    receivedSignals.add(signal);
    if (signal.type == 'offer') {
      _outgoing.add(
        SignalPayload(
          type: 'answer',
          senderId: _localUserId ?? 'local',
          sdp: 'fake-answer-sdp',
          sdpType: 'answer',
        ),
      );
      _connections.add(EngineConnectionEvent.connected);
    } else if (signal.type == 'answer') {
      _connections.add(EngineConnectionEvent.connected);
    }
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> restartIce() async {
    iceRestartCount++;
    _outgoing.add(
      SignalPayload(
        type: 'offer',
        senderId: _localUserId ?? 'local',
        sdp: 'fake-ice-restart-offer-$iceRestartCount',
        sdpType: 'offer',
      ),
    );
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> setMicrophoneMuted({
    required bool muted,
  }) async {
    isMuted = muted;
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> setVideoEnabled({
    required bool enabled,
  }) async {
    isVideoEnabled = enabled;
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> switchCamera() async {
    isFrontCamera = !isFrontCamera;
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> setAudioRoute(AudioRoute route) async {
    currentRoute = route;
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<Result<void, CallFailure>> applyVideoRung(VideoRung rung) async {
    appliedRungs.add(rung);
    isVideoEnabled = rung != VideoRung.r0AudioOnly;
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<void> disposeCall() async {}

  Future<void> closeStreams() async {
    await _outgoing.close();
    await _connections.close();
    await _stats.close();
  }
}
