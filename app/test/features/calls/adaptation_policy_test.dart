import 'dart:math';

import 'package:clock/clock.dart';
import 'package:duolink/features/calls/application/adaptation_policy.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:flutter_test/flutter_test.dart';

CallStatsSample _sample(
  DateTime ts, {
  double loss = 0.0,
  double rtt = 60.0,
  double availBps = 2000000,
  String? limitation,
  double concealment = 0.0,
}) {
  return CallStatsSample(
    timestampUtc: ts,
    packetLossPercent: loss,
    rttMs: rtt,
    availableOutgoingBitrateBps: availBps,
    qualityLimitationReason: limitation,
    audioConcealmentRatio: concealment,
  );
}

void main() {
  group('AdaptationPolicy hysteresis & audio-first ladder', () {
    test('ignores brief 3s packet loss spike without down-shifting', () {
      var now = DateTime.utc(2026, 12, 6, 12);
      final policy = AdaptationPolicy(clock: Clock(() => now))
        ..reset(DataMode.auto, videoRequested: true);
      expect(policy.currentRung, VideoRung.r3Balanced);

      for (var i = 1; i <= 3; i++) {
        now = now.add(const Duration(seconds: 1));
        final d = policy.evaluate(
          mode: DataMode.auto,
          videoRequested: true,
          sample: _sample(now, loss: 9, availBps: 150000),
        );
        expect(d.targetRung, VideoRung.r3Balanced);
      }
    });

    test(
      'down-shifts after sustained 5s congestion and audio-first pauses video',
      () {
        var now = DateTime.utc(2026, 12, 6, 12);
        final policy = AdaptationPolicy(clock: Clock(() => now))
          ..reset(DataMode.auto, videoRequested: true);

        // Advance past initial 10s dwell, then feed bad stats
        for (var i = 1; i <= 16; i++) {
          now = now.add(const Duration(seconds: 1));
          policy.evaluate(
            mode: DataMode.auto,
            videoRequested: true,
            sample: _sample(now, loss: 8.5, rtt: 420, availBps: 100000),
          );
        }
        expect(policy.currentRung, VideoRung.r2Saver);

        // Continue severe congestion across dwell + 5s -> R1 -> R0 audio-first pause
        for (var i = 1; i <= 30; i++) {
          now = now.add(const Duration(seconds: 1));
          policy.evaluate(
            mode: DataMode.auto,
            videoRequested: true,
            sample: _sample(now, loss: 12, rtt: 500, availBps: 50000),
          );
        }
        expect(policy.currentRung, VideoRung.r0AudioOnly);
        expect(policy.isVideoPausedForAudio, isTrue);

        final resumed = policy.resumeVideo(DataMode.auto);
        expect(resumed.pauseVideoForAudio, isFalse);
        expect(resumed.targetRung, VideoRung.r2Saver);
      },
    );

    test(
      'up-shifts only after 20s sustained headroom (no rapid oscillation fuzz)',
      () {
        var now = DateTime.utc(2026, 12, 6, 12);
        final policy = AdaptationPolicy(clock: Clock(() => now))
          ..reset(DataMode.dataSaver, videoRequested: true);
        expect(policy.currentRung, VideoRung.r2Saver);

        // Switch to highQuality so ceiling rises to R4.
        // First 20 ticks (0s..19s sustained after first sample) do NOT upshift.
        for (var i = 1; i <= 20; i++) {
          now = now.add(const Duration(seconds: 1));
          final d = policy.evaluate(
            mode: DataMode.highQuality,
            videoRequested: true,
            sample: _sample(now, loss: 0.2, rtt: 40, availBps: 3000000),
          );
          expect(d.targetRung, VideoRung.r2Saver);
        }

        // At 20s elapsed after first good sample, policy upgrades R2 -> R3.
        now = now.add(const Duration(seconds: 1));
        final up = policy.evaluate(
          mode: DataMode.highQuality,
          videoRequested: true,
          sample: _sample(now, loss: 0.2, rtt: 40, availBps: 3000000),
        );
        expect(up.targetRung, VideoRung.r3Balanced);

        // Fuzz random alternating good/bad samples every 1-2s for 300s: count transitions <= 1 per 10s dwell
        final rng = Random(42);
        var transitions = 0;
        var prev = policy.currentRung;
        for (var s = 0; s < 300; s++) {
          now = now.add(const Duration(seconds: 1));
          final bad = rng.nextBool();
          final d = policy.evaluate(
            mode: DataMode.highQuality,
            videoRequested: true,
            sample: _sample(
              now,
              loss: bad ? 7.0 : 0.3,
              rtt: bad ? 400 : 50,
              availBps: bad ? 120000 : 2500000,
            ),
          );
          if (d.targetRung != prev) {
            transitions++;
            prev = d.targetRung;
          }
        }
        // Alternating noise must never cause rapid oscillation
        expect(transitions, lessThanOrEqualTo(4));
      },
    );

    test('audioOnly mode immediately forces R0_AudioOnly', () {
      var now = DateTime.utc(2026, 12, 6, 12);
      final policy = AdaptationPolicy(clock: Clock(() => now))
        ..reset(DataMode.auto, videoRequested: true);

      now = now.add(const Duration(seconds: 1));
      final d = policy.evaluate(
        mode: DataMode.audioOnly,
        videoRequested: true,
        sample: _sample(now),
      );
      expect(d.targetRung, VideoRung.r0AudioOnly);
      expect(d.pauseVideoForAudio, isFalse);
    });
  });
}
