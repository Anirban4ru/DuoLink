# DuoLink — Product Understanding, Architecture, UX Spec and Phased Plan

*Prepared 6 Dec 2026. Companion to `DUOLINK_ANTIGRAVITY_MASTER_PROMPT.md` (the file to paste into Antigravity). Every provider limit below is a snapshot from that date. Re-verify before you rely on it.*

---

## A. Product understanding

**What it is.** A private messaging and audio/video calling app for exactly two people (you and your girlfriend), Android first, built on a ₹0 development budget with Google Antigravity.

**Core promise.** Private communication for two people, with excellent voice/video quality and intelligent data efficiency.

**Constraints**
- Exactly two authorized accounts. No public search, no open sign-up, no groups, feeds or ads.
- ₹0 for development and early testing (open source plus free tiers). Production-quality calling will not stay free forever, and this document says where the costs appear.
- Audio-first adaptation. Latency is minimized, never "zero".
- No claim of end-to-end encryption (E2EE) unless the implementation truly supports it.
- No paid proprietary calling SDK. No custom cryptography.

**Non-goals (MVP):** media sharing, voice notes, reactions, editing, search, iOS, desktop, PiP, groups.

**Assumptions I made (change any of them)**
1. The MVP distributes as a sideloaded APK to two phones. Play Store publishing is optional later.
2. Owner and partner are both on Android 10+ (minSdk 24 is the floor imposed by the WebRTC/libsignal wrappers I checked).
3. Both are mainly in India, so TURN anycast and Supabase region should be chosen near you (e.g. Mumbai/Singapore if available on your plan).
4. Message history is kept until either person deletes it (configurable retention).
5. You are comfortable with a *backend that can technically read messages* in the MVP, as long as the app says so honestly. E2EE for text is a gated post-MVP milestone (M8), not an MVP promise.

---

## B. Technical architecture

### B1. Recommended stack

| Layer | Choice | Why / alternative considered |
|---|---|---|
| App | **Flutter + Dart**, Android first | One codebase, keeps iOS open. Native Kotlin would give tighter control of Telecom/foreground-service behaviour but doubles the work and kills iOS. A web app was rejected: background incoming calls, foreground service and audio routing are materially worse. |
| Real-time media | **WebRTC via `flutter_webrtc`** (pub.dev shows 1.6.3 at time of writing; pin and verify) | Mature, Opus built in, `getStats` and `RTCRtpSender.setParameters` give the controls the data-saver needs. Alternative: LiveKit SDK (open source, but you would host an SFU you do not need for 2 people). |
| Audio codec | **Opus** | Standard for WebRTC voice; use in-band FEC, DTX. |
| Video codec | **VP8 default**, H.264 only if measured better on your two phones | VP8 is royalty-free and universally supported in WebRTC. H.264 can be hardware-accelerated on many phones but varies by device. Decide by testing, not assumption. |
| Backend | **Supabase** (Auth, Postgres + RLS, Realtime, Edge Functions) | Free tier covers two users easily. Alternative: a tiny Node/Fastify + WebSocket server on a VPS (more control, a paid host, you operate it). |
| Signaling | **Supabase Realtime Broadcast on private channels with Realtime Authorization (RLS)**; durable call state in a `calls` table | Ephemeral SDP/ICE does not need to be stored. Fallback: signaling rows in a table with RLS + Postgres Changes (durable but chattier). |
| TURN | **Primary: Cloudflare Realtime TURN** with short-lived credentials minted by an Edge Function. **Alternative: self-hosted coturn** with `use-auth-secret` REST credentials. | Managed TURN means no server to run. Coturn gives full control but needs a public VPS (cost, ops, hardening). |
| Push | **FCM** (free) high-priority data messages | The only practical way to wake an Android app for an incoming call. |
| Local storage | **Drift (SQLite)** for messages/outbox; **flutter_secure_storage** for tokens and keys | |
| State/routing | **Riverpod** + **go_router** | Testable, explicit dependencies. |

### B2. Mobile architecture
Feature-first modules with strict layering: `presentation → application (controllers/notifiers) → domain (entities, interfaces) → data (Supabase, Drift, WebRTC adapters)`. WebRTC lives behind a `CallEngine` interface so it can be faked in tests. UI never touches `RTCPeerConnection` directly. Logging is structured and **never** includes message bodies, tokens, SDP or ICE candidates.

