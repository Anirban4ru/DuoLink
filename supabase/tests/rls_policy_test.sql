-- DuoLink PostgreSQL RLS & Two-Member Security Policy Verification Suite
-- Run against local Supabase Postgres (`psql` / `supabase test db`) to verify M2 invariants.

BEGIN;

-- Create isolated test users inside auth.users
INSERT INTO auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at)
VALUES
  ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'owner@duolink.test', 'hash', now(), now(), now()),
  ('22222222-2222-2222-2222-222222222222', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'partner@duolink.test', 'hash', now(), now(), now()),
  ('33333333-3333-3333-3333-333333333333', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'outsider@duolink.test', 'hash', now(), now(), now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.spaces (id, name, created_by)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Test Space', '11111111-1111-1111-1111-111111111111');

INSERT INTO public.space_members (space_id, user_id, role, display_name, recovery_code_hash)
VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'owner', 'Owner', repeat('a', 64)),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'partner', 'Partner', repeat('b', 64));

-- Test 1: DB trigger MUST reject inserting a 3rd active member
DO $$
BEGIN
  INSERT INTO public.space_members (space_id, user_id, role, display_name, recovery_code_hash)
  VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '33333333-3333-3333-3333-333333333333', 'partner', 'Intruder', repeat('c', 64));
  RAISE EXCEPTION 'FAIL: 3rd active member insert should have been rejected by trigger';
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'PASS: 3rd active member insert blocked by trigger (%)', SQLERRM;
END $$;

-- Seed one message from Owner
INSERT INTO public.messages (space_id, sender_id, client_id, body)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Hello Partner');

-- Test 2: Partner CAN read space messages
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', true);
SELECT set_config('request.jwt.claim.role', 'authenticated', true);

DO $$
DECLARE cnt integer;
BEGIN
  SELECT count(*)::integer INTO cnt FROM public.messages;
  IF cnt <> 1 THEN
    RAISE EXCEPTION 'FAIL: Partner expected 1 message, got %', cnt;
  END IF;
  RAISE NOTICE 'PASS: Partner can read shared space messages';
END $$;

-- Test 3: Outsider gets 0 messages and CANNOT insert messages
SELECT set_config('request.jwt.claim.sub', '33333333-3333-3333-3333-333333333333', true);
DO $$
DECLARE cnt integer;
BEGIN
  SELECT count(*)::integer INTO cnt FROM public.messages;
  IF cnt <> 0 THEN
    RAISE EXCEPTION 'FAIL: Outsider read % messages (expected 0)', cnt;
  END IF;
  RAISE NOTICE 'PASS: Outsider sees 0 messages';

  BEGIN
    INSERT INTO public.messages (space_id, sender_id, client_id, body)
    VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '33333333-3333-3333-3333-333333333333', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Intrusion');
    RAISE EXCEPTION 'FAIL: Outsider message insert succeeded';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS: Outsider message insert blocked by RLS';
  END;
END $$;

-- Test 4: Anon gets permission denied / 0 rows
RESET ROLE;
SET LOCAL ROLE anon;
DO $$
BEGIN
  BEGIN
    PERFORM count(*) FROM public.messages;
    RAISE EXCEPTION 'FAIL: anon SELECT on messages should be denied';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS: anon SELECT denied';
  END;
END $$;

-- Test 5: Partial unique index prevents 2 simultaneous active calls
RESET ROLE;
INSERT INTO public.calls (space_id, caller_id, callee_id, call_type, state)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'voice', 'ringing');

DO $$
BEGIN
  INSERT INTO public.calls (space_id, caller_id, callee_id, call_type, state)
  VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'video', 'ringing');
  RAISE EXCEPTION 'FAIL: Second active call in same space should be rejected';
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'PASS: Second concurrent active call blocked by partial unique index';
END $$;

-- Test 6: Invite verification enforces 5-attempt lockout
INSERT INTO public.invite_codes (space_id, created_by, code_hash, expires_at)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', repeat('f', 64), now() + interval '15 minutes');

DO $$
DECLARE res jsonb; i integer;
BEGIN
  FOR i IN 1..5 LOOP
    res := private.verify_and_consume_invite(repeat('0', 64));
  END LOOP;
  IF res->>'reason' <> 'too_many_attempts' THEN
    RAISE EXCEPTION 'FAIL: Expected too_many_attempts on 5th wrong guess, got %', res;
  END IF;
  -- Even the right code must now fail because invite was auto-revoked on 5th attempt
  res := private.verify_and_consume_invite(repeat('f', 64));
  IF (res->>'ok')::boolean IS TRUE THEN
    RAISE EXCEPTION 'FAIL: Locked invite still redeemed';
  END IF;
  RAISE NOTICE 'PASS: Invite 5-attempt lockout enforced (%)', res;
END $$;

ROLLBACK;
