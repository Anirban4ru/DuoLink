# Costs, Quotas & Operations

## Infrastructure Cost Estimate (Two Daily Active Users)

| Component | Usage Pattern (2 Users) | Indicative Free-Tier Fit |
|---|---|---|
| **Supabase Auth & Postgres** | 2 active users, tiny text message rows, 1 space | Fits within Supabase Free tier limits (500 MB DB, 5 GB egress) |
| **Supabase Realtime** | 1 space channel + brief ephemeral `call:<id>` signaling | Low concurrent connections (<= 2) & tiny JSON broadcasts |
| **Cloudflare Calls TURN** | Relayed fallback only when CGNAT blocks direct ICE | Cloudflare Calls provides ~1 TB/month free TURN bandwidth (verify live dashboard terms) |
| **Firebase Cloud Messaging** | Data-only wake-ups for incoming calls & message alerts | Free (no per-message fee on FCM) |

**Estimated monthly operating bill for two personal users:** **\$0/month** inside free-tier limits, unless sustained heavy HD video is relayed strictly over TURN beyond monthly quota. Using **Data Saver** mode significantly stretches relay quota.

## Secret Rotation & Maintenance Checklist

- **Quarterly:** Rotate `CLOUDFLARE_TURN_API_TOKEN` in Cloudflare dashboard and re-apply with `supabase secrets set`.
- **On compromise or phone loss:**
  1. Open **Settings -> Devices & Sessions** on the remaining trusted phone.
  2. Revoke the lost phone's push token / session (`revoke-sessions`).
  3. Rotate `FCM_SERVICE_ACCOUNT_JSON` / `WEBHOOK_SHARED_SECRET` only if server credentials were exposed.
- **Retention cleanup:** Verify daily `purge_expired_data` job or manual retention pruning runs if storage limits are tightened.
