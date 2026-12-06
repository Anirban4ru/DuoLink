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
    const mode = typeof body.mode === "string" ? body.mode : "my_messages";

    if (mode === "purge_expired") {
      const { data: purged } = await admin.schema("private").rpc("purge_expired_data");
      return jsonResponse({ mode, purged });
    }

    if (mode === "all_history") {
      await admin.from("messages").delete().eq("space_id", caller.space_id);
      await admin
        .from("calls")
        .delete()
        .eq("space_id", caller.space_id)
        .in("state", ["ended", "declined", "busy", "no_answer", "failed"]);
      return jsonResponse({ mode, status: "deleted" });
    }

    // Default: delete caller's own sent messages
    await admin
      .from("messages")
      .delete()
      .eq("space_id", caller.space_id)
      .eq("sender_id", auth.userId);

    return jsonResponse({ mode: "my_messages", status: "deleted" });
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
