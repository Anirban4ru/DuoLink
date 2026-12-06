---
name: duolink-privacy-security
description: >-
  Governs DuoLink client security, threat-model enforcement, flutter_secure_storage
  credential lifecycle, privacy-safe structured logging with mandatory redaction,
  least-privilege Android configuration, honest encryption disclosures, and the
  gated post-MVP M8 libsignal E2EE audit rules. Use when handling auth tokens,
  recovery codes, biometric app lock, logging/diagnostics, Android backup/manifest
  security, privacy copy, or any cryptographic/E2EE work.
---

# DuoLink Privacy, Client Security & Honest Claims

*Incorporates Flutter application security, `flutter_secure_storage`, and production logging patterns adapted from `ariaramin/flutter-skills` (`flutter-application-security-engineering`, `flutter-secure-storage-security-engineering`, `flutter-production-logging`, `Copyright (c) 2026 ariaramin`, MIT License).*

Protect user data without inventing cryptography or overstating guarantees. Remember the core invariants:
- `client-side validation != server-side authorization`
- `obfuscation != secret protection`
- `biometric app lock != backend authorization`
- `WebRTC DTLS-SRTP media != E2EE text messaging`

Read [DuoLink Threat Model, Redaction & M8 Audit Reference](./references/threat-model-and-privacy.md) when reviewing logs, storage, Android security config, or privacy disclosures.

## Non-negotiable privacy & security rules

1. **Truthful encryption disclosures (never exaggerate MVP security).**
   - **API & signaling:** State accurately: *"Encrypted in transit (TLS)"*.
   - **Voice & video calls:** State accurately: *"Calls are encrypted between devices (DTLS-SRTP). TURN relays encrypted media packets and cannot decode audio or video; however, signaling passes through the backend."*
   - **Text messages (MVP):** State explicitly in *Settings & privacy* -> *"What is and isn't encrypted"*: **Messages are stored on the backend (encrypted at rest by the hosting provider) and are readable by the backend operator — NOT end-to-end encrypted in the MVP.**
   - **Metadata always visible:** Disclose clearly that backend/TURN/push see who messaged/called, timestamps, message size, call duration, connection IP addresses, and push tokens.
2. **Zero custom cryptography & gated M8 E2EE.**
   - Never roll custom ciphers, homegrown key exchange, XOR/AES wrapper hacks, or unauthenticated encryption.
   - Text E2EE (Milestone **M8**) is **gated and post-MVP**: before adopting `libsignal` (or any wrapper), audit its maintainer activity, release history, open security advisories, license, and vector test coverage, and implement **persistent** (non-in-memory) signal/identity/prekey stores plus verifiable **safety numbers**. If the wrapper fails audit, keep DuoLink honestly non-E2EE.
3. **Zero server secrets in the mobile client.**
   - Only the Supabase project URL and publishable/anon key belong in client build config.
   - Never embed `service_role`, TURN API tokens, FCM service-account keys, or shared hardcoded invite passwords/secrets in Dart code, assets, `--dart-define`, or native Android resources.
4. **Secure local credential storage (`flutter_secure_storage`).**
   - Wrap `FlutterSecureStorage` behind a single typed `CredentialStore` boundary with centralized key names and `AndroidOptions`. Never store full chat history in secure storage (keep chat in Drift; store only auth session tokens, app-lock secret/salt, or M8 identity keys in secure storage).
   - Guard token refresh vs logout with an explicit **session generation/epoch** so an in-flight token refresh can never resurrect credentials after logout or remote session revocation.
   - Configure Android backup/data-extraction rules (`android:allowBackup="false"` or explicit `data_extraction_rules.xml` / `full_backup_content.xml`) so Android cloud backup does not extract tokens or undecryptable Keystore blobs onto another device.
5. **Privacy-safe structured logging — zero content leakage.**
   - Route all app logs through one `AppLogger` + `LogSanitizer` before any console, file, or diagnostics export sink. Remember `debugPrint` still prints in release unless gated (`kDebugMode`).
   - **Strictly forbidden in logs, crash diagnostics, or exported diagnostics:** message text/bodies, display names if avoidable, passwords, invite codes, recovery codes, access/refresh tokens, `Authorization` headers, private keys, raw SDP offers/answers, and ICE candidates (which contain IP addresses!).
   - Bound local log buffers by entry count and size, and scrub raw `e.toString()` exception messages before logging/exporting.
6. **Stolen/unlocked device & notification privacy.**
   - Support an optional biometric/PIN app lock (via `local_auth` or OS credentials) that gates local UI access; handle lockout and missing device-credential states cleanly.
   - Offer a setting to hide message previews/content on lock-screen notifications (and remember FCM payloads never carry message bodies at all!).
   - Allow either member to revoke the partner device's/own sessions and push tokens from Settings, and keep invite codes hashed, 15-minute TTL, single-use, and offline-recoverable via a documented recovery code flow.

## Workflow when modifying auth, storage, or logging

1. Classify every new field (`public`, `user-sensitive`, `credential`, `cryptographic`, `server-only`, `operational-metric`).
2. Verify enforcement sits at the authoritative boundary (Supabase RLS/Edge Function for membership, revocation, and invite limits; Android Keystore/`flutter_secure_storage` for local tokens).
3. Run static secret & log-hygiene checks across `lib/`, `android/`, and `supabase/` (never commit `.env`, `google-services.json` server keys, keystores, or raw `print()` calls).

## Definition of done

- [ ] Privacy copy in Settings explicitly states MVP text messages are **not** E2EE and accurately describes DTLS-SRTP media + metadata visibility.
- [ ] Zero `service_role`, TURN secrets, FCM private keys, or hardcoded invite secrets anywhere in client code or git.
- [ ] All tokens/keys accessed solely through typed `CredentialStore`; logout vs refresh race prevented; Android backup rules exclude credentials.
- [ ] Logger sanitizes before every sink; zero message bodies, tokens, SDP, ICE candidates, or recovery codes logged or exported.

## Attribution & License

- Incorporates application security, `flutter_secure_storage` lifecycle, and production logging patterns adapted from `ariaramin/flutter-skills` (`skills/flutter-application-security-engineering`, `skills/flutter-secure-storage-security-engineering`, `skills/flutter-production-logging`, `Copyright (c) 2026 ariaramin`), **MIT License**.
