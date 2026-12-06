-- DuoLink Core Schema, Strict Two-Member Enforcement, RLS & Private Realtime Authorization
-- Milestone M2

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Private non-exposed schema for helper functions & triggers
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA private TO authenticated;

-- 1. Spaces (single private two-person space)
CREATE TABLE public.spaces (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL DEFAULT 'Our Space' CHECK (char_length(trim(name)) BETWEEN 1 AND 64),
  created_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  retention_days integer CHECK (retention_days IS NULL OR (retention_days >= 1 AND retention_days <= 3650)),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 2. Space members (maximum 2 active members enforced at DB level)
CREATE TABLE public.space_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id uuid NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('owner', 'partner')),
  display_name text NOT NULL CHECK (char_length(trim(display_name)) BETWEEN 1 AND 64),
  recovery_code_hash text NOT NULL CHECK (char_length(recovery_code_hash) >= 32),
  joined_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  UNIQUE (space_id, user_id),
  UNIQUE (user_id)
);

CREATE INDEX space_members_space_active_idx
  ON public.space_members (space_id, user_id)
  WHERE revoked_at IS NULL;

-- Atomic 2-member cap trigger (locks parent space row to prevent concurrent invite race)
CREATE OR REPLACE FUNCTION private.enforce_max_two_space_members()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  active_count integer;
BEGIN
  IF NEW.revoked_at IS NOT NULL THEN
    RETURN NEW;
  END IF;

  PERFORM 1 FROM public.spaces WHERE id = NEW.space_id FOR UPDATE;

  SELECT count(*)::integer INTO active_count
  FROM public.space_members sm
  WHERE sm.space_id = NEW.space_id
    AND sm.revoked_at IS NULL
    AND sm.id <> COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid);

  IF active_count >= 2 THEN
    RAISE EXCEPTION 'space_full: maximum two active members allowed in a space'
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.enforce_max_two_space_members() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_enforce_max_two_space_members
  BEFORE INSERT OR UPDATE ON public.space_members
  FOR EACH ROW
  EXECUTE FUNCTION private.enforce_max_two_space_members();

-- Authoritative membership predicate (cached per statement via SELECT auth.uid())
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

REVOKE ALL ON FUNCTION private.is_active_member(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.is_active_member(uuid) TO authenticated;

-- 3. Hashed, single-use, short-TTL invite codes (max 5 failed attempts)
CREATE TABLE public.invite_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id uuid NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  created_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  code_hash text NOT NULL,
  attempts integer NOT NULL DEFAULT 0 CHECK (attempts >= 0 AND attempts <= 5),
  max_attempts integer NOT NULL DEFAULT 5 CHECK (max_attempts = 5),
  expires_at timestamptz NOT NULL,
  redeemed_at timestamptz,
  redeemed_by uuid REFERENCES auth.users(id),
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX invite_codes_space_created_idx ON public.invite_codes (space_id, created_at DESC);

-- 4. Messages (server-assigned monotonic seq for ordering & reconnect catch-up)
CREATE TABLE public.messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id uuid NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  seq bigint GENERATED ALWAYS AS IDENTITY,
  body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 8000),
  reply_to_id uuid REFERENCES public.messages(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  delivered_at timestamptz,
  read_at timestamptz,
  deleted_for_everyone_at timestamptz,
  UNIQUE (space_id, client_id)
);

CREATE INDEX messages_space_seq_idx ON public.messages (space_id, seq DESC);
CREATE INDEX messages_space_created_idx ON public.messages (space_id, created_at DESC);

-- Prevent tampering with immutable message fields on UPDATE (only receipts / soft-delete allowed)
CREATE OR REPLACE FUNCTION private.guard_message_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.id <> OLD.id
     OR NEW.space_id <> OLD.space_id
     OR NEW.sender_id <> OLD.sender_id
     OR NEW.client_id <> OLD.client_id
     OR NEW.seq <> OLD.seq
     OR NEW.body IS DISTINCT FROM OLD.body
     OR NEW.reply_to_id IS DISTINCT FROM OLD.reply_to_id
     OR NEW.created_at <> OLD.created_at THEN
    RAISE EXCEPTION 'immutable_message_fields: message content and identity cannot be modified'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  -- Only original sender may mark deleted_for_everyone_at
  IF NEW.deleted_for_everyone_at IS DISTINCT FROM OLD.deleted_for_everyone_at
     AND (SELECT auth.uid()) <> OLD.sender_id THEN
    RAISE EXCEPTION 'only_sender_can_delete_for_everyone'
      USING ERRCODE = 'insufficient_privilege';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.guard_message_update() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_guard_message_update
  BEFORE UPDATE ON public.messages
  FOR EACH ROW
  EXECUTE FUNCTION private.guard_message_update();

