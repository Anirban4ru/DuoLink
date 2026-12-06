# Two-Member RLS, Realtime Broadcast & Edge Function Patterns

*Reference for `duolink-supabase-backend`. Adapted from `supabase/agent-skills` (MIT).*

## 1. Non-Exposed Membership Helper & 2-Member Trigger

```sql
CREATE SCHEMA IF NOT EXISTS private;

-- Always check auth.uid() explicitly and lock search_path
CREATE OR REPLACE FUNCTION private.is_active_member(target_space_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.space_members sm
    WHERE sm.space_id = target_space_id
      AND sm.user_id = (SELECT auth.uid())
      AND sm.revoked_at IS NULL
  );
$$;

REVOKE EXECUTE ON FUNCTION private.is_active_member(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.is_active_member(uuid) TO authenticated;
```

Notes:
- Keep `space_members` limited to 2 active rows per `space_id` using a `BEFORE INSERT OR UPDATE` trigger locking the `spaces` row (`SELECT 1 FROM public.spaces WHERE id = NEW.space_id FOR UPDATE`) so concurrent invite redemptions cannot race past the 2-member cap.
- Index `space_members (space_id, user_id)` and `messages (space_id, seq DESC)`.

## 2. Private Realtime Broadcast Authorization (`realtime.messages`)

For call signaling (`call:<call_uuid>`) and live chat/typing broadcast (`space:<space_uuid>`):
- Do **not** execute `ALTER TABLE realtime.messages ENABLE ROW LEVEL SECURITY;` (it fails; RLS is managed on `realtime.messages` by Supabase).
- Create narrow `SELECT` (subscribe/receive) and `INSERT` (broadcast/send) policies `TO authenticated` that parse `realtime.topic()` safely (validate UUID format before casting, or join cleanly without raising unhandled cast errors on malformed topics) and verify `private.is_active_member(...)` + active `calls` participation.
- Enforce **one active call per space** via a partial unique index on `public.calls (space_id) WHERE state IN ('ringing', 'connecting', 'connected', 'reconnecting')`.

## 3. Edge Functions Inventory (`supabase/functions/`)

| Function | Caller Auth | Server-Only Secrets | Required Guards |
|---|---|---|---|
| `create-invite` | Owner JWT + active member check | None (uses caller/admin safely) | Reject if space already has 2 active members; generate `>= 8`-char code from 32-char alphabet, store only hash + 15-min TTL |
| `redeem-invite` | Unauthenticated (invite code + password) | `SUPABASE_SERVICE_ROLE_KEY` | Atomic `FOR UPDATE` row check on hash, expiry, `redeemed_at IS NULL`, `attempts < 5`; increment attempts on mismatch; create partner user + `space_members` row inside 2-member lock |
| `turn-credentials` | Member JWT + active member check | Cloudflare Realtime TURN API token | Rate limit; mint short-lived credentials (~1 h TTL); never return raw Cloudflare API token |
| `notify-incoming-call` | DB webhook secret / service trigger | FCM service account | Verify webhook signature/secret; look up callee device tokens; send **high-priority data-only** FCM with `call_id` + `call_type` (no message content) |
| `revoke-session` / `purge-data` | Member JWT + active member check | `SUPABASE_SERVICE_ROLE_KEY` (if admin sign-out needed) | Verify caller is active member; invalidate partner/target device tokens & auth sessions; hard-delete expired data |

## 4. RLS & Edge Function Test Checklist

Verify against local Supabase (`supabase start` / Postgres):
1. `anon` cannot `SELECT`/`INSERT`/`UPDATE`/`DELETE` any table in `public` or join any private Realtime channel.
2. Authenticated Member A and Member B can read/write within their shared `space_id`, but cannot spoof `sender_id != auth.uid()` or move rows to another `space_id`.
3. Authenticated Outsider C (created directly in test DB) gets 0 rows on `SELECT`, RLS denial on `INSERT`/`UPDATE`/`DELETE`, and `channelError` on private Realtime broadcast topics.
4. Attempting to insert a 3rd active `space_members` row fails at the database trigger layer even with `service_role`.
5. Expired, already-used, or 5-failed-attempt invite codes are rejected cleanly.
