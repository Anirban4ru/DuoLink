import {
  CORS_HEADERS,
  createServiceClient,
  errorResponse,
  jsonResponse,
  requireAuthenticatedUser,
} from "../_shared/utils.ts";

function base64Url(input: Uint8Array | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const body = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s+/g, "");
  const bin = atob(body);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out.buffer;
}

async function getFcmAccessToken(sa: { client_email: string; private_key: string }): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64Url(
    JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sigBytes = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claim}`),
  );
  const jwt = `${header}.${claim}.${base64Url(new Uint8Array(sigBytes))}`;

  const tokenResp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!tokenResp.ok) throw new Error("OAuth2 FCM token exchange failed");
  const json = await tokenResp.json();
  return json.access_token as string;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }
  if (req.method !== "POST") {
    return errorResponse("method_not_allowed", "POST required", 405);
  }

  try {
    const admin = createServiceClient();
    const webhookSecret = Deno.env.get("WEBHOOK_SHARED_SECRET") ?? "";
    const providedSecret = req.headers.get("x-webhook-secret") ?? "";

    let callerId: string | null = null;
    if (webhookSecret && providedSecret === webhookSecret) {
      callerId = null; // Trusted DB webhook invocation
    } else {
      const auth = await requireAuthenticatedUser(req, admin);
      if (auth instanceof Response) return auth;
      callerId = auth.userId;
    }

    const payload = await req.json().catch(() => ({}));
    // Supports either direct { call_id } or Supabase DB webhook { record: { id, ... } }
    const callId = typeof payload.call_id === "string"
      ? payload.call_id
      : typeof payload?.record?.id === "string"
      ? payload.record.id
      : "";

    if (!callId) {
      return errorResponse("invalid_input", "call_id required", 400);
    }

    const { data: callRow } = await admin
      .from("calls")
      .select("id, space_id, caller_id, callee_id, call_type, state")
      .eq("id", callId)
      .maybeSingle();

    if (!callRow || callRow.state !== "ringing") {
      return jsonResponse({ sent: 0, reason: "call_not_ringing" });
    }
    if (callerId !== null && callRow.caller_id !== callerId) {
      return errorResponse("forbidden", "Only the call initiator can notify callee", 403);
    }

    const { data: callerMember } = await admin
      .from("space_members")
      .select("display_name")
      .eq("space_id", callRow.space_id)
      .eq("user_id", callRow.caller_id)
      .maybeSingle();

    const { data: tokens } = await admin
      .from("device_tokens")
      .select("id, fcm_token")
      .eq("space_id", callRow.space_id)
      .eq("user_id", callRow.callee_id)
      .is("revoked_at", null);

    if (!tokens || tokens.length === 0) {
      return jsonResponse({ sent: 0, reason: "no_callee_tokens" });
    }

    const saJson = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON") ?? "";
    const projectId = Deno.env.get("FCM_PROJECT_ID") ?? "";
    if (!saJson || !projectId) {
      return jsonResponse({ sent: 0, reason: "fcm_not_configured" });
    }

    const sa = JSON.parse(saJson) as { client_email: string; private_key: string };
    const accessToken = await getFcmAccessToken(sa);

    let sent = 0;
    for (const row of tokens) {
      // Data-only high-priority payload (NO message bodies, NO SDP/ICE)
      const fcmResp = await fetch(
        `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token: row.fcm_token,
              data: {
                type: "incoming_call",
                call_id: String(callRow.id),
                space_id: String(callRow.space_id),
                caller_id: String(callRow.caller_id),
                call_type: String(callRow.call_type),
                caller_name: String(callerMember?.display_name ?? "Partner"),
              },
              android: {
                priority: "HIGH",
                ttl: "45s",
              },
            },
          }),
        },
      );
      if (fcmResp.ok) {
        sent += 1;
      } else if (fcmResp.status === 404 || fcmResp.status === 410) {
        await admin
          .from("device_tokens")
          .update({ revoked_at: new Date().toISOString() })
          .eq("id", row.id);
      }
    }

    return jsonResponse({ sent });
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
