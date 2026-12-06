---
name: duolink-performance-data-saver
description: >-
  Governs DuoLink's Flutter UI/memory/battery performance discipline and its
  signature WebRTC adaptive data-saver engine (1 Hz getStats polling, rung
  ladder via RTCRtpSender.setParameters, fast down-shift and slow up-shift
  hysteresis, audio-first degradation, Auto/Data Saver/High Quality/Audio Only
  modes, and real measured Diagnostics). Use when working on rendering
  performance, chat list scrolling, WebRTC getStats, bitrate/fps/resolution
  adaptation, data-saver modes, thermal/battery efficiency, or Diagnostics UI.
---

# DuoLink Performance & Adaptive Data Saver

*Incorporates Flutter runtime performance and frame-pipeline discipline adapted from `zakariaf/Flutter-Skills` (`flutter-performance`, `Copyright (c) 2026 Zakaria Fatahi`, MIT License) and `ariaramin/flutter-skills` (`flutter-ui-performance-engineering`, `Copyright (c) 2026 ariaramin`, MIT License), combined with DuoLink's adaptive video policy (`Duolink Build Prompt.md` §B9).*

Protect **audio intelligibility, battery life, and data budget** first. Never guess frame timings or data-savings numbers — measure in profile/release mode on real Android hardware and derive Diagnostics strictly from live `getStats()` reports.

Read [Adaptive Video Ladder & `getStats` Reference](./references/adaptive-video-ladder.md) when implementing or tuning the rung policy, hysteresis timers, or stats parser.

## Non-negotiable performance & data-saver rules

1. **Flutter UI & memory efficiency.**
   - Use `const` widgets, `.select(...)` narrow Riverpod subscriptions (so a 1-Hz call timer or bitrate readout never rebuilds the video control bar or message list), and lazy `ListView.builder` with keyset pagination.
   - Keep JSON decoding, sorting, and `StatsReport` aggregation out of `build()`. Move `StatsReport` parsing and ladder evaluation into a dedicated pure-Dart controller/policy service.
   - Wrap only genuine independent repaint hotspots (such as the active call timer / live video surface) in `RepaintBoundary` after profiling — never blanket-wrap trees.
   - Avoid `Opacity` animations and `saveLayer`-heavy clipping/blur inside scrolling chat lists; prefer `FadeTransition` or color transitions.
   - Judge UI/raster performance only via `flutter run --profile` on real target Android devices (never debug JIT timings).
2. **Pure-Dart adaptive video policy with hysteresis (no oscillation).**
   - Keep `AdaptationPolicy` pure Dart (no `flutter_webrtc` import) so it is 100% unit-testable with simulated stats sequences and `package:clock`.
   - Poll `RTCPeerConnection.getStats()` / `RTCRtpSender.getStats()` at **1 Hz** during active calls; stop polling immediately on call end/dispose.
   - Enforce asymmetric hysteresis + dwell time:
     - **Down-shift fast** (~5 s of sustained degraded evidence: packet loss spike, rising RTT/jitter, falling available outgoing bitrate, `qualityLimitationReason == 'bandwidth'` or `'cpu'`, or thermal/battery pressure).
     - **Up-shift slowly** (~20 s of sustained stable headroom above the next rung's bitrate threshold).
     - **Minimum dwell** (~10 s) between any two rung transitions to eliminate visible oscillation.
3. **Audio-first degradation (protect voice before pixels).**
   - When bandwidth drops below the lowest usable video rung or audio concealment/loss shows voice is at risk, **pause outgoing/requested video cleanly** while keeping Opus voice active.
   - Surface a clear banner/semantics live announcement ("Video paused to protect audio") with an explicit **Resume video** action rather than silently black-screening or letting audio stutter.
4. **Support all four Data Modes honestly.**
   - **Auto:** starts at balanced rung and traverses the full ladder dynamically.
   - **Data Saver:** caps max rung conservatively (lower resolution/fps/bitrate ceiling) and steps down aggressively.
   - **High Quality:** permits higher resolution/bitrate rungs when network headroom and encoder allow, still stepping down if packet loss/congestion hits.
   - **Audio Only:** disables video capture/send track completely (`track.enabled = false` / stop camera capture to save battery and camera wake-locks!) while keeping voice active.
5. **Verify `RTCRtpSender.setParameters` behavior on target Android phones.**
   - Always read `final params = sender.parameters` (or `getParameters()` depending on installed `flutter_webrtc` version), mutate `encodings[0]` (`maxBitrate`, `maxFramerate`, `scaleResolutionDownBy`, `active`), and call `await sender.setParameters(params)` — never construct blank `RTCRtpParameters` from scratch.
   - Test on real Android devices that changing `maxBitrate` / `maxFramerate` / `scaleResolutionDownBy` actually changes encoder output in subsequent `getStats()` (`outbound-rtp` `bytesSent`, `framesPerSecond`, `frameWidth`, `frameHeight`). Document any device/encoder quirk rather than assuming parameters took effect.
6. **Real measured diagnostics only — never fake metrics.**
   - Compute call bytes used from cumulative `bytesSent` + `bytesReceived` deltas in `getStats()`, ICE path (`direct` vs `relay`) from the active `candidate-pair` -> `local-candidate`/`remote-candidate`, and codec/resolution/fps/RTT/loss/jitter from real reports.
   - When no live call or recorded call metrics exist, hide live gauges or show an honest empty state — never render dummy numbers or hardcoded bandwidth estimates as live telemetry.

## Workflow when tuning or debugging calls

1. Verify `AdaptationPolicy` against deterministic simulated-stats unit tests (sustained loss, transient 2-s spike ignored, recovery headroom, audio-only fallback, dwell enforcement).
2. Run a throttled two-device call test (e.g., network link conditioner / router throttling / Wi-Fi -> mobile data) and log sanitized 1-Hz `StatsReport` summaries (`bytesSent`, `framesPerSecond`, `frameWidth`x`frameHeight`, `rtt`, `loss`, `rung`, `candidateType`).
3. Record observed MB/hour and CPU/thermal behavior as measured findings with device models and dates in `docs/`.

## Definition of done

- [ ] `AdaptationPolicy` lives in pure Dart with `package:clock` and passes unit tests for fast down-shift, slow up-shift, minimum dwell, all 4 modes, and audio-first video pause.
- [ ] Video capture stops (not merely sends black frames) in **Audio Only** mode and when paused for audio protection, conserving camera battery/thermal load.
- [ ] `RTCRtpSender.setParameters` mutation verified against installed `flutter_webrtc` and real Android hardware `getStats()` output.
- [ ] Diagnostics screen displays real measured RTT, loss, jitter, bitrate, ICE path (`direct` vs `relay`), codec, resolution/fps, and data used — zero fake values.

## Attribution & License

- Incorporates Flutter UI and frame-pipeline performance rules adapted from `zakariaf/Flutter-Skills` (`skills/flutter-performance`, `Copyright (c) 2026 Zakaria Fatahi`, **MIT License**) and `ariaramin/flutter-skills` (`skills/flutter-ui-performance-engineering`, `Copyright (c) 2026 ariaramin`, **MIT License**).