-- 5. Calls (durable call state; 1 active call per space)
CREATE TABLE public.calls (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id uuid NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  caller_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  callee_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  call_type text NOT NULL CHECK (call_type IN ('voice', 'video')),
  state text NOT NULL CHECK (state IN (
    'ringing', 'connecting', 'connected', 'reconnecting',
    'ended', 'declined', 'busy', 'no_answer', 'failed'
  )),
  ended_reason text,
  started_at timestamptz NOT NULL DEFAULT now(),
  connected_at timestamptz,
  ended_at timestamptz,
  bytes_used bigint NOT NULL DEFAULT 0 CHECK (bytes_used >= 0),
  CHECK (caller_id <> callee_id)
);

CREATE UNIQUE INDEX calls_one_active_per_space_idx
  ON public.calls (space_id)
  WHERE state IN ('ringing', 'connecting', 'connected', 'reconnecting');

CREATE INDEX calls_space_started_idx ON public.calls (space_id, started_at DESC);

-- 6. Device push tokens & session revocation support
CREATE TABLE public.device_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id uuid NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  device_id text NOT NULL CHECK (char_length(trim(device_id)) BETWEEN 1 AND 128),
  device_label text NOT NULL DEFAULT 'Android Device' CHECK (char_length(trim(device_label)) BETWEEN 1 AND 64),
  fcm_token text NOT NULL CHECK (char_length(fcm_token) BETWEEN 10 AND 4096),
  platform text NOT NULL DEFAULT 'android' CHECK (platform IN ('android', 'ios')),
  updated_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  UNIQUE (user_id, device_id)
);

CREATE INDEX device_tokens_space_active_idx
  ON public.device_tokens (space_id, user_id)
  WHERE revoked_at IS NULL;

-- 7. Enable & Force RLS across all exposed tables
ALTER TABLE public.spaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invite_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;

-- Revoke broad defaults from anon
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;

-- Spaces policies
CREATE POLICY spaces_select_member ON public.spaces
  FOR SELECT TO authenticated
  USING (private.is_active_member(id));

CREATE POLICY spaces_update_member ON public.spaces
  FOR UPDATE TO authenticated
  USING (private.is_active_member(id))
  WITH CHECK (private.is_active_member(id));

-- Space members policies
CREATE POLICY space_members_select_member ON public.space_members
  FOR SELECT TO authenticated
  USING (private.is_active_member(space_id));

CREATE POLICY space_members_update_self ON public.space_members
  FOR UPDATE TO authenticated
  USING (private.is_active_member(space_id) AND user_id = (SELECT auth.uid()))
  WITH CHECK (private.is_active_member(space_id) AND user_id = (SELECT auth.uid()));

-- Invite codes policies (owner/member can view metadata & revoke; redemption runs via service_role Edge Function)
CREATE POLICY invite_codes_select_member ON public.invite_codes
  FOR SELECT TO authenticated
  USING (private.is_active_member(space_id));

CREATE POLICY invite_codes_update_revoke ON public.invite_codes
  FOR UPDATE TO authenticated
  USING (private.is_active_member(space_id))
  WITH CHECK (private.is_active_member(space_id));

-- Messages policies
CREATE POLICY messages_select_member ON public.messages
  FOR SELECT TO authenticated
  USING (private.is_active_member(space_id));

CREATE POLICY messages_insert_member ON public.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    private.is_active_member(space_id)
    AND sender_id = (SELECT auth.uid())
  );

CREATE POLICY messages_update_member ON public.messages
  FOR UPDATE TO authenticated
  USING (private.is_active_member(space_id))
  WITH CHECK (private.is_active_member(space_id));

CREATE POLICY messages_delete_member ON public.messages
  FOR DELETE TO authenticated
  USING (private.is_active_member(space_id));

