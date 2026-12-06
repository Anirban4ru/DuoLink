import {
  CORS_HEADERS,
  createServiceClient,
  errorResponse,
  generateRecoveryCode,
  jsonResponse,
  sha256Hex,
} from "../_shared/utils.ts";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }
  if (req.method !== "POST") {
    return errorResponse("method_not_allowed", "POST required", 405);
  }

  try {
    const admin = createServiceClient();
    const body = await req.json().catch(() => ({}));

    const rawInvite = typeof body.invite_code === "string"
      ? body.invite_code.toUpperCase().replace(/[^A-Z0-9]/g, "")
      : "";
    const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
    const password = typeof body.password === "string" ? body.password : "";
    const displayName = typeof body.display_name === "string" ? body.display_name.trim() : "";

    if (rawInvite.length < 8 || rawInvite.length > 16) {
      return errorResponse("invalid_code", "Invite code format is invalid", 400);
    }
    if (!email.includes("@") || email.length > 254) {
      return errorResponse("invalid_email", "Valid email address required", 400);
    }
    if (password.length < 10 || password.length > 128) {
      return errorResponse("weak_password", "Password must be at least 10 characters", 400);
    }
    if (displayName.length < 1 || displayName.length > 64) {
      return errorResponse("invalid_name", "Display name must be 1..64 characters", 400);
    }

    const codeHash = await sha256Hex(rawInvite);

    // Atomic verification & consumption inside Postgres (handles 5-attempt lockout & 2-member cap)
    const { data: verifyResult, error: rpcErr } = await admin
      .schema("private")
      .rpc("verify_and_consume_invite", { p_code_hash: codeHash });

    if (rpcErr || !verifyResult) {
      return errorResponse("verification_failed", "Could not verify invite code", 500);
    }

    const res = verifyResult as { ok: boolean; reason?: string; invite_id?: string; space_id?: string };
    if (!res.ok || !res.space_id || !res.invite_id) {
      const reason = res.reason ?? "invalid_code";
      const status = reason === "too_many_attempts" ? 429 : reason === "space_full" ? 409 : 400;
      return errorResponse(reason, `Invite rejected: ${reason}`, status);
    }

    const { data: createdUser, error: userErr } = await admin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
    });

    if (userErr || !createdUser?.user) {
      // Roll back redemption flag if Auth account creation failed (e.g. duplicate email)
      await admin.from("invite_codes").update({ redeemed_at: null }).eq("id", res.invite_id);
      return errorResponse("account_creation_failed", userErr?.message ?? "Could not create account", 409);
    }

    const recoveryCode = generateRecoveryCode();
    const recoveryHash = await sha256Hex(recoveryCode.replaceAll("-", ""));

    const { error: memberErr } = await admin.from("space_members").insert({
      space_id: res.space_id,
      user_id: createdUser.user.id,
      role: "partner",
      display_name: displayName,
      recovery_code_hash: recoveryHash,
    });

    if (memberErr) {
      await admin.auth.admin.deleteUser(createdUser.user.id);
      await admin.from("invite_codes").update({ redeemed_at: null }).eq("id", res.invite_id);
      return errorResponse("space_full", "Space cannot accept another member", 409);
    }

    await admin
      .from("invite_codes")
      .update({ redeemed_by: createdUser.user.id })
      .eq("id", res.invite_id);

    return jsonResponse({
      space_id: res.space_id,
      user_id: createdUser.user.id,
      recovery_code: recoveryCode,
    });
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
