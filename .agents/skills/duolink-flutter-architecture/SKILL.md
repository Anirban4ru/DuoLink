---
name: duolink-flutter-architecture
description: >-
  Governs DuoLink's feature-first Flutter architecture (presentation,
  application, domain, data), state management, async/lifecycle safety, typed
  Result/Failure error boundaries, single-conversation go_router navigation, and
  Drift/SQLite local outbox persistence. Use when creating or refactoring
  lib/ modules, providers/notifiers/controllers, Drift tables/DAOs, repositories,
  async callbacks, navigation routes, or dependency boundaries. Always verify
  pubspec.yaml and docs/adr/0001-stack.md first before assuming packages.
---

# DuoLink Flutter Architecture

*Adapted for DuoLink from `zakariaf/Flutter-Skills` (`flutter-architecture`, `state-management-riverpod`, `async-safety`, `error-handling-typed-results`, `persistence-drift`, `service-boundary-and-native`, MIT) and reconciled with `flutter/agent-plugins` (`flutter-apply-architecture-best-practices`, BSD-3-Clause).*

Keep DuoLink modular, testable without physical devices, and safe across Android lifecycle and async gaps. **Check `pubspec.yaml` and `docs/adr/0001-stack.md` first** — follow the state management, routing, and persistence stack recorded in the repository. Where the DuoLink spec (`Duolink Build Prompt.md`) applies, the baseline is **Riverpod + `go_router` + Drift (SQLite) + `flutter_secure_storage`**. (If the ADR/codebase chooses `provider` + `ChangeNotifier` instead, adapt the ViewModel binding without violating layering or immutability rules.)

Read [Async safety, typed Results & Drift outbox patterns](./references/async-and-drift-patterns.md) when writing `Result`/`Failure` types, async handlers, or Drift DAOs/migrations.

## Non-negotiable architectural rules

1. **Strict feature-first layering.** Organize `lib/` around feature modules (`pairing`, `chat`, `calls`, `diagnostics`, `settings`) plus lean shared foundations (`core`, `data`, `design_system`, `routing`).
   - Direction of dependencies: `presentation -> application (controllers/notifiers) -> domain (entities, abstract interfaces) -> data (Supabase, Drift, WebRTC adapters)`.
   - Never let UI widgets import `flutter_webrtc`, `supabase_flutter`, `drift`, `sqlite3`, or `MethodChannel` directly.
   - Do not add `*UseCase` boilerplate classes for single-repository calls; introduce `application/` orchestration only when logic spans repositories or state machines (e.g., call + signaling + adaptation).
2. **Abstract only what cannot execute cleanly in unit tests.** Wrap `CallEngine` (WebRTC), `SignalingTransport`, `PushGateway`, `Clock` (`package:clock`), and `CredentialStore` behind `abstract interface class` boundaries so controllers and state machines run headlessly with hand-written fakes (`class FakeCallEngine implements CallEngine`). Keep pure Dart logic and in-memory Drift DAOs concrete (`NativeDatabase.memory()`).
3. **Single source of truth & persist-before-publish.** For messaging/outbox and call logs, Drift (local SQLite) is the single local read model:
   - Write/queue mutations in one `db.transaction(...)`, `await` every DB statement inside the transaction, and let `.watch()` streams re-emit state to the UI.
   - Optimistic UI for outgoing messages is allowed **only** because the message is durably persisted to the local Drift outbox with an explicit `sending` -> `sent` / `failed` state and retry path (`Duolink Build Prompt.md` §C3).
4. **Riverpod 3.x conventions (when Riverpod is in `pubspec.yaml`).**
   - One `Notifier` / `AsyncNotifier` / `StreamNotifier` per feature slice over an immutable state object with value equality. Never use legacy `StateProvider` / `StateNotifierProvider` / `ChangeNotifierProvider`, and never add a second DI container (`get_it`) alongside Riverpod.
   - Split reads cleanly: `ref.watch(p.select(...))` in `build()`, `ref.read(p.notifier)` in event callbacks, `ref.listen(...)` for navigation/snackbars. Never capture a watched mutable/stale entity in an `onTap` closure — pass its stable ID.
   - Inject un-defaulted infrastructure seams (`appDatabaseProvider`, `callEngineProvider`) via `Provider((ref) => throw UnimplementedError(...))` overridden once at the composition root (`bootstrap.dart` / `main.dart`) and in tests.
   - Use `Notifier`/`AsyncNotifier` `.family` + `.autoDispose` for per-call/per-session controllers; keep DB/auth singletons alive (`keepAlive`).
