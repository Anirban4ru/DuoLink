import {
  CORS_HEADERS,
  createServiceClient,
  errorResponse,
  jsonResponse,
  requireAuthenticatedUser,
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

    const { data: caller } = await admin
      .from("space_members")
      .select("space_id")
      .eq("user_id", auth.userId)
      .is("revoked_at", null)
      .maybeSingle();

    if (!caller) {
      return errorResponse("forbidden", "Active membership required", 403);
    }

    const body = await req.json().catch(() => ({}));
    const tokenId = typeof body.device_token_id === "string" ? body.device_token_id : "";
    const targetUserId = typeof body.target_user_id === "string" ? body.target_user_id : "";

    if (tokenId) {
      const { data: tok } = await admin
        .from("device_tokens")
        .select("id, space_id, user_id")
        .eq("id", tokenId)
        .maybeSingle();

      if (!tok || tok.space_id !== caller.space_id) {
        return errorResponse("not_found", "Device token not found in space", 404);
      }

      await admin
        .from("device_tokens")
        .update({ revoked_at: new Date().toISOString() })
        .eq("id", tok.id);

      return jsonResponse({ revoked_token_id: tok.id });
    }

    if (targetUserId) {
      const { data: target } = await admin
        .from("space_members")
        .select("user_id")
        .eq("space_id", caller.space_id)
        .eq("user_id", targetUserId)
        .is("revoked_at", null)
        .maybeSingle();

      if (!target) {
        return errorResponse("not_found", "Target user is not in your space", 404);
      }

      await admin
        .from("device_tokens")
        .update({ revoked_at: new Date().toISOString() })
        .eq("space_id", caller.space_id)
        .eq("user_id", target.user_id);

      // Force global session sign-out via Supabase Auth Admin API
      await admin.auth.admin.signOut(target.user_id, "global");
      return jsonResponse({ revoked_user_id: target.user_id });
    }

    return errorResponse("invalid_input", "device_token_id or target_user_id required", 400);
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
