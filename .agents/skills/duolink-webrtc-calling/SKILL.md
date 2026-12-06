---
name: duolink-webrtc-calling
description: >-
  Guides DuoLink 1:1 WebRTC voice/video calling, CallEngine isolation,
  signaling over private Supabase Realtime Broadcast + durable calls table,
  ICE/STUN/TURN credential lifecycle, perfect negotiation, ICE restart, audio
  routing, FCM high-priority wake-up, and Android 14+ foreground service &
  full-screen incoming call handling. Use when working on calls/, WebRTC
  adapters, TURN credentials, FCM handlers, CallStyle notifications, audio
  routing, or Android calling permissions/manifests. Verify installed
  flutter_webrtc and firebase_messaging APIs in pubspec.lock before coding.
---

# DuoLink WebRTC Calling & Android Incoming Lifecycle

*Incorporates FCM and runtime permission patterns adapted from `ariaramin/flutter-skills` (`flutter-firebase-messaging`, `flutter-permission-handler-engineering`, `Copyright (c) 2026 ariaramin`, MIT License), paired with DuoLink WebRTC and Android 14+ calling specifications verified against current documentation.*

Keep WebRTC reliable on mobile networks and honest about Android OS boundaries. **Always verify the exact `flutter_webrtc`, `firebase_messaging`, and `permission_handler` signatures in the installed package source (`pubspec.lock`) and current official docs before coding** — never invent unsupported WebRTC APIs.

Read [WebRTC signaling, ICE restart & Android 14+ FGS/FSI reference](./references/webrtc-and-android-lifecycle.md) before implementing call setup, mid-call renegotiation, or incoming-call native/Android code.

## Non-negotiable calling rules

1. **Hide WebRTC behind a `CallEngine` interface.** UI widgets and controllers must never import `package:flutter_webrtc` or hold `RTCPeerConnection` / `MediaStream` objects directly. Expose a clean domain state machine (`idle`, `outgoingRinging`, `incomingRinging`, `connecting`, `connected`, `reconnecting`, `ended`, `declined`, `busy`, `noAnswer`, `failed`) plus `RTCVideoRenderer` handles only at the video surface boundary, and release every track, renderer, and peer connection on dispose.
2. **Authoritative call state + private signaling.**
   - Persist durable call lifecycle (`ringing`, `accepted`, `ended`, etc.) in the Postgres `calls` table (enforcing one active call per space).
   - Exchange ephemeral SDP offers/answers and trickle ICE candidates over a private Supabase Realtime Broadcast channel (`RealtimeChannelConfig(private: true)` on `call:<call_id>`) authorized via `realtime.messages` RLS. Never log SDP or ICE candidates.
3. **STUN + short-lived TURN (never claim STUN replaces TURN).**
   - Fetch short-lived TURN credentials (~1 h TTL) from the `turn-credentials` Edge Function at call setup; never embed Cloudflare TURN API tokens or static coturn secrets in the app.
   - Default `iceTransportPolicy: 'all'` (STUN first, TURN fallback), and provide a diagnostics/debug toggle for `iceTransportPolicy: 'relay'` to verify TURN relay fallback explicitly.
4. **Resilient negotiation & recovery.**
   - **Mid-call video toggle:** Use the WebRTC "perfect negotiation" pattern with the **callee designated as the polite peer** so simultaneous `onRenegotiationNeeded` events resolve deterministically without glare failures.
   - **Network transitions & drops:** Monitor `RTCPeerConnectionState` / `RTCIceConnectionState` and connectivity changes. If `disconnected` persists (~3 s) or the active interface changes (Wi-Fi <-> cellular), trigger an ICE restart (`peerConnection.restartIce()` followed by `createOffer({'iceRestart': true})` and renegotiation), failing cleanly after ~30 s (`failed`).
5. **Audio-first codecs & mobile audio routing.**
   - Prefer **Opus** with in-band FEC and DTX enabled for voice; default to **VP8** for video (evaluate H.264 only after real-device benchmarks on the target Android phones).
   - Route audio explicitly through `flutter_webrtc`'s `Helper` APIs (verify exact installed methods such as `Helper.setSpeakerphoneOn` and `Helper.setSpeakerphoneOnButPreferBluetooth`), support speaker / earpiece / Bluetooth switches + proximity sensor behavior in voice calls, and treat `MediaStreamTrack.enabled` vs `Helper.setMicrophoneMuted` cleanly.
6. **FCM incoming wake-up & Android 14+/15+ foreground service discipline.**
   - Trigger incoming calls via a **high-priority data-only FCM message** containing only minimal call routing IDs (`call_id`, `call_type`) — **never message bodies or sensitive user content**. Validate payloads as untrusted input and verify active membership/call state before displaying UI.
   - Top-level background handler must carry `@pragma('vm:entry-point')`, avoid `BuildContext`/navigation directly, and remain short and isolate-safe.
   - Present an incoming call with `NotificationCompat.CallStyle` / full-screen intent (or evaluated `flutter_callkit_incoming` / native bridge — keep whichever passes real-device testing). On Android 14+ (API 34+), check `NotificationManager.canUseFullScreenIntent()`, explain and link to `ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT` in the reliability setup, and degrade cleanly to a heads-up notification when denied.
   - Declare `FOREGROUND_SERVICE_PHONE_CALL`, `FOREGROUND_SERVICE_MICROPHONE`, and `FOREGROUND_SERVICE_CAMERA` plus `foregroundServiceType="phoneCall|microphone|camera"` only as needed. **Ensure runtime `RECORD_AUDIO` (and `CAMERA` for video) permissions are granted BEFORE starting a microphone/camera foreground service** — starting them without prior runtime grant or from forbidden background states throws `SecurityException` / `ForegroundServiceStartNotAllowedException` on Android 14+.
7. **Be honest about Android OEM & force-stop limits.**
   - Distinguish ordinary backgrounding / process death (where high-priority FCM wakes the app) from **user force-stop** (where Android blocks all FCM delivery until the user manually reopens the app). Document this accurately in the reliability screen; never promise reliable ringing when force-stopped.

## Contextual permission rules

- Never batch-request mic, camera, and notification permissions on first launch (`Duolink Build Prompt.md` §C3).
- Request `POST_NOTIFICATIONS` (Android 13+) during pairing/call-readiness with clear rationale, `RECORD_AUDIO` before starting or accepting a voice call, and `CAMERA` before enabling video.
- Handle `denied`, `permanentlyDenied`, and `restricted` explicitly; offer a user-tapped "Open settings" CTA (never auto-launch Settings) and re-check permission state on `AppLifecycleState.resumed`.

## Definition of done

- [ ] Zero `flutter_webrtc` imports outside `data/calls/` / `CallEngine` adapter; state machine transitions unit-tested with a fake `CallEngine`.
- [ ] TURN credentials minted short-lived via Edge Function; `relay`-forced mode tested.
- [ ] Mid-call camera toggle uses polite-peer perfect negotiation; Wi-Fi <-> cellular switch triggers ICE restart cleanly.
- [ ] FCM background handler is `@pragma('vm:entry-point')`, payload has no message text, Android 14+ FGS types & FSI permissions are checked/degraded gracefully, and force-stop limits are stated honestly.

## Attribution & License

- Incorporates Firebase Cloud Messaging and `permission_handler` engineering patterns adapted from `ariaramin/flutter-skills` (`skills/flutter-firebase-messaging` and `skills/flutter-permission-handler-engineering`, `Copyright (c) 2026 ariaramin`), **MIT License**.
