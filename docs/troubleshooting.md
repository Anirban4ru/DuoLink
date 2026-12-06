# Troubleshooting Guide

## Onboarding & Pairing Errors

- **"Supabase backend credentials are not injected in this build"**
  - Build/run with `--dart-define-from-file=app/dart_defines.json` containing valid `DUOLINK_SUPABASE_URL` and `DUOLINK_SUPABASE_ANON_KEY`.
- **Owner cannot sign up inside app**
  - Public sign-ups are intentionally disabled (`enable_signup = false`). Provision the owner user once in Supabase Auth Dashboard -> Authentication -> Users, then sign in on the **Owner Sign In** tab.
- **Invite rejected (`expired`, `already_used`, `too_many_attempts`, `space_full`)**
  - Invites expire after 15 minutes, revoke after 5 failed tries, and allow strictly 2 active space members. Owner can mint a fresh invite from **Invite Partner**.

## Calling, WebRTC & Push Issues

- **Incoming call notification appears as heads-up banner instead of full-screen when locked (Android 14+)**
  - Sideloaded APKs do not receive `USE_FULL_SCREEN_INTENT` automatically. Go to **Settings -> Permissions & Call Reliability -> Open Full-Screen Call Settings** and enable full-screen notifications.
- **Calls fail behind mobile carrier CGNAT or strict corporate Wi-Fi**
  - Check **Call Diagnostics & Data Saver -> Force TURN Relay Only**. If relayed calls fail (`call.turn_unavailable` or ICE failed), inspect Supabase Edge Function logs for `turn-credentials` and verify `CLOUDFLARE_TURN_TOKEN_ID` + `CLOUDFLARE_TURN_API_TOKEN`.
- **Calls disconnect or ring late while phone sleeps**
  - Open **Permissions & Call Reliability -> Battery Optimization** and set DuoLink to **Unrestricted**. Ensure you did not press **Force Stop** in Android Settings.

## Local Build & Tooling Issues

- **`dart run build_runner build` fails with `'dart compile' does not support build hooks`**
  - Use JIT mode on Dart 3.10.x: `dart run build_runner build --force-jit`.
- **`flutter build apk` fails on missing Android licenses**
  - Run `flutter doctor --android-licenses` locally and accept SDK licenses.
