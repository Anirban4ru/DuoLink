# ADR-0001: DuoLink Technology Stack & Architectural Boundaries

- **Status:** Accepted (Milestone M0)
- **Date:** 2026-12-06
- **Spec Reference:** [Duolink Build Prompt.md](../../Duolink%20Build%20Prompt.md)

---

## 1. Environment & Device Audit (Observed 2026-12-06)

| Component | Observed State | Notes / Impact |
|---|---|---|
| **Host OS** | Windows 11 (`10.0.26300.10075`) | x64 workstation (`C:` has ~197 GB free) |
| **Flutter / Dart SDK** | Flutter `3.38.7` (stable, `C:\flutter`), Dart `3.10.7`, DevTools `2.51.1` | SDK git object db has missing upstream tag objects; remote upgrade zip aborted by network reset. Dependency constraints target Dart `^3.10.7` compatibility rather than `^3.12+`/`^3.14+` packages. |
| **Android Toolchain** | Android SDK at `C:\Users\anirb\AppData\Local\Android\sdk`, `platforms`: 33–37.0, `build-tools`: 34–36.0.0, JDK `21.0.6`, NDK `26–28` | `flutter doctor` flagged unaccepted Android SDK licenses (`flutter doctor --android-licenses`). |
| **Connected Devices / Emulators** | `adb devices`: **none**; `emulator -list-avds`: **none** | No physical Android hardware or AVD currently attached. Windows/Chrome/Edge detected only. |
| **Backend & Cloud CLI** | Docker `29.6.2` (daemon currently stopped), Supabase CLI `3.5.0` (via `npx supabase`), Node `v22.23.5`, Firebase CLI `15.19.0` (logged in as `anirban4ru@gmail.com`) | Local Supabase stack requires starting Docker Desktop; Deno is not globally installed (`supabase functions serve` runs via Docker). |

---

## 2. Decisions

### D1. Mobile Framework: Flutter + Dart (Android-first)
- **Choice:** Single Flutter app under `app/`, Android `minSdk 24` (`Android 7.0+`, required floor for `flutter_webrtc` and gated M8 `libsignal` wrapper), targeting modern Android (`compileSdk 35`/`36` per installed SDK + plugin baselines).
- **Trade-off:** Native Kotlin gives slightly tighter Telecom/FGS ergonomics, at 2x engineering cost and closing iOS. Flutter keeps iOS open while isolating Android-specific FGS/`CallStyle` details behind native Kotlin platform channels (`app/android/...`) + Dart gateways.

