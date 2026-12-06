# Known Limitations (MVP)

1. **Stored text messages are NOT end-to-end encrypted (E2EE) in MVP.**
   - Call media uses WebRTC **DTLS-SRTP** (encrypted peer-to-peer).
   - Stored messages and metadata sit in PostgreSQL behind strict two-member RLS, encrypted at rest and over TLS in transit, meaning backend admins with `service_role` keys could read database rows.
   - Client-side Double Ratchet / MLS E2EE (M8) is intentionally deferred until after core reliability and security audits.
2. **Android Force-Stop stops background FCM delivery.**
   - If the user manually presses **Force Stop** in Android Settings -> App Info, Android freezes all background receivers including FCM until the app is opened again. Swiping from Recents does *not* force-stop on stock Android, though aggressive OEM task killers (MIUI, ColorOS, OxygenOS) may still delay wake-ups unless Battery Optimization is set to **Unrestricted**.
3. **Android 14+ Sideloaded Full-Screen Intent permission.**
   - Non-Play-Store sideloaded builds do not auto-grant `USE_FULL_SCREEN_INTENT` on Android 14+. Users must toggle it once in **Settings -> Permissions & Call Reliability** if they want lock-screen full-screen ringing instead of heads-up notifications.
4. **MVP Feature Scope Exclusions.**
   - Two users only (strictly `<= 2` active members).
   - Text messaging + reply quotes + 1:1 audio/video calling only (no file/photo attachments, group chats, web client, or iOS builds yet).
5. **Local device logs retain non-sensitive events only.**
   - Diagnostic logs are sanitized before in-memory buffering (`AppLogger` strips bodies, tokens, SDP, ICE candidates, and codes). Crash logs written by Android OS outside DuoLink aren't managed by `AppLogger`.
