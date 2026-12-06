# WebRTC Signaling, ICE Restart & Android 14+ Lifecycle Reference

*Reference for `duolink-webrtc-calling`. Verify exact installed signatures in `pubspec.lock`.*

## 1. End-to-End Call Setup & Signaling Sequence

1. **Initiate (`Caller`):** Verify mic (and camera if video) runtime permissions -> insert `calls` row (`state = 'ringing'`) -> DB webhook triggers `notify-incoming-call` Edge Function -> high-priority data-only FCM sent to callee.
2. **Wake & Ring (`Callee`):** `@pragma('vm:entry-point')` background handler validates payload -> checks/surfaces `CallStyle` full-screen intent (or heads-up fallback if `!canUseFullScreenIntent()`) -> joins private channel `call:<call_id>` (`RealtimeChannelConfig(private: true)`).
3. **TURN Prep (Both):** Call `turn-credentials` Edge Function -> build `RTCConfiguration` with Google/Cloudflare STUN + short-lived TURN servers (`iceTransportPolicy: 'all'`, or `'relay'` when diagnostics relay-force toggle is active).
4. **Accept & Negotiate:** Callee accepts (ensuring runtime mic/camera permissions BEFORE starting `microphone`/`camera` foreground service) -> updates `calls` state -> caller creates SDP offer (`createOffer`) -> sets local description -> sends via Broadcast `offer` -> callee sets remote, creates answer (`createAnswer`), sends via Broadcast `answer` -> exchange trickle `ice_candidate` messages (buffer remote ICE candidates until `setRemoteDescription` completes!).
5. **Disconnection & ICE Restart:**
   - On `RTCIceConnectionStateDisconnected` lasting ~3 s or connectivity interface transition: caller calls `peerConnection.restartIce()`, creates offer with `{'iceRestart': true}`, sends via Broadcast; if `failed` or unrecovered after ~30 s, transition call state to `failed` and clean up.

## 2. Perfect Negotiation (Mid-Call Video Enable/Disable)

Assign roles deterministically from `calls` row: **caller = impolite**, **callee = polite**.
- Track `makingOffer`, `ignoreOffer`, and `isSettingRemoteAnswerPending`.
- When `onNegotiationNeeded` fires: set `makingOffer = true`, create offer, `setLocalDescription`, send offer, clear `makingOffer` in `finally`.
- On incoming offer when `offerCollision = makingOffer || signalingState != 'stable'`:
  - **Impolite (caller):** set `ignoreOffer = true` and drop colliding offer.
  - **Polite (callee):** rollback/accept incoming offer cleanly and send answer.

## 3. Android 14+ (API 34+) Manifest & Foreground Service Guards

Required manifest permissions for DuoLink calling:
- `RECORD_AUDIO`, `CAMERA`, `POST_NOTIFICATIONS` (Android 13+), `BLUETOOTH_CONNECT` (Android 12+ if routing Bluetooth headsets explicitly).
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_PHONE_CALL`, `FOREGROUND_SERVICE_MICROPHONE`, `FOREGROUND_SERVICE_CAMERA`.
- `USE_FULL_SCREEN_INTENT` (if sideloaded on Android 14+, check `NotificationManager.canUseFullScreenIntent()` and guide user to `Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT` if disabled; fall back to high-priority heads-up notification).
- On the `<service>` declaration: `android:foregroundServiceType="phoneCall|microphone|camera"` (or split voice vs video FGS starts so camera FGS permission isn't required for voice-only calls!).
- **Critical runtime ordering:** On Android 14+, starting a `microphone` or `camera` foreground service without the corresponding runtime permission already granted throws a `SecurityException`. Also handle `ForegroundServiceStartNotAllowedException` defensively if triggered from restricted background states.
- Clean teardown: stop foreground service, clear `CallStyle` notification, dispose local/remote `MediaStream` tracks, dispose `RTCVideoRenderer`s, and close `RTCPeerConnection` on call end/decline/failure.
