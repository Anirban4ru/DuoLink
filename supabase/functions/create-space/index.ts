import {
  CORS_HEADERS,
  createServiceClient,
  errorResponse,
  generateRecoveryCode,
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

    const body = await req.json().catch(() => ({}));
    const displayName = typeof body.display_name === "string" ? body.display_name.trim() : "";
    const spaceName = typeof body.space_name === "string" && body.space_name.trim().length > 0
      ? body.space_name.trim().slice(0, 64)
      : "Our Space";

    if (displayName.length < 1 || displayName.length > 64) {
      return errorResponse("invalid_input", "display_name must be 1..64 characters", 400);
    }

    // Check caller isn't already in a space
    const { data: existingMember } = await admin
      .from("space_members")
      .select("space_id")
      .eq("user_id", auth.userId)
      .maybeSingle();

    if (existingMember) {
      return errorResponse("already_in_space", "Account already belongs to a private space", 409);
    }

    // MVP single-space policy: prevent creating extra spaces if one exists already
    const { count: existingSpaces } = await admin
      .from("spaces")
      .select("id", { count: "exact", head: true });

    if ((existingSpaces ?? 0) > 0) {
      return errorResponse("space_exists", "A private space already exists; redeem an invite instead", 409);
    }

    const recoveryCode = generateRecoveryCode();
    const recoveryHash = await sha256Hex(recoveryCode.replaceAll("-", ""));

    const { data: space, error: spaceErr } = await admin
      .from("spaces")
      .insert({ name: spaceName, created_by: auth.userId })
      .select("id")
      .single();

    if (spaceErr || !space) {
      return errorResponse("create_space_failed", "Could not create space", 500);
    }

    const { error: memberErr } = await admin.from("space_members").insert({
      space_id: space.id,
      user_id: auth.userId,
      role: "owner",
      display_name: displayName,
      recovery_code_hash: recoveryHash,
    });

    if (memberErr) {
      await admin.from("spaces").delete().eq("id", space.id);
      return errorResponse("create_member_failed", "Could not register owner membership", 500);
    }

    return jsonResponse({
      space_id: space.id,
      recovery_code: recoveryCode,
    });
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
