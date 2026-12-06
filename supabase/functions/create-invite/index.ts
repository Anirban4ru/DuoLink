import {
  CORS_HEADERS,
  createServiceClient,
  errorResponse,
  generateRandomCode,
  jsonResponse,
  requireAuthenticatedUser,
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
    const auth = await requireAuthenticatedUser(req, admin);
    if (auth instanceof Response) return auth;

    const { data: membership } = await admin
      .from("space_members")
      .select("space_id, role")
      .eq("user_id", auth.userId)
      .is("revoked_at", null)
      .maybeSingle();

    if (!membership || membership.role !== "owner") {
      return errorResponse("forbidden", "Only the space owner can generate invites", 403);
    }

    const { count: activeMembers } = await admin
      .from("space_members")
      .select("id", { count: "exact", head: true })
      .eq("space_id", membership.space_id)
      .is("revoked_at", null);

    if ((activeMembers ?? 0) >= 2) {
      return errorResponse("space_full", "Space already has two active members", 409);
    }

    // Revoke any prior pending invites before minting a new one
    await admin
      .from("invite_codes")
      .update({ revoked_at: new Date().toISOString() })
      .eq("space_id", membership.space_id)
      .is("redeemed_at", null)
      .is("revoked_at", null);

    const rawCode = generateRandomCode(8);
    const formattedCode = `${rawCode.slice(0, 4)}-${rawCode.slice(4, 8)}`;
    const codeHash = await sha256Hex(rawCode);
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000).toISOString();

    const { data: invite, error: insertErr } = await admin
      .from("invite_codes")
      .insert({
        space_id: membership.space_id,
        created_by: auth.userId,
        code_hash: codeHash,
        expires_at: expiresAt,
      })
      .select("id, expires_at")
      .single();

    if (insertErr || !invite) {
      return errorResponse("invite_failed", "Could not issue invite code", 500);
    }

    return jsonResponse({
      invite_id: invite.id,
      code: formattedCode,
      expires_at: invite.expires_at,
    });
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
