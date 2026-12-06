# DuoLink Threat Model, Redaction & M8 Audit Reference

*Reference for `duolink-privacy-security`. Grounded in `Duolink Build Prompt.md` §B7–B8.*

## 1. DuoLink Two-Person Threat Model Matrix

| Threat | Authoritative Control | Residual Risk (State Honestly) |
|---|---|---|
| **Malicious invitation / 3rd account** | Public sign-ups disabled; invite code `>= 8` chars (32-symbol alphabet), 15-min TTL, hashed in DB, single-use, max 5 attempts, `space_members` 2-member DB trigger | Compromise of shared trusted channel used to pass code before redemption |
| **Account takeover** | Strong password, email verification where enabled, auth rate limits, remote session revocation in Settings, optional biometric app lock | Weak user password reuse or compromised email inbox |
| **Unlocked / stolen phone** | Biometric/device app lock, `flutter_secure_storage` for tokens, remote session revoke from partner device, lock-screen notification privacy option | Active in-memory plaintext while app process is unlocked/running |
| **Compromised backend / operator** | MVP: explicitly disclosed limitation (text readable by backend; DTLS-SRTP fingerprints relayed by signaling). M8: gated E2EE + safety number | Until M8 passes audit, backend could read stored messages or tamper with signaling fingerprints |
| **Signaling hijacking** | Private Broadcast channel (`RealtimeChannelConfig(private: true)`), `realtime.messages` RLS, `call_id` bound to active `space_members`, one active call partial unique index | Compromised member account within the 2-person space |
| **TURN relay inspection** | WebRTC media encrypted via DTLS-SRTP; short-lived scoped TURN credentials (~1 h) | TURN operator observes client IPs, relay timing, and packet/byte volume |
| **Push provider (FCM)** | High-priority data wake-up carries only `call_id` / `call_type` — zero message text | Google sees wake-up timing and device push token |

## 2. Structured Logging Allowlist & Forbidden Fields

- **Safe structured fields:** `eventName` (e.g. `call.ice.restart_triggered`, `chat.outbox.retry_failed`), `timestampUtc`, `component`, `callState`, `iceConnectionState`, `errorCategory` (`timeout`, `rls_denied`, `network_unreachable`), `rung`, `candidateType` (`direct`/`relay`).
- **Strictly forbidden (block/redact before every sink):**
  - `message.body` / `reply_preview` / user-typed drafts
  - `access_token`, `refresh_token`, `Authorization`, `apikey`, `fcm_token`, `turn_credential`/`password`
  - `invite_code`, `recovery_code`, `password`
  - `sdp` (`RTCSessionDescription.sdp`) and `candidate` (`RTCIceCandidate.candidate` — leaks local/public IPs)
  - Raw `e.toString()` when an exception from HTTP/Supabase/SQLite may echo URLs, headers, or row text.

## 3. Gated M8 E2EE Audit Checklist (Post-MVP Only)

Before enabling any E2EE label or implementing M8:
1. Audit candidate library (e.g. `libsignal` on pub.dev): active maintenance, recent releases compatible with current Dart/Flutter/Android minSdk 24+, security policy, license compatibility, and upstream test suite.
2. Verify persistent (encrypted/Drift or secure-storage backed) `IdentityKeyStore`, `PreKeyStore`, `SignedPreKeyStore`, and `SessionStore` — **never** in-memory-only stores that break across restarts.
3. Implement verifiable safety number comparison UI + signed DTLS fingerprint verification (or explicit separation if media fingerprints remain signaling-mediated).
4. Pass deterministic crypto vector & multi-device out-of-order message tests before changing a single word of the privacy copy.
