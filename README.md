# DuoLink

Private, Android-first two-person messaging and 1:1 audio/video calling app.

> **Honest MVP Encryption Summary**
> - **Voice & video media:** End-to-end encrypted peer-to-peer via WebRTC **DTLS-SRTP** (TURN relays cannot inspect media payloads).
> - **Signaling & messages in transit:** Protected with **TLS / HTTPS / WSS**.
> - **Stored messages & call metadata:** Protected in PostgreSQL with strict two-member **Row Level Security (RLS)** and encrypted at rest, **but NOT client-side end-to-end encrypted (E2EE)** in MVP. Database administrators with `service_role` access can read stored text until gated post-MVP milestone M8 ships and passes audit.

## Architecture at a Glance

- **Client (`app/`):** Flutter (`3.38.7` / Dart `3.10.7`), feature-first clean layering (`presentation/`, `application/`, `domain/`, `data/`), Riverpod `Notifier` state, `go_router` single-conversation navigation, Drift SQLite local cache + offline outbox (`PRAGMA journal_mode=WAL; synchronous=FULL`), `flutter_secure_storage`, `local_auth`, `flutter_webrtc`, `firebase_messaging`.
- **Backend (`supabase/`):** Self-hostable Supabase PostgreSQL schema with DB-trigger enforcement (`<= 2` active members per space), single-use hashed invites (15-minute expiry, 5-attempt lockout), private Realtime Broadcast authorization (`realtime.messages` RLS), and Deno Edge Functions (`create-space`, `create-invite`, `redeem-invite`, `turn-credentials`, `notify-incoming-call`, `revoke-sessions`, `delete-space-data`).

## Quick Start

1. Configure backend, TURN relay, Firebase, and Android settings:
   - [docs/backend-setup.md](./docs/backend-setup.md)
   - [docs/turn-guide.md](./docs/turn-guide.md)
   - [docs/android-setup.md](./docs/android-setup.md)
   - [docs/build-and-release.md](./docs/build-and-release.md)
2. Copy client defines and add your public Supabase URL and publishable key:
   ```bash
   cp app/dart_defines.example.json app/dart_defines.json
   ```
3. Run code quality checks and tests:
   ```bash
   cd app
   flutter pub get
   dart format --output=none --set-exit-if-changed .
   flutter analyze --fatal-infos
   flutter test --test-randomize-ordering-seed random
   ```
   If regenerating Drift database code on Dart 3.10.x:
   ```bash
   dart run build_runner build --force-jit
   ```

## Documentation Map

- [docs/adr/0001-stack.md](./docs/adr/0001-stack.md) — Verified stack & locked versions
- [docs/architecture.md](./docs/architecture.md) — Runtime topology & data flow
- [docs/design-system.md](./docs/design-system.md) — Semantic tokens, WCAG AA contrast & typography
- [docs/risks.md](./docs/risks.md) — Threat & operational risk register
- [docs/backend-setup.md](./docs/backend-setup.md) — Supabase migrations, RLS & Edge Functions
- [docs/turn-guide.md](./docs/turn-guide.md) — Cloudflare Calls TURN & coturn guide
- [docs/android-setup.md](./docs/android-setup.md) — Android 14+ FGS, full-screen intent & FCM
- [docs/build-and-release.md](./docs/build-and-release.md) — Sideloaded release APK build & signing
- [docs/testing-checklist.md](./docs/testing-checklist.md) — Automated + two-device verification plan
- [docs/known-limitations.md](./docs/known-limitations.md) — Honest constraints & force-stop behavior
- [docs/costs-and-ops.md](./docs/costs-and-ops.md) — Free-tier limits, estimates & secret rotation
- [docs/troubleshooting.md](./docs/troubleshooting.md) — Common failure diagnostics
- [docs/evidence-report.md](./docs/evidence-report.md) — Latest factual test/build execution log
