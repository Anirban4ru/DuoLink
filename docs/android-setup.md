# Android Setup & Lifecycle Reliability Guide

DuoLink is an Android-first app supporting Android 7.0 (`minSdk 24`) through Android 15 (`compileSdk 36`, `targetSdk 35`).

## 1. Firebase Cloud Messaging (`google-services.json`)

For incoming call wake-ups while the app is backgrounded or closed:
1. Create a Firebase project and register Android package `com.duolink.duolink`.
2. Download `google-services.json` and save it at:
   `app/android/app/google-services.json`
   *(Ignored by `.gitignore`; Gradle applies `com.google.gms.google-services` automatically when present and skips cleanly when omitted.)*
3. Configure `FCM_PROJECT_ID` and `FCM_SERVICE_ACCOUNT_JSON` on Supabase Edge Functions so `notify-incoming-call` delivers high-priority (`android.priority: "HIGH"`) **data-only** pushes (`type=incoming_call`).

## 2. Permissions Requested Contextually

DuoLink declares least-privilege permissions in `app/android/app/src/main/AndroidManifest.xml` (no contacts, location, external storage, or advertising ID):
- `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `BLUETOOTH_CONNECT`: Requested when placing or accepting a call.
- `CAMERA`: Requested only when scanning a partner QR code or placing/enabling video.
- `POST_NOTIFICATIONS` (Android 13+): Requested for incoming calls and message alerts.

## 3. Android 14+ Foreground Services & Full-Screen Intent (`USE_FULL_SCREEN_INTENT`)

- `CallForegroundService` starts only when entering a call and binds `FOREGROUND_SERVICE_TYPE_MICROPHONE` / `CAMERA` strictly after inspecting runtime grants via `ContextCompat.checkSelfPermission`, avoiding Android 14+ `SecurityException` crashes.
- **Sideloaded APK Note:** Play Store communication apps receive `USE_FULL_SCREEN_INTENT` automatically on Android 14+, whereas **sideloaded APKs** often start with Full-Screen Intent disabled by default.
  - Open **Settings -> Permissions & Call Reliability -> Open Full-Screen Call Settings** to grant **Display over lock screen / Full-screen notifications**.
  - When denied, DuoLink degrades gracefully to high-priority `CallStyle` heads-up notifications without crashing.

## 4. Battery Optimization & Force-Stop Caveat

- OEMs (Xiaomi, OnePlus, Samsung, Vivo, Oppo) may delay FCM delivery under strict Doze / background restrictions. Use **Permissions & Call Reliability -> Open Battery Settings** and set DuoLink to **Unrestricted**.
- **Important OS Constraint:** Manually pressing **Force Stop** in Android System Settings places the app in Android's stopped state and **blocks all FCM delivery** until the user launches DuoLink again.
