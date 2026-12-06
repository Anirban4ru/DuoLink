---
name: duolink-testing-release
description: >-
  Governs DuoLink's tiered test suite (pure-Dart unit/fuzz tests, in-memory
  Drift DAO tests, headless Riverpod tests, pinned-device overflow/contrast/a11y
  widget tests, Supabase RLS policy tests), two-device network-impairment call
  verification, sideloaded Android release APK hardening, and honest evidence
  reporting. Use when writing tests, building verification matrices, running CI
  checks, preparing release APKs, or producing milestone evidence reports.
---

# DuoLink Testing, Two-Device Verification & Release Quality

*Incorporates testing doctrine, widget/a11y testing, and release-shipping rules adapted from `zakariaf/Flutter-Skills` (`testing-strategy`, `widget-golden-and-a11y-testing`, `release-and-store-shipping`, `Copyright (c) 2026 Zakaria Fatahi`, MIT License) and `ariaramin/flutter-skills` (`test-before-deploy`, `flutter-production-build-release`, `Copyright (c) 2026 ariaramin`, MIT License).*

Require **evidence, not claims** (`Duolink Build Prompt.md` §D & Definition of Done). Complement the globally installed official `flutter` plugin tools (`dart-add-unit-test`, `dart-run-static-analysis`, `flutter-add-widget-test`, `flutter-add-integration-test`, `flutter_a11y_agent`) with DuoLink-specific rigor across pure logic, Drift SQLite, Supabase RLS, two-device calling, and sideloaded Android release APKs.

Read [Two-Device Call Matrix & Release Verification Reference](./references/two-device-matrix-and-release.md) when planning milestone exit evidence or cutting an APK.

## Non-negotiable testing & release rules

1. **Test at the cheapest tier that proves the behavior.**
   - **Pure Dart (`dart test`):** Call state machine transitions, `AdaptationPolicy` simulated-stats hysteresis & no-oscillation fuzz loops, invite-code formatting/validation, message ordering/dedupe logic, and `Result`/`Failure` exhaustive switches — injected with `package:clock` (`Clock.fixed(...)`) and `fake_async`, never `DateTime.now()`.
   - **Data layer (`NativeDatabase.memory()`):** Test Drift DAOs, `STRICT` constraints, `CHECK` constraints, keyset pagination, outbox retry state, and schema migrations against real in-memory SQLite — never mock a DAO. Always `addTearDown(db.close)`.
   - **Controllers/ViewModels:** Drive headlessly via `ProviderContainer` (with `addTearDown(container.dispose)` or `ProviderContainer.test`) and hand-written `implements` fakes (`FakeCallEngine`, `FakeSignaling`, `FakeCredentialStore`) that expose failure paths — never a fake that only succeeds.
2. **Widget, layout, contrast & a11y gates (never fake green).**
   - **Pin realistic Android viewports** (`320x640`, `360x800`, `412x915` multiplied by DPR with `addTearDown(tester.view.reset)`) before pumping widgets; default 800x600 hides phone overflows.
   - Layer `MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2.0), boldText: true)` above `MaterialApp` — never pass a bare `MediaQueryData()`, and never clamp `TextScaler` or use `takeException()` / `ignoreOverflowErrors` to hide overflows.
   - Use **one `testWidgets` per `(device, scale, bold)` tuple** (overflow reports only once per `RenderObject`), avoid `pumpAndSettle()` on indefinite spinners/pulsing indicators (use `pump()` or `pump(Duration)`), assert semantics with `isSemantics(...)`, verify `>= 48 dp` (`>= 56 dp` call controls) via explicit `getSize` loops, and test all semantic color pairs in **both** themes using pure-Dart `Color.computeLuminance()` (do not rely on `textContrastGuideline` alone).
3. **Backend & Edge Function verification.**
   - Prove Supabase RLS (`anon`, Member A, Member B, Outsider C), 2-member DB trigger enforcement, private `realtime.messages` channel rejection, and invite expiry/single-use/5-attempt lockout against real Postgres/local Supabase — never claim mocked HTTP tests prove RLS.
4. **Two-device physical Android call & network-impairment matrix.**
   - Voice & video calling, Bluetooth/speaker audio routing, camera/encoder thermal behavior, adaptive video ladder under real throttling, forced TURN relay (`iceTransportPolicy: 'relay'`), Wi-Fi <-> cellular ICE restart, and background/locked FCM full-screen incoming call **cannot** be proven by unit tests or emulators alone.
   - Run and record a dated two-device test log (recording device models, Android API levels, OEM ROMs, network conditions, and exact pass/fail/not-run status).
5. **Sideloaded Android release APK hardening.**
   - Keep `pubspec.yaml` `version: x.y.z+N` as the sole `versionName` / `versionCode` source; bump `+N` monotonically.
   - Never commit `.jks`/`.keystore`, `android/key.properties`, or service-account JSONs.
   - Build release artifacts with `--release --obfuscate --split-debug-info=build/symbols/<version>` (or split-per-abi APKs when sideloading), archive symbol maps per build, verify the **merged** `AndroidManifest.xml` permissions contain only declared capabilities, verify debug menus/relay-force defaults/dev secrets are unreachable in release, and smoke-test the **actual release APK** on real hardware (clean install + upgrade over previous build).
6. **Honest evidence reporting — never extrapolate or invent results.**
   - Only report tests, analyzers, or device checks as passing if run **after the final edit** with all assertions observed green.
   - If two physical devices, external networks, or local Supabase/Docker are unavailable in an environment, explicitly mark those checks **Not run / Blocked (reason)** — never present unit tests or mocks as proof of cross-network WebRTC/FCM behavior.

## Verification commands (run consciously at every milestone)

```powershell
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --test-randomize-ordering-seed random
```

## Definition of done

- [ ] `dart format` and `flutter analyze --fatal-infos` pass cleanly with zero unaddressed issues.
- [ ] Pure-Dart unit/fuzz tests, in-memory Drift DAO tests, headless controller tests, pinned-device `2.0x` text-scale widget tests, and pure-Dart WCAG AA luminance tests pass.
- [ ] SQL/RLS policy tests verify 2-member isolation, 3rd-account rejection, and invite abuse limits against real Postgres.
- [ ] Two-device & network-impairment matrix and release APK physical-device checks are logged with real observed results (or explicitly marked Not Run with reasons).
- [ ] Release APK built with `--obfuscate --split-debug-info`, symbols archived, merged manifest permissions audited, and zero secrets tracked in git.

## Attribution & License

- Incorporates testing, widget/a11y verification, and release-shipping patterns adapted from `zakariaf/Flutter-Skills` (`skills/testing-strategy`, `skills/widget-golden-and-a11y-testing`, `skills/release-and-store-shipping`, `Copyright (c) 2026 Zakaria Fatahi`), **MIT License**.
- Incorporates risk-based test selection and production build verification patterns adapted from `ariaramin/flutter-skills` (`skills/test-before-deploy`, `skills/flutter-production-build-release`, `Copyright (c) 2026 ariaramin`), **MIT License**.
