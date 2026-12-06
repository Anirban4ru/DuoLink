# AGENTS.md — DuoLink Agent Guidance

This repository builds **DuoLink**, an Android-first private two-person messaging and 1:1 audio/video calling app.

## Project Specs & Precedence

- Primary spec in repo: [Duolink Build Prompt.md](./Duolink%20Build%20Prompt.md) (companion architecture/UX/milestone spec; check [docs/adr/0001-stack.md](./docs/adr/0001-stack.md) once M0 creates it).
- Resolve guidance conflicts in strict order:
  1. DuoLink security, privacy-honesty, and product requirements
  2. Current official Flutter / Dart / Android / Supabase / `flutter_webrtc` documentation
  3. DuoLink workspace skills in `.agents/skills/`
  4. Installed global `flutter` plugin skills and general agent preferences
- Always inspect `pubspec.yaml`, `pubspec.lock`, and `docs/adr/0001-stack.md` before assuming dependencies. Do not force packages that diverge from the committed ADR/codebase without noting the discrepancy and asking first.

## Workspace Skills Map (`.agents/skills/`)

Activate the relevant skill before working in its area (complements the globally installed official `flutter` plugin skills and `flutter_a11y_agent`):

| Task Area | Workspace Skill | Installed Official Companion Skills |
|---|---|---|
| Theme tokens, light/dark UI, states, a11y, visual review | `duolink-ui-craft` | `flutter-build-responsive-layout`, `flutter-fix-layout-issues`, `flutter_a11y_agent` |
| Feature modules, Riverpod/state, Drift outbox, `go_router`, async/Result | `duolink-flutter-architecture` | `flutter-apply-architecture-best-practices`, `flutter-setup-declarative-routing` |
| Supabase schema, migrations, 2-member RLS, private Broadcast, Edge Functions | `duolink-supabase-backend` | — |
| WebRTC `CallEngine`, STUN/TURN, negotiation, ICE restart, audio, FCM, Android FGS/FSI | `duolink-webrtc-calling` | — |
| Flutter UI performance, 1 Hz `getStats`, adaptive video ladder, Audio-first, Diagnostics | `duolink-performance-data-saver` | — |
| Threat model, `flutter_secure_storage`, log redaction, honest encryption copy, M8 E2EE gate | `duolink-privacy-security` | — |
| Unit/Drift/widget/RLS tests, 2-device matrix, sideloaded APK release, honest evidence | `duolink-testing-release` | `dart-add-unit-test`, `dart-run-static-analysis`, `flutter-add-widget-test`, `flutter-add-integration-test` |

## Standing Non-Negotiables

- **No fake functionality or invented evidence:** Every visible control works; never fabricate test results or device/network checks not actually executed.
- **No unverified E2EE claim:** Keep MVP privacy copy honest until gated M8 passes audit.
- **Zero committed secrets or logged sensitive payloads:** Never commit keys or log message bodies, tokens, SDP, or ICE candidates.
