import 'dart:async';

import 'package:clock/clock.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/features/calls/domain/call_engine.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

/// Live `flutter_webrtc` 1:1 PeerConnection, perfect negotiation, and 1 Hz stats engine.
/// Never logs raw SDP bodies, ICE candidate strings, or TURN secrets.
final class WebRtcCallEngine implements CallEngine {
  WebRtcCallEngine({
    required this.logger,
    Clock? clock,
  }) : _clock = clock ?? const Clock();

  final AppLogger logger;
  final Clock _clock;

  final _outgoingSignals = StreamController<SignalPayload>.broadcast();
  final _connectionEvents = StreamController<EngineConnectionEvent>.broadcast();
  final _statsSamples = StreamController<CallStatsSample>.broadcast();

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  RTCVideoRenderer? _localRenderer;
  RTCVideoRenderer? _remoteRenderer;
  Timer? _statsTimer;

  String? _localUserId;
  bool _isPolite = true;
  bool _makingOffer = false;
  bool _ignoreOffer = false;

  int? _prevBytesTotal;
  DateTime? _prevStatsAt;

  @override
  Stream<SignalPayload> get outgoingSignals => _outgoingSignals.stream;

  @override
  Stream<EngineConnectionEvent> get connectionEvents =>
      _connectionEvents.stream;

  @override
  Stream<CallStatsSample> get statsSamples => _statsSamples.stream;

  @override
  Object? get localRenderer => _localRenderer;

  @override
  Object? get remoteRenderer => _remoteRenderer;

  @override
  Future<Result<void, CallFailure>> initialize({
    required String localUserId,
    required bool isCaller,
    required bool enableVideo,
    required List<IceServerConfig> iceServers,
    required bool forceRelay,
  }) async {
    _localUserId = localUserId;
    _isPolite = !isCaller;
    _prevBytesTotal = null;
    _prevStatsAt = null;

    final micGranted = await Permission.microphone.isGranted;
    if (!micGranted) {
      return const Err<void, CallFailure>(CallPermissionDenied('microphone'));
    }
    if (enableVideo && !await Permission.camera.isGranted) {
      return const Err<void, CallFailure>(CallPermissionDenied('camera'));
    }

    try {
      final localRenderer = RTCVideoRenderer();
      final remoteRenderer = RTCVideoRenderer();
      await localRenderer.initialize();
      await remoteRenderer.initialize();
      _localRenderer = localRenderer;
      _remoteRenderer = remoteRenderer;

      final stream = await navigator.mediaDevices.getUserMedia(
        <String, dynamic>{
          'audio': <String, dynamic>{
            'echoCancellation': true,
            'noiseSuppression': true,
            'autoGainControl': true,
          },
          'video': enableVideo
              ? <String, dynamic>{
                  'facingMode': 'user',
                  'width': <String, dynamic>{'ideal': 1280},
                  'height': <String, dynamic>{'ideal': 720},
                  'frameRate': <String, dynamic>{'ideal': 24, 'max': 30},
                }
              : false,
        },
      );
      _localStream = stream;
      localRenderer.srcObject = stream;

      final pc = await createPeerConnection(<String, dynamic>{
        'iceServers': iceServers
            .map(
              (s) => <String, Object?>{
                'urls': s.urls,
                if (s.username != null) 'username': s.username,
                if (s.credential != null) 'credential': s.credential,
              },
            )
            .toList(growable: false),
        'iceTransportPolicy': forceRelay ? 'relay' : 'all',
        'sdpSemantics': 'unified-plan',
      });
      _pc = pc;

      for (final track in stream.getTracks()) {
        await pc.addTrack(track, stream);
      }

      pc
        ..onIceCandidate = (candidate) {
          final candStr = candidate.candidate;
          if (candStr == null || candStr.isEmpty) return;
          _outgoingSignals.add(
            SignalPayload(
              type: 'ice',
              senderId: localUserId,
              candidate: candStr,
              sdpMid: candidate.sdpMid,
              sdpMLineIndex: candidate.sdpMLineIndex,
            ),
          );
        }
        ..onTrack = (event) {
          if (event.streams.isNotEmpty) {
            _remoteRenderer?.srcObject = event.streams.first;
          }
        }
        ..onConnectionState = (state) {
          logger.info('calls', 'webrtc.connection_state', <String, Object?>{
            'state': state.name,
          });
          switch (state) {
            case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
              _connectionEvents.add(EngineConnectionEvent.connecting);
            case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
              _connectionEvents.add(EngineConnectionEvent.connected);
            case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
              _connectionEvents.add(EngineConnectionEvent.disconnected);
            case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
              _connectionEvents.add(EngineConnectionEvent.failed);
            case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
              _connectionEvents.add(EngineConnectionEvent.closed);
            case RTCPeerConnectionState.RTCPeerConnectionStateNew:
              break;
          }
        }
        ..onRenegotiationNeeded = () {
          if (!isCaller) return;
          unawaited(startOffer());
        };

      _statsTimer?.cancel();
      _statsTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_collectStats()),
      );

