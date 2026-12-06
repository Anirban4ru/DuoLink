---
name: duolink-supabase-backend
description: >-
  Guides DuoLink's Supabase backend, PostgreSQL schema/migrations, strict
  two-member Row Level Security (RLS), private Realtime Broadcast authorization
  (realtime.messages), Edge Functions (invite redemption, TURN credentials, FCM
  incoming-call notifications), rate limits, retention, and pgTAP/SQL policy
  testing. Use when authoring or reviewing supabase/migrations/*.sql, RLS
  policies, Edge Functions, Realtime Broadcast channels, or PostgREST queries.
  Verify docs/adr/0001-stack.md and existing migrations before editing.
---

# DuoLink Supabase Backend & RLS

*Adapted for DuoLink from `supabase/agent-skills` (`supabase-postgres-best-practices` and `supabase`, `Copyright (c) 2026 Supabase`, MIT) and `ariaramin/flutter-skills` (`flutter-supabase-engineering`, `Copyright (c) 2026 ariaramin`, MIT).*

Treat the Flutter app as an untrusted client. Enforce DuoLink's **strict two-member access model**, invite security, signaling authorization, and retention entirely inside PostgreSQL constraints/RLS and Supabase Edge Functions. Check `supabase/` and `docs/adr/0001-stack.md` before assuming schema conventions or declarative vs imperative migrations.

Read [Two-member RLS, Realtime Broadcast & Edge Function patterns](./references/two-member-rls-patterns.md) for concrete DuoLink SQL and Edge Function guardrails.

## Non-negotiable backend & security rules

1. **Enforce the 2-member limit in the database, never in UI.**
   - `spaces` holds the single private space; `space_members` holds active members with a unique constraint on `(space_id, user_id)` and a `BEFORE INSERT OR UPDATE` trigger enforcing at most 2 active members.
   - Disable public sign-ups in Supabase Auth config (`enable_signup = false` or dashboard equivalent); bootstrap the owner once and create the partner account solely inside the `redeem-invite` Edge Function using `service_role`.
2. **RLS on every exposed table — and verify UPDATE/DELETE rules.**
   - Enable RLS (`ALTER TABLE ... ENABLE ROW LEVEL SECURITY`) on every table in `public` (consider `FORCE ROW LEVEL SECURITY` where appropriate).
   - Never rely on `auth.role()` (deprecated; also breaks if anonymous sign-in is ever toggled). Specify `TO authenticated` explicitly on policies, combined with membership checks (`is_active_member(space_id)`).
   - Wrap `auth.uid()` in `(select auth.uid())` inside RLS predicates so Postgres caches the `initPlan` per query instead of invoking it per row. Index every column referenced in RLS predicates (`space_id`, `user_id`, `seq`).
   - `UPDATE` policies require **both** `USING` and `WITH CHECK` (plus a `SELECT` policy, otherwise updates return 0 rows silently). Never let a user reassign `sender_id` or `space_id`.
   - Never reference editable `user_metadata` (`raw_user_meta_data`) in RLS or authorization decisions.
3. **`SECURITY DEFINER` lockdown.** Prefer `SECURITY INVOKER` (and `WITH (security_invoker = true)` on Postgres 15+ views). When `SECURITY DEFINER` is strictly necessary (e.g., `private.is_active_member(uuid)` to avoid RLS recursion):
   - Place the function in a non-exposed `private` schema, set `SET search_path = ''`, check `(select auth.uid())` inside the body, and `REVOKE EXECUTE ... FROM PUBLIC, anon, authenticated`.
4. **Private Realtime Broadcast authorization (`realtime.messages`).**
   - Ephemeral WebRTC SDP/ICE travels over Supabase Realtime Broadcast on private channels (`RealtimeChannelConfig(private: true)` in `supabase_flutter`), while durable call state lives in a `calls` table.
   - Authorize private channels via RLS policies on `realtime.messages` checking `realtime.topic()` (`call:<call_id>` or `space:<space_id>`) against active membership in `space_members` / `calls`.
   - Never run `ALTER TABLE realtime.messages ENABLE ROW LEVEL SECURITY` (RLS is already enabled on `realtime.messages` and altering the `realtime` schema throws a permission error).
   - Remember Realtime is **not** durable history: on WebSocket reconnect, run a catch-up query (`WHERE seq > :lastSeq`) against Postgres.
5. **Least-privilege Edge Functions & secret isolation.**
   - Keep `SUPABASE_SERVICE_ROLE_KEY`, FCM service account JSON/keys, and Cloudflare Realtime TURN API tokens strictly in Edge Function secrets — never in Flutter source, `--dart-define`, or migrations.
   - Every Edge Function must validate JWT auth (except `redeem-invite`, which validates the hashed one-time invite code with strict rate/attempt limits), validate request body schemas/sizes, enforce idempotency on retries, and scrub sensitive fields from logs.
   - `invite_codes`: store only a cryptographic hash (e.g., SHA-256 with salt or HMAC), enforce `expires_at` (15 min TTL), single-use (`redeemed_at IS NULL`), and atomic `attempts < 5` counter inside a transaction/row lock (`FOR UPDATE`).
6. **Verify against Postgres, never mocks alone.** Test RLS isolation (member 1, member 2, unauthorized 3rd authenticated user, `anon`), 2-member trigger rejection, and invite expiry/reuse/5-attempt lockout against a real local Supabase stack (`supabase start` / SQL / pgTAP). Run `supabase db advisors` before finalizing migrations.

## Migration & debugging workflow

1. Check `supabase/config.toml` and existing `supabase/migrations/` before creating new files (`supabase migration new <name>` for imperative migrations).
2. Re-check current Supabase changelog/docs if `supabase_flutter` or Supabase CLI flags differ from expectations.
3. For every new table or policy: check `GRANT`s, `ENABLE ROW LEVEL SECURITY`, `(select auth.uid())`, indexes on RLS/sort columns (`seq`), `SECURITY INVOKER`, and negative tests proving a 3rd account gets 0 rows / permission denied.

## Definition of done

- [ ] Public sign-ups disabled; 2-member cap enforced by DB trigger + constraints; 3rd account rejected in SQL/Edge Function tests.
- [ ] Every `public.*` table has RLS enabled with `TO authenticated`, `(select auth.uid())`, indexes on policy columns, and `WITH CHECK` on writes.
- [ ] `realtime.messages` has `SELECT` + `INSERT` policies scoped to `realtime.topic()` and active `space_members`; no `ALTER TABLE realtime.messages`.
- [ ] Invite codes stored hashed, single-use, 15-min TTL, max 5 attempts enforced atomically server-side.
- [ ] Zero secrets in repo; Edge Function secrets referenced via environment variables only; SQL policy tests executed and results reported honestly.

## Attribution & License

- Incorporates PostgreSQL, RLS, `SECURITY DEFINER`, and Supabase security checklist guidance from `supabase/agent-skills` (`skills/supabase-postgres-best-practices` and `skills/supabase`, `Copyright (c) 2026 Supabase`), **MIT License**.
- Incorporates Flutter Supabase architectural boundary guidance from `ariaramin/flutter-skills` (`skills/flutter-supabase-engineering`, `Copyright (c) 2026 ariaramin`), **MIT License**.
