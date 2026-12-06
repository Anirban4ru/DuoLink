import 'package:clock/clock.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:meta/meta.dart';

@immutable
final class AdaptationDecision {
  const AdaptationDecision({
    required this.targetRung,
    required this.pauseVideoForAudio,
    required this.reason,
  });

  final VideoRung targetRung;
  final bool pauseVideoForAudio;
  final String reason;
}

/// Pure-Dart 1 Hz WebRTC adaptive video-ladder policy with asymmetric hysteresis.
/// Thresholds are starter calibration constants (`Duolink Build Prompt.md` §B9).
final class AdaptationPolicy {
  AdaptationPolicy({
    Clock? clock,
    this.downShiftWindow = const Duration(seconds: 5),
    this.upShiftWindow = const Duration(seconds: 20),
    this.minDwell = const Duration(seconds: 10),
  }) : _clock = clock ?? const Clock();

  final Clock _clock;
  final Duration downShiftWindow;
  final Duration upShiftWindow;
  final Duration minDwell;

  VideoRung _currentRung = VideoRung.r3Balanced;
  bool _videoPausedForAudio = false;
  DateTime? _lastTransitionAt;
  DateTime? _badSince;
  DateTime? _goodSince;

  VideoRung get currentRung => _currentRung;
  bool get isVideoPausedForAudio => _videoPausedForAudio;

  void reset(DataMode mode, {required bool videoRequested}) {
    _badSince = null;
    _goodSince = null;
    _videoPausedForAudio = false;
    _lastTransitionAt = _clock.now();
    _currentRung = switch (mode) {
      DataMode.audioOnly => VideoRung.r0AudioOnly,
      DataMode.dataSaver => VideoRung.r2Saver,
      DataMode.auto =>
        videoRequested ? VideoRung.r3Balanced : VideoRung.r0AudioOnly,
      DataMode.highQuality =>
        videoRequested ? VideoRung.r4High : VideoRung.r0AudioOnly,
    };
  }

  /// Manual user action when resuming video after an audio-first drop.
  AdaptationDecision resumeVideo(DataMode mode) {
    _videoPausedForAudio = false;
    _badSince = null;
    _goodSince = null;
    _lastTransitionAt = _clock.now();
    _currentRung = mode == DataMode.dataSaver
        ? VideoRung.r1UltraLow
        : VideoRung.r2Saver;
    return AdaptationDecision(
      targetRung: _currentRung,
      pauseVideoForAudio: false,
      reason: 'user_resumed_video',
    );
  }

