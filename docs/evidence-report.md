# DuoLink MVP Verification & Evidence Report

- **Date:** 2026-12-06
- **Milestone Scope Verified:** MVP Milestones M0–M7 (M8 gated E2EE text intentionally deferred per ADR-0001)
- **Host Environment Observed:** Windows 11, Flutter `3.38.7` (stable), Dart `3.10.7`, Gradle `8.14.3` wrapper, JDK `21`, Supabase CLI `3.5.0` (Node `npx`), GitHub CLI logged in as `Anirban4ru`, Firebase CLI logged in as `anirban4ru@gmail.com`.

---

## 1. Automated Checks Actually Executed & Passing

| Check | Exact Command Executed | Result | Observed Output Summary |
|---|---|---|---|
| **Dart formatting** | `cd app; dart format --output=none --set-exit-if-changed .` | **PASS** (`exit 0`) | `Formatted 64 files (0 changed) in 0.64 seconds.` |
| **Static analysis** | `cd app; flutter analyze --fatal-infos` | **PASS** (`exit 0`) | `Analyzing app... No issues found! (ran in 76.9s)` |
| **Randomized unit, Drift & widget tests** | `cd app; flutter test --test-randomize-ordering-seed random --reporter expanded` | **PASS** (`exit 0`) | `Shuffling test order with --test-randomize-ordering-seed=726002120` — `00:07 +34: All tests passed!` |
| **Static hygiene & secret grep scan** | PowerShell `Select-String` across `app/lib/**/*.dart` and `app/android/app/src/**` | **PASS** (`exit 0`) | `clamped=0` (`withClampedTextScaling\|textScaleFactor`), `secrets=0` (`service_role\|BEGIN [A-Z ]*PRIVATE KEY`), `raw_colors=0` (`Color(0x\|Colors.(white\|black\|red\|green\|blue\|grey)` outside `lib/design_system/`) |
| **Android release split-ABI APK build (R8 + obfuscated)** | `cd app; flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols/0.1.0+1` | **PASS** (`exit 0`) | After fixing Gradle wrapper (`8.14.3`) and Play Core deferred-component `-dontwarn` rules in [`proguard-rules.pro`](../app/android/app/proguard-rules.pro): built `app-armeabi-v7a-release.apk` (`32,572,232` bytes / `31.1 MB`), `app-arm64-v8a-release.apk` (`42,354,898` bytes / `40.4 MB`), `app-x86_64-release.apk` (`48,679,115` bytes / `46.4 MB`) + `.symbols` (`app.android-arm.symbols` `3,044,540` B, `app.android-arm64.symbols` `3,559,056` B, `app.android-x64.symbols` `3,560,232` B). *(Debug-signed test build prior to live `dart_defines.json`, `google-services.json`, and `key.properties`.)* |

### Passing Test Suites Included in the 34 Cases

1. `app/test/core/logger_test.dart` — bounded ring buffer + privacy sanitization (redacts bodies, JWTs, SDP, ICE candidates, secrets)
2. `app/test/data/local/chat_local_store_test.dart` — Drift `NativeDatabase.memory()` schema, keyset pagination, outbox enqueue/failure/retry/dedupe, soft delete, retention pruning, strict `CHECK` constraints, call history records
3. `app/test/design_system/contrast_test.dart` — WCAG 2.2 AA contrast luminance checks (`>= 4.5:1` text, `>= 3.0:1` UI) across light & dark palettes
4. `app/test/design_system/gallery_widget_test.dart` — Design Gallery layout overflow/contrast verification across sizes (`320x640`, `360x800`, `412x915` etc.) at `2.0x` text scale
5. `app/test/features/pairing/pairing_flow_test.dart` — Pairing controller & Onboarding / Invite / RecoveryCode offline-acknowledgment gating + `2.0x` layout safety
6. `app/test/features/chat/chat_flow_test.dart` — Outbox queue/reconnect flush, ConversationScreen at `2.0x` text scale
7. `app/test/features/calls/adaptation_policy_test.dart` — Adaptive bitrate ladder hysteresis & audio-first video pause/resume
8. `app/test/features/calls/call_flow_test.dart` — `CallController` + `FakeCallEngine` outgoing/glare/audio-first/resume/end transitions & `2.0x` call screens + `DiagnosticsScreen`
9. `app/test/features/settings/settings_security_test.dart` — `AppLockNotifier`, `EncryptionDisclosureScreen` (honest non-E2EE MVP text disclosure), `PermissionsReliabilityScreen`, `SettingsPrivacyScreen`

---

## 2. Checks Not Run or Environment-Blocked

These checks were **not** skipped silently; they could not execute yet without external cloud deployment, Docker, or physical Android phones:

| Check | Status | Exact Observed State / Blocker |
|---|---|---|
| **Supabase RLS policy tests** (`supabase/tests/rls_policy_test.sql`) | **BLOCKED (NOT RUN)** | Local Docker Desktop daemon (`dockerDesktopLinuxEngine`) was not running. Remote project `kigdrctgconahsxexuqy` requires the owner account's Supabase access token (`sbp_...`) to push migrations. |
| **Supabase Edge Functions runtime / deploy verification** (`supabase/functions/*`) | **NOT RUN / NOT DEPLOYED YET** | Authored and code-aligned (`notify-incoming-call` fixed to include `caller_id` in FCM data payload matching `FcmGateway`); awaiting owner Supabase access token (`sbp_...`) + TURN/FCM secrets for live deployment. |
| **Two-device physical Android call & impairment matrix** (`docs/testing-checklist.md` Tier 5) | **BLOCKED (NOT RUN)** | `adb devices` reported 0 attached devices and `emulator -list-avds` reported 0 AVDs; also awaits live migrated Supabase backend, Cloudflare Calls TURN secrets, Firebase `google-services.json` + FCM secret, and release keystore signing. |
| **Milestone M8 (Client-side text E2EE / `libsignal`)** | **DEFERRED BY DESIGN** | Intentionally excluded from MVP until core reliability and M8 cryptographic audit criteria pass (documented truthfully in-app on `EncryptionDisclosureScreen` and in `docs/known-limitations.md`). |
