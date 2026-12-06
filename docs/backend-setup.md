# Backend Setup Guide (Supabase)

## 1. Security Model Overview

- Public user sign-ups **MUST remain disabled** in Supabase Auth (`enable_signup = false` in `supabase/config.toml` and in the hosted Supabase Auth dashboard).
- The **owner** account is provisioned ahead of time in Supabase Auth (Dashboard -> Authentication -> Users -> Add User, or CLI/Admin API).
- The **partner** account is created strictly via the unauthenticated `redeem-invite` Edge Function only after an 8-character SHA-256 hashed invite passes atomic Postgres checks (not expired, not revoked, not redeemed, `< 5` failed attempts, and `< 2` active members in the target space).
- Every domain table (`spaces`, `space_members`, `invite_codes`, `messages`, `calls`, `device_tokens`) uses Row Level Security (`private.is_active_member(...)`) plus `realtime.messages` RLS restricting private Broadcast channels (`space:<uuid>`, `call:<uuid>`) to active space members.

## 2. Database Migrations

Schema and RPC migrations live in:
- `supabase/migrations/20261206000001_duolink_schema.sql`
- `supabase/migrations/20261206000002_duolink_invite_rpc.sql`

Apply to a linked hosted project or local Supabase stack:
```bash
supabase db push
```
Local RLS verification SQL test suite:
- `supabase/tests/rls_policy_test.sql` (requires a running PostgreSQL / local Supabase Docker instance; run via `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_policy_test.sql`).

## 3. Edge Functions & Required Secrets

Deploy all 7 Edge Functions:
```bash
supabase functions deploy create-space
supabase functions deploy create-invite
supabase functions deploy redeem-invite --no-verify-jwt
supabase functions deploy turn-credentials
supabase functions deploy notify-incoming-call --no-verify-jwt
supabase functions deploy revoke-sessions
supabase functions deploy delete-space-data
```
Set required server secrets (`supabase secrets set ...`) using `.env.example` as reference:
- `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (auto-provided or verified in Supabase project secrets)
- `CLOUDFLARE_TURN_TOKEN_ID`, `CLOUDFLARE_TURN_API_TOKEN` (or optional self-hosted `COTURN_URLS`, `COTURN_AUTH_SECRET`)
- `FCM_PROJECT_ID`, `FCM_SERVICE_ACCOUNT_JSON` (Google project ID and service account JSON with Firebase Messaging API permissions for FCM HTTP v1 calls in `notify-incoming-call`)
- `WEBHOOK_SHARED_SECRET` (optional header secret when calling `notify-incoming-call` from a PostgreSQL DB webhook on `public.calls` INSERT)

**Never place any of these secrets in Flutter `--dart-define` or Android assets.**

## 4. Database Webhook / Retention Cleanup

- Create a Supabase Database Webhook on `public.calls` (`INSERT`) calling `notify-incoming-call` with header `x-webhook-secret: <WEBHOOK_SHARED_SECRET>` as a durable belt-and-suspenders fallback alongside direct client invoke.
- Schedule `delete-space-data` with `{ "mode": "purge_expired" }` (or Postgres `pg_cron` executing `SELECT private.purge_expired_data();`) daily to prune expired invite codes, >90d ended calls, and messages older than `spaces.retention_days`.
