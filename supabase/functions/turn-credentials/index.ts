import {
  CORS_HEADERS,
  createServiceClient,
  errorResponse,
  jsonResponse,
  requireAuthenticatedUser,
} from "../_shared/utils.ts";

async function hmacSha1Base64(secret: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-1" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(message));
  return btoa(String.fromCharCode(...new Uint8Array(sig)));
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
    const auth = await requireAuthenticatedUser(req, admin);
    if (auth instanceof Response) return auth;

    const { data: member } = await admin
      .from("space_members")
      .select("space_id")
      .eq("user_id", auth.userId)
      .is("revoked_at", null)
      .maybeSingle();

    if (!member) {
      return errorResponse("forbidden", "Active space membership required", 403);
    }

    const ttlSeconds = 3600;
    const cfKeyId = Deno.env.get("CLOUDFLARE_TURN_TOKEN_ID") ?? "";
    const cfToken = Deno.env.get("CLOUDFLARE_TURN_API_TOKEN") ?? "";

    if (cfKeyId && cfToken) {
      const cfResp = await fetch(
        `https://rtc.live.cloudflare.com/v1/turn/keys/${cfKeyId}/credentials/generate-ice-servers`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${cfToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            ttl: ttlSeconds,
            customIdentifier: auth.userId,
          }),
        },
      );

      if (!cfResp.ok) {
        return errorResponse("turn_provider_error", "Failed to mint Cloudflare TURN credentials", 502);
      }

      const data = await cfResp.json();
      return jsonResponse({
        iceServers: data.iceServers ?? [],
        ttlSeconds,
        provider: "cloudflare",
      });
    }

    // Optional self-hosted coturn use-auth-secret REST fallback
    const coturnUrlsRaw = Deno.env.get("COTURN_URLS") ?? "";
    const coturnSecret = Deno.env.get("COTURN_AUTH_SECRET") ?? "";
    if (coturnUrlsRaw && coturnSecret) {
      const expiry = Math.floor(Date.now() / 1000) + ttlSeconds;
      const username = `${expiry}:${auth.userId}`;
      const credential = await hmacSha1Base64(coturnSecret, username);
      const urls = coturnUrlsRaw.split(",").map((u) => u.trim()).filter(Boolean);
      return jsonResponse({
        iceServers: [
          { urls: ["stun:stun.cloudflare.com:3478"] },
          { urls, username, credential },
        ],
        ttlSeconds,
        provider: "coturn",
      });
    }

    // Safe explicit unconfigured TURN response (STUN-only baseline for local LAN dev)
    return jsonResponse({
      iceServers: [{ urls: ["stun:stun.cloudflare.com:3478"] }],
      ttlSeconds,
      provider: "stun_only_unconfigured",
    });
  } catch (_err) {
    return errorResponse("internal_error", "Unexpected server error", 500);
  }
});