      return const Ok<void, CallFailure>(null);
    } on PlatformException catch (e) {
      logger.error('calls', 'webrtc.init_failed', <String, Object?>{
        'code': e.code,
      });
      await disposeCall();
      return const Err<void, CallFailure>(CallSignalingFailure());
    } on Exception {
      await disposeCall();
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<Result<void, CallFailure>> startOffer() async {
    final pc = _pc;
    final uid = _localUserId;
    if (pc == null || uid == null) {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
    try {
      _makingOffer = true;
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      final local = await pc.getLocalDescription();
      _outgoingSignals.add(
        SignalPayload(
          type: 'offer',
          senderId: uid,
          sdp: local?.sdp ?? offer.sdp,
          sdpType: local?.type ?? offer.type,
        ),
      );
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    } finally {
      _makingOffer = false;
    }
  }

  @override
  Future<Result<void, CallFailure>> handleIncomingSignal(
    SignalPayload signal,
  ) async {
    final pc = _pc;
    final uid = _localUserId;
    if (pc == null || uid == null) {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
    try {
      if (signal.type == 'offer' || signal.type == 'answer') {
        final sdp = signal.sdp;
        final sdpType = signal.sdpType ?? signal.type;
        if (sdp == null) {
          return const Err<void, CallFailure>(CallSignalingFailure());
        }
        final sigState = await pc.getSignalingState();
        final offerCollision =
            sdpType == 'offer' &&
            (_makingOffer ||
                sigState != RTCSignalingState.RTCSignalingStateStable);
        _ignoreOffer = !_isPolite && offerCollision;
        if (_ignoreOffer) {
          logger.info('calls', 'webrtc.glare_ignored');
          return const Ok<void, CallFailure>(null);
        }

        await pc.setRemoteDescription(RTCSessionDescription(sdp, sdpType));
        if (sdpType == 'offer') {
          final answer = await pc.createAnswer();
          await pc.setLocalDescription(answer);
          final local = await pc.getLocalDescription();
          _outgoingSignals.add(
            SignalPayload(
              type: 'answer',
              senderId: uid,
              sdp: local?.sdp ?? answer.sdp,
              sdpType: local?.type ?? answer.type,
            ),
          );
        }
        return const Ok<void, CallFailure>(null);
      }

      if (signal.type == 'ice') {
        final cand = signal.candidate;
        if (cand == null) return const Ok<void, CallFailure>(null);
        await pc.addCandidate(
          RTCIceCandidate(cand, signal.sdpMid, signal.sdpMLineIndex),
        );
      }
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<Result<void, CallFailure>> restartIce() async {
    final pc = _pc;
    final uid = _localUserId;
    if (pc == null || uid == null) {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
    try {
      _makingOffer = true;
      await pc.restartIce();
      final offer = await pc.createOffer(<String, dynamic>{'iceRestart': true});
      await pc.setLocalDescription(offer);
      final local = await pc.getLocalDescription();
      _outgoingSignals.add(
        SignalPayload(
          type: 'offer',
          senderId: uid,
          sdp: local?.sdp ?? offer.sdp,
          sdpType: local?.type ?? offer.type,
        ),
      );
      logger.info('calls', 'webrtc.ice_restarted');
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallIceFailed());
    } finally {
      _makingOffer = false;
    }
  }

  @override
  Future<Result<void, CallFailure>> setMicrophoneMuted({
    required bool muted,
  }) async {
    try {
      final audioTracks =
          _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[];
      for (final t in audioTracks) {
        await Helper.setMicrophoneMute(muted, t);
        t.enabled = !muted;
      }
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<Result<void, CallFailure>> setVideoEnabled({
    required bool enabled,
  }) async {
    try {
      final videoTracks =
          _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[];
      for (final t in videoTracks) {
        t.enabled = enabled;
      }
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<Result<void, CallFailure>> switchCamera() async {
    try {
      final videoTracks =
          _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[];
      if (videoTracks.isNotEmpty) {
        await Helper.switchCamera(videoTracks.first);
      }
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<Result<void, CallFailure>> setAudioRoute(AudioRoute route) async {
    try {
      switch (route) {
        case AudioRoute.earpiece:
          await Helper.setSpeakerphoneOn(false);
        case AudioRoute.speaker:
          await Helper.setSpeakerphoneOn(true);
        case AudioRoute.bluetooth:
          await Helper.setSpeakerphoneOnButPreferBluetooth();
      }
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<Result<void, CallFailure>> applyVideoRung(VideoRung rung) async {
    final pc = _pc;
    if (pc == null) return const Ok<void, CallFailure>(null);
    try {
      final senders = await pc.getSenders();
      for (final sender in senders) {
        if (sender.track?.kind != 'video') continue;
        final params = sender.parameters;
        final encodings = params.encodings ?? <RTCRtpEncoding>[];
        if (encodings.isNotEmpty) {
          for (final enc in encodings) {
            enc
              ..active = rung != VideoRung.r0AudioOnly
              ..maxBitrate = rung == VideoRung.r0AudioOnly
                  ? 0
                  : rung.maxBitrateBps
              ..maxFramerate = rung == VideoRung.r0AudioOnly ? 0 : rung.maxFps
              ..scaleResolutionDownBy = rung.scaleDownBy;
          }
          await sender.setParameters(params);
        }
      }
      await setVideoEnabled(enabled: rung != VideoRung.r0AudioOnly);
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  Future<void> _collectStats() async {
    final pc = _pc;
    if (pc == null || _statsSamples.isClosed) return;

    try {
      final reports = await pc.getStats();
      final byId = <String, StatsReport>{for (final r in reports) r.id: r};

      double? rttMs;
      double? availBps;
      var icePath = IcePathKind.unknown;
      double? fps;
      int? width;
      int? height;
      String? limitation;
      String? videoCodec;
      String? audioCodec;
      var bytesSent = 0;
      var bytesReceived = 0;
      var packetsLost = 0;
      var packetsReceived = 0;
      double? jitterMs;
      double? concealmentRatio;

      for (final r in reports) {
        final v = r.values;
        switch (r.type) {
          case 'candidate-pair':
            final nominated =
                v['nominated'] == true || v['state'] == 'succeeded';
            if (nominated) {
              final rtt = (v['currentRoundTripTime'] as num?)?.toDouble();
              if (rtt != null) rttMs = rtt * 1000.0;
              availBps =
                  (v['availableOutgoingBitrate'] as num?)?.toDouble() ??
                  availBps;
              final localId = v['localCandidateId'] as String?;
              final remoteId = v['remoteCandidateId'] as String?;
              final localType = byId[localId]?.values['candidateType'];
              final remoteType = byId[remoteId]?.values['candidateType'];
              if (localType == 'relay' || remoteType == 'relay') {
                icePath = IcePathKind.relay;
              } else if (localType != null || remoteType != null) {
                icePath = IcePathKind.direct;
              }
            }
          case 'outbound-rtp':
            bytesSent += (v['bytesSent'] as num?)?.toInt() ?? 0;
            if (v['kind'] == 'video' || v['mediaType'] == 'video') {
              fps = (v['framesPerSecond'] as num?)?.toDouble() ?? fps;
              width = (v['frameWidth'] as num?)?.toInt() ?? width;
              height = (v['frameHeight'] as num?)?.toInt() ?? height;
              limitation = v['qualityLimitationReason'] as String?;
              final codecId = v['codecId'] as String?;
              videoCodec ??= byId[codecId]?.values['mimeType'] as String?;
            } else if (v['kind'] == 'audio' || v['mediaType'] == 'audio') {
              final codecId = v['codecId'] as String?;
              audioCodec ??= byId[codecId]?.values['mimeType'] as String?;
            }
          case 'inbound-rtp':
            bytesReceived += (v['bytesReceived'] as num?)?.toInt() ?? 0;
            packetsLost += (v['packetsLost'] as num?)?.toInt() ?? 0;
            packetsReceived += (v['packetsReceived'] as num?)?.toInt() ?? 0;
            final jitter = (v['jitter'] as num?)?.toDouble();
            if (jitter != null) jitterMs = jitter * 1000.0;
            if (v['kind'] == 'audio' || v['mediaType'] == 'audio') {
              final concealed = (v['concealedSamples'] as num?)?.toDouble();
              final totalSamples = (v['totalSamplesReceived'] as num?)
                  ?.toDouble();
              if (concealed != null &&
                  totalSamples != null &&
                  totalSamples > 0) {
                concealmentRatio = concealed / totalSamples;
              }
            }
          case 'remote-inbound-rtp':
            final fracLost = (v['fractionLost'] as num?)?.toDouble();
            if (fracLost != null && packetsReceived == 0) {
              packetsLost = (fracLost * 100).round();
              packetsReceived = 100 - packetsLost;
            }
        }
      }

      final now = _clock.now().toUtc();
      final totalBytes = bytesSent + bytesReceived;
      double? totalBitrateBps;
      if (_prevBytesTotal != null && _prevStatsAt != null) {
        final dtSec = now.difference(_prevStatsAt!).inMilliseconds / 1000.0;
        final delta = totalBytes - _prevBytesTotal!;
        if (dtSec > 0 && delta >= 0) {
          totalBitrateBps = (delta * 8.0) / dtSec;
        }
      }
      _prevBytesTotal = totalBytes;
      _prevStatsAt = now;

      final totalPkts = packetsLost + packetsReceived;
      final lossPct = totalPkts > 0 ? (packetsLost / totalPkts) * 100.0 : null;

      _statsSamples.add(
        CallStatsSample(
          timestampUtc: now,
          rttMs: rttMs,
          packetLossPercent: lossPct,
          jitterMs: jitterMs,
          availableOutgoingBitrateBps: availBps,
          outgoingBitrateBps: totalBitrateBps,
          fps: fps,
          frameWidth: width,
          frameHeight: height,
          qualityLimitationReason: limitation,
          icePath: icePath,
          audioCodec: audioCodec,
          videoCodec: videoCodec,
          bytesUsedTotal: totalBytes,
          audioConcealmentRatio: concealmentRatio,
        ),
      );
    } on Exception {
      // PeerConnection may close mid-poll.
    }
  }

  @override
  Future<void> disposeCall() async {
    _statsTimer?.cancel();
    _statsTimer = null;

    final stream = _localStream;
    _localStream = null;
    if (stream != null) {
      for (final t in stream.getTracks()) {
        await t.stop();
      }
      await stream.dispose();
    }

    await _localRenderer?.dispose();
    _localRenderer = null;
    await _remoteRenderer?.dispose();
    _remoteRenderer = null;

    final pc = _pc;
    _pc = null;
    if (pc != null) {
      await pc.close();
      await pc.dispose();
    }
  }
}
