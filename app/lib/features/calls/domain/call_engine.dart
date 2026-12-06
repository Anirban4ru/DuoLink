import 'package:duolink/core/failure.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:meta/meta.dart';

@immutable
final class IceServerConfig {
  const IceServerConfig({
    required this.urls,
    this.username,
    this.credential,
  });

  final List<String> urls;
  final String? username;
  final String? credential;
}

@immutable
final class SignalPayload {
  const SignalPayload({
    required this.type,
    required this.senderId,
    this.sdp,
    this.sdpType,
    this.candidate,
    this.sdpMid,
    this.sdpMLineIndex,
  });

  final String type; // 'offer', 'answer', 'ice', 'hangup', 'decline', 'busy'
  final String senderId;
  final String? sdp;
  final String? sdpType;
  final String? candidate;
  final String? sdpMid;
  final int? sdpMLineIndex;

  Map<String, Object?> toJson() => <String, Object?>{
    'type': type,
    'sender_id': senderId,
    if (sdp != null) 'sdp': sdp,
    if (sdpType != null) 'sdp_type': sdpType,
    if (candidate != null) 'candidate': candidate,
    if (sdpMid != null) 'sdp_mid': sdpMid,
    if (sdpMLineIndex != null) 'sdp_m_line_index': sdpMLineIndex,
  };

  static SignalPayload? tryFromJson(Map<String, dynamic> map) {
    final type = map['type'];
    final senderId = map['sender_id'];
    if (type is! String || senderId is! String) return null;
    return SignalPayload(
      type: type,
      senderId: senderId,
      sdp: map['sdp'] as String?,
      sdpType: map['sdp_type'] as String?,
      candidate: map['candidate'] as String?,
      sdpMid: map['sdp_mid'] as String?,
      sdpMLineIndex: (map['sdp_m_line_index'] as num?)?.toInt(),
    );
  }
}

enum EngineConnectionEvent {
  connecting,
  connected,
  disconnected,
  failed,
  closed,
}

/// Abstracts `flutter_webrtc` so call controllers and state machines run headlessly in unit tests.
abstract interface class CallEngine {
  Stream<SignalPayload> get outgoingSignals;
  Stream<EngineConnectionEvent> get connectionEvents;
  Stream<CallStatsSample> get statsSamples;

  /// Optional platform renderer handles for UI (`RTCVideoRenderer` in live impl; null in fakes).
  Object? get localRenderer;
  Object? get remoteRenderer;

  Future<Result<void, CallFailure>> initialize({
    required String localUserId,
    required bool isCaller,
    required bool enableVideo,
    required List<IceServerConfig> iceServers,
    required bool forceRelay,
  });

  Future<Result<void, CallFailure>> startOffer();
  Future<Result<void, CallFailure>> handleIncomingSignal(SignalPayload signal);
  Future<Result<void, CallFailure>> restartIce();
  Future<Result<void, CallFailure>> setMicrophoneMuted({required bool muted});
  Future<Result<void, CallFailure>> setVideoEnabled({required bool enabled});
  Future<Result<void, CallFailure>> switchCamera();
  Future<Result<void, CallFailure>> setAudioRoute(AudioRoute route);
  Future<Result<void, CallFailure>> applyVideoRung(VideoRung rung);
  Future<void> disposeCall();
}