### D2. State Management, Routing, Persistence & DI
- **Choice:**
  - **State & DI:** `flutter_riverpod` (`^3.0.0`, Dart 3.10 compatible) with `Notifier`/`AsyncNotifier`/`StreamNotifier` over immutable state and `ProviderScope` overrides at `bootstrap.dart`.
  - **Routing:** `go_router` (`^17.0.0`, Dart 3.10 compatible) with a single-conversation flow (no inbox/tab shell).
  - **Local Store:** `drift` (`^2.30.0`, locked `2.31.0`) + `sqlite3` (`^2.4.6`, locked `2.9.4`) + `sqlite3_flutter_libs` (`^0.5.39`, locked `0.5.42`) using `NativeDatabase` FFI (`sqlite3 3.x` / `drift_dev 2.32+` requires `meta ^1.18.0`, conflicting with Flutter 3.38.7 `flutter_test`'s pinned `meta 1.17.0`; revisit when upgrading to Flutter 3.50+).
  - **Credential Store:** `flutter_secure_storage` (`^11.0.0`) wrapped behind a typed `CredentialStore` interface with `allowBackup=false` / data-extraction exclusion on Android.
- **Boundary Rule:** Strict feature-first layering: `presentation → application → domain → data`. `flutter_webrtc`, `supabase_flutter`, `drift`, and `MethodChannel` never leak into `presentation` or pure `domain` logic.

### D3. Backend, Auth, Realtime & Signaling: Supabase
- **Choice:** Supabase (Auth email+password with public sign-ups disabled, PostgreSQL + strict 2-member RLS, Realtime Broadcast on private channels via `realtime.messages` RLS, Edge Functions in Deno/TypeScript).
- **Trade-off:** Free tier covers 2 users at ₹0 during test, with a documented 7-day inactivity pause risk on Supabase Free; Pro (~US$25/mo) removes pausing.
- **Signaling Split:** Durable call lifecycle (`ringing`, `accepted`, `ended`, etc.) lives in `public.calls` with partial unique index enforcing 1 active call per space; ephemeral SDP/ICE travels over private Realtime Broadcast (`call:<call_id>`).

### D4. Real-Time Calling & STUN/TURN
- **Choice:** `flutter_webrtc` (`^1.6.3` / `1.7.0`, Dart `>=3.3.0` compatible) behind an abstract `CallEngine` interface so all controllers and state machines test headlessly with `FakeCallEngine`.
- **Codecs:** Opus (in-band FEC, DTX) for audio; VP8 default for video (H.264 only after measured hardware benchmarks).
- **STUN/TURN:** Public STUN + short-lived TURN credentials (~1 h TTL) minted by `turn-credentials` Edge Function targeting **Cloudflare Realtime TURN** (primary; verify free allowance in dashboard) or self-hosted `coturn` fallback. `iceTransportPolicy: all` by default + diagnostics-only `relay` toggle.
- **Adaptive Data Saver:** Pure-Dart `AdaptationPolicy` consuming 1 Hz `getStats()` telemetry (`bytesSent`, `packetsLost`, `rtt`, `jitter`, `availableOutgoingBitrate`, `qualityLimitationReason`) driving a 5-rung ladder (`R0_AudioOnly` .. `R4_High`) via `RTCRtpSender.setParameters` with asymmetric hysteresis (~5 s down / ~20 s up / ~10 s min dwell) and audio-first video pausing.

### D5. Push Notifications & Android Calling Lifecycle
- **Choice:** FCM high-priority **data-only** messages (`firebase_messaging`, zero message text in payload) waking an `@pragma('vm:entry-point')` handler + native Android `NotificationCompat.CallStyle` / `CallForegroundService` (`phoneCall|microphone|camera`) and `FullScreenIntent` (`canUseFullScreenIntent()` check + heads-up fallback).
- **Honest Force-Stop Limit:** Android blocks FCM delivery to force-stopped apps until manually reopened; documented in the app's Reliability screen.

### D6. Design System, Typography & Icons
- **Choice:** Custom two-tier `ThemeExtension` tokens + hand-authored light/dark `ColorScheme` (never `fromSeed`), bundled **Inter** font (SIL OFL 1.1, no runtime network font download), and **Lucide** icons (`lucide_icons_flutter`, MIT/ISC).
- **Linting:** `very_good_analysis` (`^10.0.0`, Dart `3.10` compatible) with `strict-casts`, `strict-inference`, `strict-raw-types`.

### D7. Privacy Honesty & Gated M8 E2EE
- **Choice:** MVP explicitly labels text messaging as **not end-to-end encrypted** (encrypted in transit via TLS and at rest by Postgres provider, readable by backend operator) and calls as DTLS-SRTP encrypted between devices (with signaling-mediated fingerprints).
- **M8 Gate:** Text E2EE (`libsignal`) remains gated post-MVP until library maintenance, persistent stores, safety-number UX, and vector tests pass formal audit.

---

## 3. Deviation Log

| Item | Original Spec Reference | Adopted Decision | Rationale |
|---|---|---|---|
| `sqlite3_flutter_libs` vs `sqlite3 3.x` | Modern `sqlite3 3.x` build hooks | Kept `drift 2.31.0` + `sqlite3 2.9.4` + `sqlite3_flutter_libs 0.5.42` for Dart 3.10.7 | `drift_dev >=2.32` / `sqlite3 3.x` triggers `meta ^1.18.0` conflict with Flutter 3.38.7 `flutter_test` (`meta 1.17.0`). |
| Package upper bounds | Latest Dec 2026 pub.dev versions (`go_router 18.x`, `firebase_core 5.x`) | Pinned to Dart `3.10.7`-compatible semver ranges (`^3.0` riverpod, `^17.0` go_router, `^4.0` firebase_core, `^16.0` firebase_messaging) | Host `Flutter 3.38.7` (`Dart 3.10.7`) is active locally; upgrading Flutter failed due to host TCP reset on 1.74 GB archive. |
