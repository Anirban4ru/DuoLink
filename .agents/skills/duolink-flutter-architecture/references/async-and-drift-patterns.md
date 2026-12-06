# Async Safety, Typed Results & Drift Outbox Reference

*Reference for `duolink-flutter-architecture`. Adapted from `zakariaf/Flutter-Skills` (MIT).*

## 1. Typed `Result` & Sealed `Failure` Spine

Keep `Result` and `Failure` in pure Dart (`lib/core/`) with zero Flutter imports:

```dart
sealed class Result<T, F extends Failure> {
  const Result();
}

final class Ok<T, F extends Failure> extends Result<T, F> {
  const Ok(this.value);
  final T value;
}

final class Err<T, F extends Failure> extends Result<T, F> {
  const Err(this.failure);
  final F failure;
}

sealed class Failure {
  const Failure();
  String get code; // Stable key e.g. 'chat.send_failed', never UI prose
}
```

Switch exhaustively at every call site (`switch (result) { case Ok(...): ... case Err(...): ... }`) with **no `default:`** so adding a new failure subtype is a compile-time error until handled.

## 2. The Arrow-Callback `Future`-Drop Hole

Dart's `discarded_futures` and `unawaited_futures` lints do **not** catch:

```dart
// BAD: target type is VoidCallback, so returned Future and its errors are silently dropped
ElevatedButton(onPressed: () => controller.retrySend(msg.id), child: const Text('Retry'))
```

Make UI action entry points `void` and catch inside:

```dart
void retrySend(String clientMsgId) {
  unawaited(
    _retrySendAsync(clientMsgId).catchError((Object e, StackTrace st) {
      _log.error('chat.retry_unexpected', e, st); // Never log message body
    }),
  );
}
```

## 3. Async Guards Table

| Context | Required Pattern |
|---|---|
| `StatefulWidget` `State` | `if (!mounted) return;` after the **last** `await` before any `context` or `setState` use |
| Riverpod `Notifier` / `AsyncNotifier` | `if (!ref.mounted) return;` after `await` before updating `state` or reading `ref` |
| `StatelessWidget` / `ConsumerWidget` | Capture `ScaffoldMessenger.of(context)` / `GoRouter.of(context)` **before** `await` |
| Long-lived `Timer` / `StreamSubscription` | Cancel in `dispose()` / `ref.onDispose()`; check `mounted` inside callbacks |

## 4. Drift Outbox & Message Ordering Invariants

For DuoLink's 1:1 messaging (`Duolink Build Prompt.md` §B3, M3):
- **Client-generated idempotency key:** Assign a UUIDv4 `client_id` before inserting into the local Drift `messages` table inside `db.transaction`.
- **Canonical ordering:** Display server `seq` (assigned authoritatively by Postgres on insert) for synced messages, with pending local outbox rows (`status IN ('sending', 'failed')`) sorted deterministically after the latest acknowledged `seq` using `created_at_utc_ms`.
- **Catch-up on reconnect:** Query `WHERE seq > :lastAckedSeq ORDER BY seq ASC LIMIT :pageSize` and upsert idempotently on `client_id` / `server_id` so Realtime reconnects never duplicate or reorder messages.
- **Connection pragmas (`beforeOpen` / `setup`):**
  - `PRAGMA journal_mode = WAL;`
  - `PRAGMA synchronous = FULL;`
  - `PRAGMA foreign_keys = ON;` (per-connection, must execute on every open)
  - `PRAGMA busy_timeout = 5000;`
- **Keyset pagination:** Use `WHERE seq < :cursorSeq ORDER BY seq DESC LIMIT :pageSize`, never `OFFSET`.