### B3. Backend and signaling
- **Auth:** Supabase email + password with **public sign-ups disabled**. The owner account is bootstrapped once; the partner is created by an Edge Function after redeeming an invite.
- **Membership:** `spaces` (one row) and `space_members` (max 2 active, enforced by trigger + unique constraint). Every table has RLS keyed on `is_active_member(space_id)`.
- **Realtime lifecycle:** one connection; join channels on foreground, leave on background/logout; on reconnect run a catch-up query by server sequence number.
- **Rate limits and abuse:** invite redemption attempt counter, Edge Function throttling, body size limits, one active call per space.
- **Retention:** configurable message retention; hard delete; ended `calls` rows purged by schedule.
- **Secrets:** service-role key, FCM service account and Cloudflare TURN API token exist only as Edge Function secrets. The app ships only the Supabase URL and anon key.

### B4. Pairing (simplest secure approach)
Compared: magic links (depend on email deliverability and can leak via link previews), QR/one-time codes, device binding.
**Recommendation:** owner generates a one-time invite code (≥ 8 chars from a 32-symbol alphabet, shown as QR and text) valid 15 minutes, stored only as a hash, single-use, max 5 attempts, delivered in person or via a channel you trust. The partner redeems it, sets a password, and the Edge Function creates her account and closes the space (max 2). Each device registers an FCM token; either user can revoke the other device's sessions from Settings. Recovery: at setup each user is shown a one-time recovery code to store offline; if both are lost, the owner resets the space from the Supabase dashboard (documented runbook).

### B5. WebRTC connection flow
1. Caller inserts a `calls` row (state `ringing`). A database webhook triggers the `notify-incoming-call` Edge Function → FCM → callee device.
2. Callee shows the incoming-call UI and joins `call:<id>`.
3. Both fetch short-lived TURN credentials from the `turn-credentials` Edge Function (TTL ~1 h).
4. Callee accepts → caller creates the offer → callee answers → trickle ICE both ways.
5. Policy: `iceTransportPolicy: all`, STUN first, TURN fallback. A debug option forces relay to test TURN.
6. Monitoring: ICE/connection state plus `getStats` every second. On `disconnected` for ~3 s or a network-type change, the caller triggers an **ICE restart**; give up after ~30 s → `failed`.
7. Mid-call video enable/disable uses the "perfect negotiation" pattern (callee is the polite peer).

**Important:** a public STUN server does **not** replace TURN. Some mobile carriers (symmetric NAT) and restrictive Wi-Fi networks require relay, and relay is the one recurring cost.

