# Adaptive Video Ladder & `getStats` Reference

*Reference for `duolink-performance-data-saver`. Thresholds are tunable starter constants to calibrate on real Android hardware (`Duolink Build Prompt.md` §B9) — never guarantees.*

## 1. Starter Rung Ladder (Example Calibration Baseline)

| Rung | Target Cap (`maxBitrate`) | Target FPS (`maxFramerate`) | `scaleResolutionDownBy` (from 720p capture) | Intended Mode Ceiling |
|---|---|---|---|---|
| `R0_AudioOnly` | `0` video (track/capture stopped) | `0` | N/A | **Audio Only** / Emergency audio protection |
| `R1_UltraLow` | ~150 kbps | 15 fps | `4.0` (~180p) | **Data Saver** floor / poor cellular |
| `R2_Saver` | ~300 kbps | 20 fps | `2.0` (~360p) | **Data Saver** cap / constrained 4G |
| `R3_Balanced` | ~600 kbps | 24 fps | `1.5` (~480p) | **Auto** normal target |
| `R4_High` | ~1,200 kbps | 30 fps | `1.0` (~720p) | **High Quality** (when headroom + thermal ok) |

Notes:
- Verify exact `maxFramerate` parameter type (`int?` vs `double?`) in the installed `flutter_webrtc` `RTCRtpEncoding` class before writing code.
- If `sender.setParameters` ignores `scaleResolutionDownBy` on a specific Android chipset, capture/reconfigure constraints or adjust `maxBitrate` + `maxFramerate` and record the finding.

## 2. Hysteresis State Machine Starter Thresholds

- **Sample cadence:** `1 Hz` (`Timer.periodic(const Duration(seconds: 1), ...)` cancelled in `dispose`).
- **Minimum dwell (`minDwell`):** `10 s` between any two rung changes (except immediate emergency video pause if call audio stalls critically or user switches to `Audio Only`).
- **Down-shift window (`downWindow`):** `5 s` of degraded samples (`packetLoss > 5%`, `rttMs > 350`, `availableOutgoingBitrate < currentRungMinBitrate`, or `qualityLimitationReason` in `{'bandwidth', 'cpu'}`).
- **Up-shift window (`upWindow`):** `20 s` of continuous healthy samples (`packetLoss < 1.5%`, `rttMs < 180`, `availableOutgoingBitrate >= nextRungBitrate * 1.35`, and `qualityLimitationReason == 'none'`).
- **Audio-first drop:** If at lowest video rung (`R1_UltraLow`) for `>= 5 s` with sustained bad evidence or rising audio jitter/concealment, pause video, display "Video paused to protect audio" banner, and allow manual **Resume video** once network recovers.

## 3. Extracting Real Telemetry from `StatsReport`

Poll `await peerConnection.getStats()` and correlate:
- **`outbound-rtp` (`kind == 'video'` / `'audio'`):** `bytesSent`, `packetsSent`, `framesPerSecond`, `frameWidth`, `frameHeight`, `qualityLimitationReason`, `codecId`.
- **`inbound-rtp` (`kind == 'video'` / `'audio'`):** `bytesReceived`, `packetsReceived`, `packetsLost`, `jitter`, `framesDecoded`, `concealedSamples` / `totalSamplesReceived` (if reported).
- **`remote-inbound-rtp`:** `roundTripTime`, `fractionLost` (when available).
- **`candidate-pair` (`nominated == true` or `state == 'succeeded'`):** `currentRoundTripTime`, `availableOutgoingBitrate`, `localCandidateId`, `remoteCandidateId` -> resolve `candidateType` (`host`/`srflx`/`prflx` = **Direct**, `relay` = **TURN Relay**).
- **`codec`:** map `codecId` -> `mimeType` (`audio/opus`, `video/VP8`, `video/H264`).

Compute **instantaneous bitrate** and **session MB used** via delta `(currentBytes - prevBytes) / elapsedSeconds`, guarding against counter resets after ICE restarts (`if (currentBytes < prevBytes) add baseline`).
