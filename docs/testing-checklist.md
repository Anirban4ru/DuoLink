# Verification & Two-Device Testing Checklist

## Tier 1–4: Automated Checks (Host CI / Local)

- [ ] `dart format --output=none --set-exit-if-changed .` (0 diffs)
- [ ] `flutter analyze --fatal-infos` (0 errors, warnings, or infos)
- [ ] `flutter test --test-randomize-ordering-seed random`
  - Logger redaction & bounded buffer (`test/core/logger_test.dart`)
  - Contrast math WCAG 2.2 AA (`test/design_system/contrast_test.dart`)
  - Design Gallery `320x640`, `360x800`, `412x915` at `2.0x` text scale + bold text (`test/design_system/gallery_widget_test.dart`)
  - Drift `NativeDatabase.memory()` outbox, keyset pagination, soft delete, CHECK constraints, call history (`test/data/local/chat_local_store_test.dart`)
  - Pairing state machine & gated screens (`test/features/pairing/pairing_flow_test.dart`)
  - Chat outbox queue, reconnect flush, delete, Conversation screen (`test/features/chat/chat_flow_test.dart`)
  - Adaptive WebRTC ladder, asymmetric hysteresis, audio-first drop & resume (`test/features/calls/adaptation_policy_test.dart`)
  - CallController & FakeCallEngine glare/busy/disconnect ICE restart + call screens (`test/features/calls/call_flow_test.dart`)
  - AppLock, truthful Encryption Disclosure, Permissions/Reliability & Settings (`test/features/settings/settings_security_test.dart`)
- [ ] Static grep hygiene checks (`withClampedTextScaling`, `service_role`/private keys, raw hex colors outside `lib/design_system/`).
- [ ] Supabase SQL RLS test suite (`supabase/tests/rls_policy_test.sql` against local Docker Postgres or staging DB).

## Tier 5: Two-Device Physical Android Call & Impairment Matrix

Verify manually on two physical Android phones (`Device A` Owner, `Device B` Partner) running the release APK:

| Scenario | Expected Behavior |
|---|---|
| Pairing & 2-member cap | Owner creates space & saves recovery code -> Invite QR/code works once -> 3rd account signup/redeem rejected |
| Messaging offline queue | Turn Airplane Mode ON on Device A, send 3 texts (`failed`/queued), toggle Wi-Fi ON -> sends once (`seq` monotonic), no duplicates |
| Background push wake-up | Screen locked & app swiped from Recents (not Force Stopped) -> incoming voice/video rings with CallStyle UI |
| Audio call voice clarity | Hold phone to ear -> earpiece audio plays; speaker & Bluetooth headset toggles route audio properly |
| Video call Data Saver | Switch Auto -> Data Saver / High Quality / Audio Only; draggable local preview moves cleanly; auto-hide dock responds to tap |
| Network handoff | Mid-call switch Wi-Fi -> 4G LTE -> transitions `reconnecting` -> automatic ICE restart (~3s) -> call resumes |
| Asymmetric congestion | Throttle uplink (`~200 kbps` / 8% loss) -> steps down video -> shows *"Video paused to protect audio quality"* + Resume |
| Forced TURN Relay | Enable **Force TURN Relay Only** in Diagnostics -> ICE connects with **ICE path: TURN relay** |
| Thermal & battery | Continuous 10-minute video call -> steady 1 Hz stats, no unbounded UI rebuilds or OOM |
