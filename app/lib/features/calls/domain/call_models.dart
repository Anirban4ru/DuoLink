import 'package:meta/meta.dart';

enum CallType { voice, video }

enum CallLifecycleState {
  idle,
  outgoingRinging,
  incomingRinging,
  connecting,
  connected,
  reconnecting,
  ended,
  declined,
  busy,
  noAnswer,
  failed,
}

enum DataMode { auto, dataSaver, highQuality, audioOnly }

enum AudioRoute { earpiece, speaker, bluetooth }

enum IcePathKind { unknown, direct, relay }

enum VideoRung {
  r0AudioOnly(maxBitrateBps: 0, maxFps: 0, scaleDownBy: 1, label: 'Audio only'),
  r1UltraLow(
    maxBitrateBps: 150000,
    maxFps: 15,
    scaleDownBy: 4,
    label: '180p · 15 fps',
  ),
  r2Saver(
    maxBitrateBps: 300000,
    maxFps: 20,
    scaleDownBy: 2,
    label: '360p · 20 fps',
  ),
  r3Balanced(
    maxBitrateBps: 600000,
    maxFps: 24,
    scaleDownBy: 1.5,
    label: '480p · 24 fps',
  ),
  r4High(
    maxBitrateBps: 1200000,
    maxFps: 30,
    scaleDownBy: 1,
    label: '720p · 30 fps',
  )
  ;

  const VideoRung({
    required this.maxBitrateBps,
    required this.maxFps,
    required this.scaleDownBy,
    required this.label,
  });

  final int maxBitrateBps;
  final int maxFps;
  final double scaleDownBy;
  final String label;
}

@immutable
final class CallStatsSample {
  const CallStatsSample({
    required this.timestampUtc,
    this.rttMs,
    this.packetLossPercent,
    this.jitterMs,
    this.availableOutgoingBitrateBps,
    this.outgoingBitrateBps,
    this.incomingBitrateBps,
    this.fps,
    this.frameWidth,
    this.frameHeight,
    this.qualityLimitationReason,
    this.icePath = IcePathKind.unknown,
    this.audioCodec,
    this.videoCodec,
    this.bytesUsedTotal = 0,
    this.audioConcealmentRatio,
  });

  final DateTime timestampUtc;
  final double? rttMs;
  final double? packetLossPercent;
  final double? jitterMs;
  final double? availableOutgoingBitrateBps;
  final double? outgoingBitrateBps;
  final double? incomingBitrateBps;
  final double? fps;
  final int? frameWidth;
  final int? frameHeight;
  final String? qualityLimitationReason;
  final IcePathKind icePath;
  final String? audioCodec;
  final String? videoCodec;
  final int bytesUsedTotal;
  final double? audioConcealmentRatio;

  String get resolutionLabel {
    if (frameWidth == null || frameHeight == null) return '—';
    return '${frameWidth}x$frameHeight${fps != null ? ' @ ${fps!.round()} fps' : ''}';
  }
}

@immutable
final class CallSnapshot {
  const CallSnapshot({
    this.callId,
    this.partnerName = 'Partner',
    this.callType = CallType.voice,
    this.state = CallLifecycleState.idle,
    this.isCaller = false,
    this.startedAtUtc,
    this.connectedAtUtc,
    this.isMuted = false,
    this.isCameraEnabled = false,
    this.isVideoPausedForAudio = false,
    this.isFrontCamera = true,
    this.audioRoute = AudioRoute.earpiece,
    this.activeRung = VideoRung.r3Balanced,
    this.dataMode = DataMode.auto,
    this.forceRelay = false,
    this.latestStats,
    this.failureCode,
  });

  final String? callId;
  final String partnerName;
  final CallType callType;
  final CallLifecycleState state;
  final bool isCaller;
  final DateTime? startedAtUtc;
  final DateTime? connectedAtUtc;
  final bool isMuted;
  final bool isCameraEnabled;
  final bool isVideoPausedForAudio;
  final bool isFrontCamera;
  final AudioRoute audioRoute;
  final VideoRung activeRung;
  final DataMode dataMode;
  final bool forceRelay;
  final CallStatsSample? latestStats;
  final String? failureCode;

  bool get isActive => switch (state) {
    CallLifecycleState.outgoingRinging ||
    CallLifecycleState.incomingRinging ||
    CallLifecycleState.connecting ||
    CallLifecycleState.connected ||
    CallLifecycleState.reconnecting => true,
    _ => false,
  };

  CallSnapshot copyWith({
    String? callId,
    String? partnerName,
    CallType? callType,
    CallLifecycleState? state,
    bool? isCaller,
    DateTime? startedAtUtc,
    DateTime? connectedAtUtc,
    bool? isMuted,
    bool? isCameraEnabled,
    bool? isVideoPausedForAudio,
    bool? isFrontCamera,
    AudioRoute? audioRoute,
    VideoRung? activeRung,
    DataMode? dataMode,
    bool? forceRelay,
    CallStatsSample? latestStats,
    String? failureCode,
  }) {
    return CallSnapshot(
      callId: callId ?? this.callId,
      partnerName: partnerName ?? this.partnerName,
      callType: callType ?? this.callType,
      state: state ?? this.state,
      isCaller: isCaller ?? this.isCaller,
      startedAtUtc: startedAtUtc ?? this.startedAtUtc,
      connectedAtUtc: connectedAtUtc ?? this.connectedAtUtc,
      isMuted: isMuted ?? this.isMuted,
      isCameraEnabled: isCameraEnabled ?? this.isCameraEnabled,
      isVideoPausedForAudio:
          isVideoPausedForAudio ?? this.isVideoPausedForAudio,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      audioRoute: audioRoute ?? this.audioRoute,
      activeRung: activeRung ?? this.activeRung,
      dataMode: dataMode ?? this.dataMode,
      forceRelay: forceRelay ?? this.forceRelay,
      latestStats: latestStats ?? this.latestStats,
      failureCode: failureCode ?? this.failureCode,
    );
  }
}

@immutable
final class CallHistoryRecord {
  const CallHistoryRecord({
    required this.callId,
    required this.callType,
    required this.isOutgoing,
    required this.outcome,
    required this.startedAtUtc,
    this.connectedAtUtc,
    this.endedAtUtc,
    this.bytesUsed = 0,
  });

  final String callId;
  final CallType callType;
  final bool isOutgoing;
  final CallLifecycleState outcome;
  final DateTime startedAtUtc;
  final DateTime? connectedAtUtc;
  final DateTime? endedAtUtc;
  final int bytesUsed;

  Duration get duration {
    if (connectedAtUtc == null || endedAtUtc == null) return Duration.zero;
    final d = endedAtUtc!.difference(connectedAtUtc!);
    return d.isNegative ? Duration.zero : d;
  }
}
