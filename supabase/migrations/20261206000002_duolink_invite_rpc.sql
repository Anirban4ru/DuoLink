-- Atomic invite verification + attempt limiting + single-use consumption (service_role only)

CREATE OR REPLACE FUNCTION private.verify_and_consume_invite(p_code_hash text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_match public.invite_codes%ROWTYPE;
  v_active_count integer;
  v_latest public.invite_codes%ROWTYPE;
BEGIN
  -- Lock all pending invites in FIFO order to prevent concurrent brute-force races
  SELECT * INTO v_match
  FROM public.invite_codes ic
  WHERE ic.code_hash = p_code_hash
  ORDER BY ic.created_at DESC
  LIMIT 1
  FOR UPDATE;

  IF FOUND THEN
    IF v_match.revoked_at IS NOT NULL THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'revoked');
    END IF;
    IF v_match.redeemed_at IS NOT NULL THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'already_used');
    END IF;
    IF v_match.attempts >= v_match.max_attempts THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'too_many_attempts');
    END IF;
    IF v_match.expires_at <= now() THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'expired');
    END IF;

    SELECT count(*)::integer INTO v_active_count
    FROM public.space_members sm
    WHERE sm.space_id = v_match.space_id
      AND sm.revoked_at IS NULL;

    IF v_active_count >= 2 THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'space_full');
    END IF;

    UPDATE public.invite_codes
    SET redeemed_at = now()
    WHERE id = v_match.id;

    RETURN jsonb_build_object(
      'ok', true,
      'invite_id', v_match.id,
      'space_id', v_match.space_id
    );
  END IF;

  -- Code hash did not match: increment attempts on active pending invites
  SELECT * INTO v_latest
  FROM public.invite_codes ic
  WHERE ic.revoked_at IS NULL
    AND ic.redeemed_at IS NULL
    AND ic.expires_at > now()
  ORDER BY ic.created_at DESC
  LIMIT 1
  FOR UPDATE;

  IF FOUND THEN
    UPDATE public.invite_codes
    SET
      attempts = attempts + 1,
      revoked_at = CASE WHEN attempts + 1 >= max_attempts THEN now() ELSE revoked_at END
    WHERE id = v_latest.id;

    IF v_latest.attempts + 1 >= v_latest.max_attempts THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'too_many_attempts');
    END IF;
  END IF;

  RETURN jsonb_build_object('ok', false, 'reason', 'invalid_code');
END;
$$;

REVOKE ALL ON FUNCTION private.verify_and_consume_invite(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.verify_and_consume_invite(text) TO service_role;

GRANT EXECUTE ON FUNCTION private.purge_expired_data() TO service_role;