### B6. Push and Android background behaviour
- FCM high-priority data message → `FirebaseMessaging` background handler → show a full-screen incoming-call notification (evaluate `flutter_callkit_incoming` or a native `CallStyle` notification; keep whichever passes device tests).
- On Android 14+, apps with calling functionality get the full-screen-intent permission by default when installed from Google Play, but Android also provides `canUseFullScreenIntent()` and a settings screen for the user to grant it. A sideloaded APK may need the user to grant it. The app must check, explain, and degrade to a heads-up notification.
- Active calls run in a **foreground service** with the appropriate types (microphone, camera). Android 14+ requires declaring the type and its permission, and restricts starting camera/microphone services from the background, so test accepting a call from a notification on API 34+.
- Battery optimization and OEM task killers (Xiaomi, OPPO, Vivo, etc.) can delay FCM. The app includes a guided "reliability" screen but cannot fully fix this.
- **Force-stopped apps do not receive FCM until the user opens the app again.** This is an Android rule, not a bug. Normal backgrounding and process death are fine.
- Push payloads carry **no message text** (it would pass through Google's servers).

### B7. Encryption and privacy: what is and is not claimed
| Data | MVP protection | Honest label |
|---|---|---|
| Signaling, API | TLS | "Encrypted in transit" |
| Call media | WebRTC DTLS-SRTP between the two devices. TURN relays encrypted packets and cannot decode media. | "Calls are encrypted between devices" |
| Fingerprint trust | DTLS fingerprints travel through the signaling backend. A compromised backend could substitute them (man-in-the-middle). | Mitigation: signed identity keys + verifiable safety number (M8) |
| Messages | Stored in Postgres (encrypted at rest by the provider); readable by the backend operator | **Not end-to-end encrypted** |

**Phase M8 (gated):** E2EE for text. A community Dart wrapper, `libsignal`, exists on pub.dev (9.0.1 at time of writing, Android SDK 24+, Double Ratchet/X3DH). It is a third-party wrapper, so Antigravity must audit maintainer activity, release history, security policy and test coverage before adopting it, and implement persistent (not in-memory) stores. If it fails that audit, the app stays honestly non-E2EE. No hand-rolled protocol under any circumstance.

**Metadata the backend always sees:** who, when, message size, call times and duration, IP addresses at connection, device push tokens.

### B8. Threat model (two-person scope)
| Threat | Impact | Mitigation |
|---|---|---|
| Account takeover | Reads history, impersonates | Strong password, email-verified, session revocation, rate-limited auth, optional app lock |
| Stolen/unlocked device | Local data exposed | Biometric app lock, secure storage, remote session revoke, no message content in notifications on lock screen (setting) |
| Compromised backend / operator | Reads messages, tampers with signaling | MVP: disclosed limitation. M8: E2EE + safety number |
| Malicious invitation | Third account joins | Hashed single-use short-TTL code, attempt limit, 2-member trigger, sign-ups disabled |
| Signaling manipulation | Hijacked/forged calls | Authorization on channel by RLS, `call_id` bound to the members, one active call, message sequence/dedupe |
| TURN operator visibility | Sees IPs, volume, timing | Media stays DTLS-SRTP encrypted; metadata exposure disclosed |
| Push provider | Sees a wake-up event | No content in payload |

### B9. Data-saver algorithm (summary; full spec is in the master prompt)
- Inputs (1 Hz from `getStats`): available outgoing bitrate, loss, RTT, jitter, fps, quality-limitation reason (bandwidth/CPU), network type, thermal state if available, audio concealment.
- Modes: **Auto**, **Data Saver**, **High Quality**, **Audio Only**.
- A rung **ladder** (resolution, fps, max bitrate) controlled by `RTCRtpSender.setParameters`. Down-shift fast (≈5 s of bad evidence), up-shift slowly (≈20 s stable with headroom), minimum dwell between changes ≈10 s: this is the hysteresis that prevents visible oscillation.
- Audio protected first: when the network is too poor, drop video entirely before audio degrades, show a banner, and offer to resume.
- All thresholds are tunable constants, shipped as *starting points to calibrate on real devices*, never guarantees.

### B10. Costs (verified 6 Dec 2026; re-check before relying)
| Item | Finding | Source |
|---|---|---|
| Supabase Free | Realtime: 200 concurrent connections, 100 messages/s, 256 KB broadcast payload. Free tier also reported at 500 MB DB, 5 GB bandwidth/month, and **free projects pause after 7 days of inactivity** (third-party article: confirm on Supabase's own pricing page). | supabase.com/docs/guides/realtime/limits; dev.to "Supabase Pricing 2026" |
| Supabase Pro | US$25/month per project (includes 500 Realtime connections, 250 GB bandwidth) | supabase.com/pricing |
| Cloudflare Realtime TURN | First 1,000 GB/month free (shared with SFU), then US$0.05/GB; billing is by data sent from Cloudflare to the client; free STUN at stun.cloudflare.com. **One docs page words this as "free when used with the SFU, otherwise US$0.05/GB", which conflicts with the pricing pages. Confirm in your dashboard before launch.** | developers.cloudflare.com/realtime/pricing, /realtime/turn/ |
| FCM | Free | firebase.google.com |
| Play Console | One-time registration fee (check current amount). Not needed for sideloaded APK. | Not re-verified |
| Self-hosted coturn | VPS monthly fee + bandwidth; prices not verified here | — |

**TURN bandwidth estimate (assumptions, not guarantees):** Opus voice ≈ 32 kbps payload + ~16 kbps packet overhead ≈ 48 kbps ≈ 22 MB/h per direction → ≈ 40–45 MB per relayed call-hour (both directions). Video averaging 600 kbps ≈ 270 MB/h per direction → ≈ 0.5 GB per relayed video call-hour. At those figures 1,000 GB covers roughly 1,800 relayed video hours/month. The share of calls that actually need relay is unknown until measured on your carriers. **Instrument and measure it.**

| Scenario | Setup | Expected cost |
|---|---|---|
| 1. Local dev | Supabase CLI (Docker) local stack, Firebase project, STUN only, test on LAN | ₹0 |
| 2. Private test | Supabase Free, Cloudflare TURN free allowance, FCM, sideloaded APK | ₹0 within limits; project pauses after inactivity; must verify TURN allowance |
| 3. Reliable ongoing | Supabase Pro (US$25/mo ≈ the main fixed cost) + Cloudflare TURN (likely inside free allowance for two people) + optional domain + optional Play fee | ≈ US$25/month plus optional items; exchange-rate and taxes not included |

### B11. Key risks
1. Incoming calls on aggressive OEM ROMs and with force-stopped apps.
2. `flutter_webrtc` / Android audio routing (Bluetooth, speaker) edge cases.
3. Video encoder variance across phones (VP8 vs H.264, thermal throttling).
4. Free-tier pausing and unverified TURN free-tier wording.
5. Third-party Dart libsignal wrapper maturity (M8).
6. Android foreground-service and full-screen-intent policy changes between OS versions.

---

## C. Product and UX specification

### C1. Design direction
Calm, intimate, instrument-like. Quiet neutral surfaces, **one** restrained accent, strong typographic hierarchy, little ornament. Familiar WhatsApp-style message ergonomics with Signal-like restraint. No gradients, glows, blobs, glass or emoji-as-icons.

**Palette (refined from the earlier muted-green idea; rationale: a desaturated deep green-teal reads as private/natural without looking like WhatsApp's saturated green or Signal's blue).**

| Token | Light | Dark |
|---|---|---|
| `surface/base` | #F6F5F2 | #121513 |
| `surface/raised` | #FFFFFF | #1A1E1C |
| `surface/sunken` | #ECEAE5 | #0D0F0E |
| `text/primary` | #171A18 | #ECEFEC |
| `text/secondary` | #55605A | #A3ADA6 |
| `accent/primary` | #1F6F5C | #6BC4A6 |
| `accent/onPrimary` | #FFFFFF | #0B1411 |
| `bubble/outgoing` | #1F6F5C (white text) | #24493F (primary text) |
| `bubble/incoming` | #E9E7E1 | #222826 |
| `status/ok · warn · danger` | #2E7D4F · #9A6A00 · #B3261E | #7FD39D · #E0B04A · #F2928C |

Antigravity must **compute and record WCAG contrast ratios** (text ≥ 4.5:1, large text/UI ≥ 3:1) and adjust any failing token. These hex values are a starting proposal, not final.

**Type:** one family, **Inter** (SIL OFL, bundled as an asset, no runtime font download). Scale: 12/14/16/18/22/28 with fixed weights 400/500/600. Respect system text scaling to at least 200%.
**Spacing:** 4-pt grid (4, 8, 12, 16, 24, 32). **Radii:** 4, 8, 12, 20, full (bubbles 16 with a 4 tail-corner). **Elevation:** at most 3 levels, mostly borders in dark theme. **Icons:** one set (Lucide, ISC license, or Material Symbols, Apache 2.0). Verify licence and pick one. **Motion:** 120 / 200 / 320 ms, ease-out for entering, ease-in for exiting, respects "reduce motion".

### C2. Navigation
There is no inbox and no tab bar. Launch → (if paired) the single conversation. App bar: partner name + connection/presence state, voice and video buttons, overflow menu → *Call history*, *Settings & privacy*, *Connection diagnostics*.

### C3. Screens and states
| Screen | Must include |
|---|---|
| **Onboarding / pairing** | Owner: create account → generate invite (QR + code, countdown, regenerate/revoke) → waits for partner. Partner: enter/scan code → set password → done. Clear errors: expired, used, too many attempts, space full. Recovery-code step. |
| **Conversation** | Message list with date separators, grouped bubbles, status ticks (sending/sent/delivered/read/failed with retry), reply, copy, delete; composer with multi-line growth; paginated history; offline banner; empty state (first message prompt); connection state. |
| **Incoming call** | Full-screen: partner name/avatar-initial, call type, **Decline** and **Accept** (large, separated targets, ≥ 56 dp), lock-screen presentation, fallback heads-up notification. |
| **Outgoing / connecting** | Status text for each state: ringing, connecting, reconnecting, busy, declined, no answer, failed. Cancel button. |
| **Active voice call** | Duration, quality indicator (derived from real stats), mute, speaker/audio-route selector, end. Proximity sensor behaviour. |
| **Active video call** | Remote video full-bleed, local preview (draggable corner), mute, camera on/off, flip camera, audio-only, end; controls auto-hide; quality banner and "video paused to protect audio" state with resume. |
| **Call history** | Direction, type, outcome (missed/declined/completed), duration, call-back action. |
| **Settings & privacy** | Account, devices & sessions (revoke), app lock, notification options, read-receipt/typing toggles, **Data mode** (Auto / Data Saver / High Quality / Audio Only), theme (system/light/dark), honest "What is and isn't encrypted" screen, retention, export/delete my data, version/licences. |
| **Diagnostics** | Live RTT, loss, jitter, bitrate, selected ICE path (direct vs relay), codec, resolution/fps, measured data used this call; history of last calls. Shown only when real values exist. |
| **System states** | Permission rationale and "open settings" for mic/camera/notifications/full-screen intent; offline; reconnecting; session expired; server unreachable; battery-optimization guidance. |

### C4. Accessibility and quality bar
Touch targets ≥ 48 dp, TalkBack labels on every control, contrast verified, no colour-only meaning, text scaling to 200% without clipping, reduce-motion support, landscape support for video calls. Every visible control works. No placeholder text, fake charts or dummy data in the final build.

---

## D. Phased implementation plan

| # | Milestone | Objective | Likely files/modules | Depends on | Acceptance | Tests | Main risks | Exit |
|---|---|---|---|---|---|---|---|---|
| **M0** | Inspect + decide | Audit environment, verify docs, write ADRs and risk list | `docs/adr/0001-stack.md`, `docs/risks.md` | — | Tool versions and device list recorded; ADR approved | — | Missing SDKs/devices | ADR + plan committed, app not yet started |
| **M1** | Foundations + design system | Flutter project, lints, CI script, tokens, components, themes | `app/lib/design_system/*`, `core/*`, `docs/design-system.md` | M0 | Component gallery (debug-only) in light/dark; contrast report | Widget/golden tests, analyzer | Over-design | Builds, analyzes, gallery verified |
| **M2** | Backend + pairing | Schema, RLS, invites, 2-member limit, Edge Functions, onboarding UI | `supabase/migrations/*`, `functions/*`, `features/pairing/*` | M1 | Two devices pair; third account cannot join; code expiry/reuse blocked | pgTAP/SQL policy tests, Edge Function tests, integration | Misconfigured RLS | Policy test suite green; evidence report |
| **M3** | Messaging | Realtime chat, outbox, retry, pagination, receipts | `features/chat/*`, `data/local/*` | M2 | Offline→online delivery; ordering; no duplicates | Unit, widget, two-device test | Duplicates, ordering | Chat works across restart/offline |
| **M4** | Voice calls | Signaling, TURN creds, call state machine, audio routing | `features/calls/*`, `supabase/functions/turn-credentials` | M2 | Call connects on two devices, different networks | State-machine unit tests, device test log | NAT/relay, audio focus | Voice call evidence |
| **M5** | Video + data saver | Video, ladder, modes, stats, diagnostics | `features/calls/adaptation/*`, `features/diagnostics/*` | M4 | Adaptation observed with throttled network; no rapid oscillation | Policy unit tests (simulated stats), throttled device test | Encoder variance | Measured data-use table recorded |
| **M6** | Push + lifecycle | FCM, full-screen incoming call, foreground service, permissions | `features/calls/incoming/*`, Android manifest/native | M4 | Incoming ring from background/locked; honest force-stop note | Manual matrix across API levels/OEMs | OEM restrictions | Test matrix with real results |
| **M7** | Hardening + release | Rate limits, retention, app lock, docs, APK | `docs/*`, `scripts/*` | M3–M6 | All Definition-of-Done items evidenced | Full suite + manual | Scope creep | Signed APK + docs + evidence report |
| **M8** | *Gated, post-MVP* | E2EE text + safety number | `features/security/*` | M7 | Library audit passes; verified interop test | Crypto test vectors | Wrapper maturity | Only then update privacy copy |

Later (after M7/M8): media sharing, voice notes, reactions, edit, search, richer diagnostics, iOS/desktop.

---

### Sources checked 6 Dec 2026
- Supabase Realtime limits: https://supabase.com/docs/guides/realtime/limits
- Supabase pricing: https://supabase.com/pricing
- Cloudflare Realtime pricing/TURN: https://developers.cloudflare.com/realtime/pricing/ and https://developers.cloudflare.com/realtime/turn/
- Android full-screen intent limits: https://source.android.com/docs/core/permissions/fsi-limits
- Play foreground-service / FSI policy: https://support.google.com/googleplay/android-developer/answer/13392821
- flutter_webrtc: https://pub.dev/packages/flutter_webrtc
- libsignal (Dart): https://pub.dev/packages/libsignal