5. **No-silent-failure async discipline.**
   - **Close the arrow-callback `Future`-drop hole:** action methods invoked by `VoidCallback` slots (`onPressed: () => vm.sendMessage()`) MUST return `void` (wrapping async work internally with `unawaited(_send().catchError(_report))`) or explicitly await in an async block handled cleanly — because `onTap: () => asyncFn()` passes `discarded_futures` and `unawaited_futures` silently while dropping errors.
   - Guard with `if (!mounted) return;` (widgets) or `if (!ref.mounted) return;` (Riverpod notifiers) **after every `await`** (and after the *last* `await` if multiple), or capture `Navigator`/`ScaffoldMessenger` before the `await`.
   - Dispose every `StreamSubscription`, `StreamController`, `Timer`, `FocusNode`, and `TextEditingController` in `dispose()` / `ref.onDispose()`. Never use `runZonedGuarded` by default; install `FlutterError.onError` and `PlatformDispatcher.instance.onError` (returning `true`) before `runApp`.
6. **Typed error boundaries (`Result<T, F extends Failure>`).** Catch external SDK/DB/network exceptions narrowly (`on PostgrestException`, `on SqliteException`, `on TimeoutException`) at the `data/` boundary, log a sanitized event (never message bodies/tokens/SDP/ICE), and return a sealed `Failure` carrying a stable `code` — never a localized string and never `default:` on sealed switches.
7. **Drift/SQLite confinement & pragmas.** Confine `package:drift` and `package:sqlite3` (`3.x` / `drift_flutter`, since `sqlite3_flutter_libs` is EOL) to `lib/data/`. Use `NativeDatabase` / `driftDatabase` (not `sqflite`), `isStrict => true` tables, `CHECK` constraints, `PRAGMA foreign_keys = ON`, `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = FULL` in `setup`/`beforeOpen`, keyset pagination (`WHERE seq < :cursor`) instead of `OFFSET`, and forward-only `stepByStep` migrations tested across schema versions.
8. **Navigation (`go_router`).** Define one `GoRouter` in `lib/routing/` with auth/pairing `redirect` driven by `refreshListenable`, no tab bar/inbox shell, and deep-link/notification intents routed only after auth and pairing state resolve. Rely on the installed official `flutter-setup-declarative-routing` skill for standard `go_router` mechanics.

## Workflow when adding a DuoLink module

1. Inspect `pubspec.yaml`, `docs/adr/0001-stack.md`, and existing `lib/` directories first.
2. Define pure domain entities and sealed `Failure` / `Result` types under `domain/` (or `core/`) free of Flutter/plugin imports.
3. Implement `data/` repositories/DAOs/adapters with narrow exception mapping and single-transaction persistence.
4. Build the `application/` controller/notifier over immutable state with explicit `void` or `Result`-checked actions and `ref.onDispose` cleanup.
5. Build a lean `presentation/` screen consuming only `application/` state, then run `dart analyze --fatal-infos` and headless tests (`dart test` / `ProviderContainer` + `NativeDatabase.memory()`).

## Definition of done

- [ ] No UI widget or `application/` notifier imports `flutter_webrtc`, `supabase_flutter`, `drift`, or `sqlite3` directly.
- [ ] Every external side effect that cannot run headless (`CallEngine`, signaling, FCM, secure storage, clock) sits behind an injectable interface with a failure-capable fake.
- [ ] All Drift tables are `STRICT`, `PRAGMA foreign_keys = ON` + `WAL` + `FULL` are set per open, and queries use keyset pagination.
- [ ] Zero `catch (_) {}`, zero `throw e` (use `rethrow`), zero unguarded `BuildContext` across `await`, zero `DateTime.now()` outside injected `Clock`, and `dart analyze --fatal-infos` passes cleanly.

## Attribution & License

- Adapted from `zakariaf/Flutter-Skills` (`flutter-architecture`, `state-management-riverpod`, `async-safety`, `error-handling-typed-results`, `persistence-drift`, `service-boundary-and-native`, `Copyright (c) 2026 Zakaria Fatahi`), **MIT License**.
- Reconciled with `flutter/agent-plugins` (`flutter-apply-architecture-best-practices`, `Copyright 2026 The Flutter Authors`), **BSD-3-Clause**.
