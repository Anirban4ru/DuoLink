# DuoLink — System Architecture Overview

*Baseline architecture aligned with [ADR-0001](./adr/0001-stack.md) and [Duolink Build Prompt.md](../Duolink%20Build%20Prompt.md).*

## 1. High-Level Topology

```mermaid
flowchart LR
  subgraph A["Phone A (Flutter Android)"]
    A_UI["Presentation (Screens/Widgets)"]
    A_APP["Application (Riverpod Notifiers + AdaptationPolicy)"]
    A_DOM["Domain (Entities + CallEngine / Repos)"]
    A_DATA["Data (Drift SQLite + Supabase + WebRTC + SecureStorage)"]
    A_UI --> A_APP --> A_DOM --> A_DATA
  end

  subgraph B["Phone B (Flutter Android)"]
    B_APP["Flutter + Android FGS/CallStyle"]
  end

  subgraph SB["Supabase (Auth + Postgres RLS + Realtime + Edge Functions)"]
    AUTH["Auth (Public signups disabled)"]
    DB["Postgres + Strict 2-Member RLS"]
    RT["Private Realtime Broadcast (realtime.messages RLS)"]
    EF["Edge Functions: create-invite, redeem-invite, turn-credentials, notify-incoming-call"]
  end

  CF["Cloudflare Realtime TURN / STUN"]
  FCM["Firebase Cloud Messaging (High-Priority Data)"]

  A_DATA <-->|"TLS / PostgREST + WebSocket"| SB
  B_APP <-->|"TLS / PostgREST + WebSocket"| SB
  EF -->|"Webhook / Wakeup"| FCM -->|"Wake"| B_APP
  A_DATA <-->|"DTLS-SRTP Media (Direct P2P or Relay)"| CF
  CF <-->|"DTLS-SRTP Media"| B_APP
```

## 2. Mobile Layering (`app/lib/`)

```text
app/lib/
  main.dart                 # Entry point -> bootstrap()
  bootstrap.dart            # Global error handlers, theme restore, Supabase/Firebase init, ProviderScope overrides
  app.dart                  # MaterialApp.router (light/dark ThemeData, no animation under reduce-motion)
  core/                     # Pure Dart: Result/Failure, AppLogger + LogSanitizer, Clock seam, validators
  design_system/            # Tier-1 Primitives, ThemeExtension (AppColors, AppTypography, AppSpacing, AppRadii, AppMotion), shared widgets
  data/
    local/                  # Drift AppDatabase (STRICT tables, beforeOpen pragmas), DAOs, outbox repository
    remote/                 # Supabase client wrappers, Edge Function client, Realtime catch-up sync
    security/               # Typed CredentialStore over flutter_secure_storage, AppLockController
    calls/                  # WebRtcCallEngine implementing CallEngine, StatsCollector
    notifications/          # FcmGateway, AndroidCallBridge (MethodChannel for FGS/CallStyle/FSI)
  routing/                  # Single GoRouter (onboarding/pairing -> conversation -> call/settings/diagnostics)
  features/
    pairing/                # Owner space creation + invite QR/code, partner redemption, recovery code
    chat/                   # Single conversation screen, outbox controller, message grouping/reply/retry
    calls/                  # CallStateMachine, incoming/outgoing/voice/video screens, AdaptationPolicy (1 Hz ladder)
    diagnostics/            # Live & historical measured WebRTC stats + forced-relay debug switch
    settings/               # Account/sessions, Data mode, app lock, privacy honesty screen, export/delete
```

## 3. Data & Signaling Flows

- **Pairing:** Owner registers (`create-space`), mints 8-char base-32 invite (hashed, 15-min TTL, max 5 attempts). Partner redeems via `redeem-invite` Edge Function; DB trigger locks `spaces` row and caps `space_members` at 2 active accounts.
- **Messaging:** Outgoing message writes to Drift outbox (`sending`) in one transaction -> repository sends with `client_id` idempotency -> Postgres assigns monotonic `seq` -> Realtime broadcast + catch-up query (`WHERE seq > :lastSeq`) delivers cleanly with zero duplicates.
- **Calling:** Caller inserts `calls` row (`ringing`) -> DB webhook invokes `notify-incoming-call` -> data-only FCM wakes callee -> both fetch short-lived TURN creds -> private Realtime channel `call:<call_id>` carries SDP/ICE -> polite-peer perfect negotiation handles video toggles -> 1 Hz `getStats()` drives `AdaptationPolicy` rung ladder and Diagnostics.
