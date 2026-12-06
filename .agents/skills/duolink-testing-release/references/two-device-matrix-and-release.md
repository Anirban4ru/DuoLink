# Two-Device Call Matrix & Release Verification Reference

*Reference for `duolink-testing-release`. Grounded in `Duolink Build Prompt.md` §D & `DuoLink Project Brief.md` §8.*

## 1. Two-Device Call & Network Impairment Matrix (M4–M7 Evidence)

Record every run with **Date, Build SHA, Device A (model + Android API + OEM), Device B (model + Android API + OEM), Result (`PASS` / `FAIL` / `BLOCKED` / `NOT RUN`), and Notes**:

| # | Scenario | What to Verify |
|---|---|---|
| 1 | **Pairing & 3rd-account rejection** | Owner creates invite (QR + text); Partner redeems; 3rd account rejected; expired / reused / 5-wrong-attempt code blocked |
| 2 | **Offline -> Online messaging** | Send while Device A offline -> shows sending/pending -> reconnects -> delivers once in sequence order; survives app restart |
| 3 | **Cross-network voice call** | Device A on Wi-Fi, Device B on cellular -> rings -> connects -> two-way audio -> mute, speaker, Bluetooth route, end |
| 4 | **Forced TURN relay test** | Enable relay-only diagnostics option -> verify ICE selected path reports `relay` and audio/video flows cleanly |
| 5 | **Mid-call network switch** | Switch Wi-Fi -> cellular mid-call -> enters `reconnecting` -> ICE restart recovers without dropping call |
| 6 | **Video & adaptive data saver** | Throttle network (Auto / Data Saver / High Quality / Audio Only) -> observe rung down-shift (~5 s) and up-shift (~20 s) without rapid oscillation; verify audio-first pause banner + resume |
| 7 | **Background & lock-screen incoming call** | Device B screen locked / app backgrounded (not force-stopped) -> incoming FCM wakes -> full-screen `CallStyle` (or heads-up fallback if FSI denied) -> accept starts FGS cleanly on API 34+ |
| 8 | **Force-stop boundary check** | Force-stop app -> document honestly that FCM does not wake until user manually opens app, then catch-up syncs missed call/messages |

## 2. Sideloaded Android APK Release Checklist (M7)

- [ ] `pubspec.yaml` `version: x.y.z+N` incremented; no hardcoded `versionName`/`versionCode` in Gradle.
- [ ] `android/key.properties`, `.jks`/`.keystore`, and any service-account JSONs are gitignored and absent from git history.
- [ ] `flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols/<version>` succeeds; symbol files archived.
- [ ] Merged `AndroidManifest.xml` inspected (`build/app/intermediates/merged_manifest/release/`): contains only required DuoLink permissions (`INTERNET`, `RECORD_AUDIO`, `CAMERA`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE*`, `USE_FULL_SCREEN_INTENT`, `WAKE_LOCK`/Bluetooth as needed — no surprise plugin permissions).
- [ ] `release` build inspected for zero `service_role`/TURN secrets, zero `debugPrint` message-body logging, and `allowBackup` / data-extraction rules protecting credentials.
- [ ] Installed release APK onto both physical Android phones and verified upgrade path over prior build.
