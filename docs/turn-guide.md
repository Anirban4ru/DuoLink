# TURN Server & Cloudflare Calls Guide

Symmetric carrier-grade NAT (CGNAT) and strict corporate firewalls frequently block direct STUN peer-to-peer WebRTC media paths. A TURN relay guarantees calls still connect over TLS/UDP/TCP.

## Recommended Managed Setup: Cloudflare Calls TURN

1. Log in to Cloudflare Dashboard -> **Calls** -> **TURN Keys**.
2. Create a TURN Key and record:
   - `CLOUDFLARE_TURN_TOKEN_ID`
   - `CLOUDFLARE_TURN_API_TOKEN`
3. Store both in Supabase Edge Function secrets:
   ```bash
   supabase secrets set CLOUDFLARE_TURN_TOKEN_ID="..." CLOUDFLARE_TURN_API_TOKEN="..."
   ```
4. Client requests short-lived credentials (`ttl: 3600` seconds) per call via `turn-credentials` Edge Function; long-lived API tokens never leave Edge Functions.

## Optional Self-Hosted Fallback (`coturn`)

If self-hosting `coturn` on a static public VPS (`turnserver.conf` with `use-auth-secret`, `static-auth-secret`, TLS certificates on port `5349`):
```bash
supabase secrets set COTURN_URLS="turns:turn.yourdomain.com:5349?transport=tcp,turn:turn.yourdomain.com:3478?transport=udp" COTURN_AUTH_SECRET="..."
```
Open firewall ports `3478/udp+tcp`, `5349/tcp`, and `49152-65535/udp` if relaying over UDP.

## Data-Saver Relay Considerations

- Video streams over TURN count toward Cloudflare's monthly egress allowance (~1 TB/month free tier at time of design; verify current plan terms).
- Using **Data Saver** mode (`R2: 360p / 300 kbps`, `R1: 180p / 150 kbps`) cuts relayed bandwidth roughly **4x–8x** compared to uncapped 720p HD calls.
- To verify your TURN relay works independently of direct LAN Wi-Fi, enable **Force TURN Relay Only** in **Call Diagnostics & Data Saver**, make a test call, and verify **ICE path** displays **TURN relay**.