-- Calls policies
CREATE POLICY calls_select_member ON public.calls
  FOR SELECT TO authenticated
  USING (private.is_active_member(space_id));

CREATE POLICY calls_insert_member ON public.calls
  FOR INSERT TO authenticated
  WITH CHECK (
    private.is_active_member(space_id)
    AND caller_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.space_members sm
      WHERE sm.space_id = calls.space_id
        AND sm.user_id = calls.callee_id
        AND sm.revoked_at IS NULL
    )
  );

CREATE POLICY calls_update_member ON public.calls
  FOR UPDATE TO authenticated
  USING (private.is_active_member(space_id))
  WITH CHECK (private.is_active_member(space_id));

-- Device tokens policies
CREATE POLICY device_tokens_select_member ON public.device_tokens
  FOR SELECT TO authenticated
  USING (private.is_active_member(space_id));

CREATE POLICY device_tokens_insert_self ON public.device_tokens
  FOR INSERT TO authenticated
  WITH CHECK (
    private.is_active_member(space_id)
    AND user_id = (SELECT auth.uid())
  );

CREATE POLICY device_tokens_update_member ON public.device_tokens
  FOR UPDATE TO authenticated
  USING (private.is_active_member(space_id))
  WITH CHECK (private.is_active_member(space_id));

CREATE POLICY device_tokens_delete_self ON public.device_tokens
  FOR DELETE TO authenticated
  USING (private.is_active_member(space_id) AND user_id = (SELECT auth.uid()));

-- 8. Private Realtime Broadcast Authorization (realtime.messages)
-- Note: Do NOT run ALTER TABLE realtime.messages ENABLE ROW LEVEL SECURITY (managed by Supabase)
CREATE POLICY realtime_broadcast_select_duolink ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    (
      realtime.topic() ~ '^space:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
      AND private.is_active_member(substring(realtime.topic() FROM 7)::uuid)
    )
    OR (
      realtime.topic() ~ '^call:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
      AND EXISTS (
        SELECT 1 FROM public.calls c
        WHERE c.id = substring(realtime.topic() FROM 6)::uuid
          AND private.is_active_member(c.space_id)
          AND c.state IN ('ringing', 'connecting', 'connected', 'reconnecting')
      )
    )
  );

CREATE POLICY realtime_broadcast_insert_duolink ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    (
      realtime.topic() ~ '^space:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
      AND private.is_active_member(substring(realtime.topic() FROM 7)::uuid)
    )
    OR (
      realtime.topic() ~ '^call:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
      AND EXISTS (
        SELECT 1 FROM public.calls c
        WHERE c.id = substring(realtime.topic() FROM 6)::uuid
          AND private.is_active_member(c.space_id)
          AND c.state IN ('ringing', 'connecting', 'connected', 'reconnecting')
      )
    )
  );

-- 9. Scheduled retention purge helper (call via pg_cron or purge-expired Edge Function)
CREATE OR REPLACE FUNCTION private.purge_expired_data()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  deleted_messages integer := 0;
  deleted_calls integer := 0;
  deleted_invites integer := 0;
BEGIN
  WITH del_m AS (
    DELETE FROM public.messages m
    USING public.spaces s
    WHERE m.space_id = s.id
      AND s.retention_days IS NOT NULL
      AND m.created_at < now() - make_interval(days => s.retention_days)
    RETURNING 1
  )
  SELECT count(*)::integer INTO deleted_messages FROM del_m;

  WITH del_c AS (
    DELETE FROM public.calls
    WHERE state IN ('ended', 'declined', 'busy', 'no_answer', 'failed')
      AND started_at < now() - interval '90 days'
    RETURNING 1
  )
  SELECT count(*)::integer INTO deleted_calls FROM del_c;

  WITH del_i AS (
    DELETE FROM public.invite_codes
    WHERE expires_at < now() - interval '24 hours'
    RETURNING 1
  )
  SELECT count(*)::integer INTO deleted_invites FROM del_i;

  RETURN jsonb_build_object(
    'deleted_messages', deleted_messages,
    'deleted_calls', deleted_calls,
    'deleted_invites', deleted_invites
  );
END;
$$;

REVOKE ALL ON FUNCTION private.purge_expired_data() FROM PUBLIC, anon, authenticated;
