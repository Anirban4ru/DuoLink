# Build & Release Runbook (Sideloaded Android APK)

## 1. Prerequisites

- Flutter SDK `3.38.7` (Dart `3.10.7`), JDK `21`, Android SDK platform `36` & build-tools `34+`.
- Accept Android SDK licenses once on the build machine:
  ```bash
  flutter doctor --android-licenses
  ```
- Create `app/dart_defines.json` from `app/dart_defines.example.json` (contains only public `DUOLINK_SUPABASE_URL` and `DUOLINK_SUPABASE_ANON_KEY`).
- Optional push support: place `app/android/app/google-services.json`.

## 2. Generate a Release Keystore (Sideloaded Distribution)

1. Generate an upload/sideload signing key stored **outside git**:
   ```bash
   keytool -genkey -v -keystore ~/duolink-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias duolink
   ```
2. Create `app/android/key.properties` (excluded via `.gitignore`):
   ```properties
   storePassword=<your-store-password>
   keyPassword=<your-key-password>
   keyAlias=duolink
   storeFile=C:/Users/<you>/duolink-release.jks
   ```
   *(If `key.properties` is omitted during local test builds, `build.gradle.kts` falls back to debug signing; always configure a dedicated keystore before installing on both partners' daily phones.)*

## 3. Build Hardened Release APKs

```bash
cd app
flutter build apk --release \
  --split-per-abi \
  --obfuscate \
  --split-debug-info=build/symbols/0.1.0+1 \
  --dart-define-from-file=dart_defines.json
```

Notes:
- `--release` guarantees debug-only routes (`/debug/gallery`) and debug log buffers are stripped cleanly.
- `--split-per-abi` outputs compact per-ABI APKs (`app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`) instead of a single bloated fat APK.
- `--obfuscate --split-debug-info=...` strips Dart symbol names and archives symbol maps in `app/build/symbols/` for local `flutter symbolize` crash triage.
- R8 (`isMinifyEnabled = true`, `isShrinkResources = true`) runs in `release` mode.
- **Drift Codegen on Dart 3.10.x:** If editing `app_database.dart`, run `dart run build_runner build --force-jit` (AOT builder compilation fails on packages with build hooks such as `objective_c`).

## 4. Install on Both Android Phones

```bash
adb -s <deviceA> install -r app/build/outputs/flutter-apk/app-arm64-v8a-release.apk
adb -s <deviceB> install -r app/build/outputs/flutter-apk/app-arm64-v8a-release.apk
```
After first install on Android 14+, open **Settings -> Permissions & Call Reliability** to verify notifications and full-screen incoming call permission.