  AdaptationDecision evaluate({
    required DataMode mode,
    required bool videoRequested,
    required CallStatsSample sample,
  }) {
    final now = sample.timestampUtc;

    if (!videoRequested || mode == DataMode.audioOnly) {
      _currentRung = VideoRung.r0AudioOnly;
      _videoPausedForAudio = false;
      _badSince = null;
      _goodSince = null;
      return const AdaptationDecision(
        targetRung: VideoRung.r0AudioOnly,
        pauseVideoForAudio: false,
        reason: 'audio_only_mode',
      );
    }

    if (_videoPausedForAudio) {
      // Remain paused to protect audio until user explicitly chooses Resume
      return const AdaptationDecision(
        targetRung: VideoRung.r0AudioOnly,
        pauseVideoForAudio: true,
        reason: 'video_paused_for_audio',
      );
    }

    final ceiling = _ceilingFor(mode);
    if (_currentRung.index > ceiling.index) {
      _currentRung = ceiling;
      _lastTransitionAt = now;
      _badSince = null;
      _goodSince = null;
      return AdaptationDecision(
        targetRung: _currentRung,
        pauseVideoForAudio: false,
        reason: 'mode_ceiling_clamped',
      );
    }

    final isBad = _isBadSample(sample, _currentRung);
    final nextRung = _nextHigherRung(_currentRung, ceiling);
    final isGoodForUpgrade =
        nextRung != null && _hasUpgradeHeadroom(sample, nextRung);

    if (isBad) {
      _goodSince = null;
      _badSince ??= now;
      final badDuration = now.difference(_badSince!);
      final dwellOk =
          _lastTransitionAt == null ||
          now.difference(_lastTransitionAt!) >= minDwell ||
          _currentRung == VideoRung.r1UltraLow;

      if (badDuration >= downShiftWindow && dwellOk) {
        _badSince = null;
        _lastTransitionAt = now;
        if (_currentRung == VideoRung.r1UltraLow) {
          _currentRung = VideoRung.r0AudioOnly;
          _videoPausedForAudio = true;
          return const AdaptationDecision(
            targetRung: VideoRung.r0AudioOnly,
            pauseVideoForAudio: true,
            reason: 'audio_first_video_paused',
          );
        }
        _currentRung = VideoRung.values[_currentRung.index - 1];
        return AdaptationDecision(
          targetRung: _currentRung,
          pauseVideoForAudio: false,
          reason: 'downshift_congestion',
        );
      }
      return AdaptationDecision(
        targetRung: _currentRung,
        pauseVideoForAudio: false,
        reason: 'hold_monitoring_bad',
      );
    }

    // Not bad — clear bad streak
    _badSince = null;

    if (isGoodForUpgrade) {
      _goodSince ??= now;
      final goodDuration = now.difference(_goodSince!);
      final dwellOk =
          _lastTransitionAt == null ||
          now.difference(_lastTransitionAt!) >= minDwell;
      if (goodDuration >= upShiftWindow && dwellOk) {
        _goodSince = null;
        _lastTransitionAt = now;
        _currentRung = nextRung;
        return AdaptationDecision(
          targetRung: _currentRung,
          pauseVideoForAudio: false,
          reason: 'upshift_headroom',
        );
      }
    } else {
      _goodSince = null;
    }

    return AdaptationDecision(
      targetRung: _currentRung,
      pauseVideoForAudio: false,
      reason: 'steady',
    );
  }

  VideoRung _ceilingFor(DataMode mode) => switch (mode) {
    DataMode.audioOnly => VideoRung.r0AudioOnly,
    DataMode.dataSaver => VideoRung.r2Saver,
    DataMode.auto => VideoRung.r3Balanced,
    DataMode.highQuality => VideoRung.r4High,
  };

  VideoRung? _nextHigherRung(VideoRung current, VideoRung ceiling) {
    if (current.index >= ceiling.index) return null;
    return VideoRung.values[current.index + 1];
  }

  bool _isBadSample(CallStatsSample s, VideoRung rung) {
    if ((s.packetLossPercent ?? 0) > 5.0) return true;
    if ((s.rttMs ?? 0) > 350.0) return true;
    if ((s.audioConcealmentRatio ?? 0) > 0.08) return true;
    if (s.qualityLimitationReason == 'bandwidth' ||
        s.qualityLimitationReason == 'cpu') {
      return true;
    }
    final avail = s.availableOutgoingBitrateBps;
    if (avail != null &&
        rung.maxBitrateBps > 0 &&
        avail < rung.maxBitrateBps * 0.65) {
      return true;
    }
    return false;
  }

  bool _hasUpgradeHeadroom(CallStatsSample s, VideoRung nextRung) {
    if ((s.packetLossPercent ?? 0) >= 1.5) return false;
    if ((s.rttMs ?? 0) >= 180.0) return false;
    if ((s.audioConcealmentRatio ?? 0) >= 0.02) return false;
    if (s.qualityLimitationReason == 'bandwidth' ||
        s.qualityLimitationReason == 'cpu') {
      return false;
    }
    final avail = s.availableOutgoingBitrateBps;
    if (avail != null && avail < nextRung.maxBitrateBps * 1.35) {
      return false;
    }
    return true;
  }
}
