# DuoLink Tokens, Contrast & Visual Review Reference

*Reference for `duolink-ui-craft`. Grounded in `Duolink Build Prompt.md` §C and `zakariaf/Flutter-Skills` (MIT).*

## 1. Proposed DuoLink Palette (verify contrast in M1 before locking)

`Duolink Build Prompt.md` §C1 proposes a calm neutral + desaturated deep green-teal palette as a **starting proposal** (must be verified and adjusted if any foreground/background pair fails WCAG AA):

| Semantic Slot | Light Hex | Dark Hex | Usage & Paired Check |
|---|---|---|---|
| `surfaceBase` | `#F6F5F2` | `#121513` | Primary screen background |
| `surfaceRaised` | `#FFFFFF` | `#1A1E1C` | App bar, composer sheet, raised panels |
| `surfaceSunken` | `#ECEAE5` | `#0D0F0E` | Input well, subtle recessed groups |
| `textPrimary` | `#171A18` | `#ECEFEC` | Primary copy (`>= 4.5:1` on all surfaces) |
| `textSecondary` | `#55605A` | `#A3ADA6` | Timestamps, secondary metadata (`>= 4.5:1` on `surfaceBase`/`surfaceRaised`/`surfaceSunken`) |
| `accentPrimary` | `#1F6F5C` | `#6BC4A6` | Primary buttons, active indicators (`>= 3.0:1` UI on surfaces) |
| `accentOnPrimary` | `#FFFFFF` | `#0B1411` | Text/icons on `accentPrimary` (`>= 4.5:1`) |
| `bubbleOutgoing` | `#1F6F5C` | `#24493F` | Outgoing bubble (`#FFFFFF` light / `textPrimary` dark `>= 4.5:1`) |
| `bubbleIncoming` | `#E9E7E1` | `#222826` | Incoming bubble (`textPrimary` `>= 4.5:1`) |
| `statusOk` | `#2E7D4F` | `#7FD39D` | Connected / delivered (always paired with icon/label) |
| `statusWarn` | `#9A6A00` | `#E0B04A` | Reconnecting / high data / degraded (always paired with icon/label) |
| `statusDanger` | `#B3261E` | `#F2928C` | Failed / decline / end call (always paired with icon/label) |

> **Important M1 check:** Notice `bubbleOutgoing` (`#24493F`) vs `textPrimary` (`#ECEFEC`), `statusWarn` (`#9A6A00`) on `surfaceSunken` (`#ECEAE5`), and `textSecondary` (`#55605A`) on `bubbleIncoming` (`#E9E7E1`) must all be tested mathematically with `Color.computeLuminance()`. Adjust any failing token in `primitives.dart` and record exact ratios in `docs/design-system.md`.

## 2. Typography, Spacing, Radii, Elevation & Motion Tokens

- **Font family:** `Inter` (SIL OFL), bundled under `assets/fonts/`, declared in `pubspec.yaml`, registered via `LicenseRegistry.addLicense`.
- **Scale:** `12 / 14 / 16 / 18 / 22 / 28` logical px; fixed weights `400` (regular), `500` (medium), `600` (semibold). Respect `MediaQuery.boldTextOf(context)` and `MediaQuery.textScalerOf(context)` (to `>= 2.0x`).
- **Tabular digits:** Apply `FontFeature.tabularFigures()` to call timers (`00:12:45`), message timestamps, and live Diagnostics metrics (`RTT`, `kbps`, `MB`).
- **Spacing (4-pt grid):** `4, 8, 12, 16, 24, 32`.
- **Radii:** `4, 8, 12, 20, full`; message bubbles use `16` with `4` on the tail corner.
- **Elevation:** Max 3 levels; prefer 1dp subtle hairline borders over drop shadows in dark theme.
- **Motion:** `120 ms` (micro feedback), `200 ms` (state transitions, ease-out enter / ease-in exit), `320 ms` (sheet/call transitions). Wrap via `resolveMotion(context, full)` returning `Duration.zero` when `MediaQuery.disableAnimationsOf(context)` is true. Set `MaterialApp(..., themeAnimationStyle: AnimationStyle.noAnimation)` or interpolate extensions cleanly.

## 3. Pure-Dart WCAG Contrast Unit Test Pattern

```dart
double contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}
```

Test every declared foreground/background pair (body text `>= 4.5`, large text & meaningful UI borders/icons `>= 3.0`) across **both** light and dark `AppColors` instances.

## 4. Screen-State & End-of-Milestone Review Checklist

Verify every DuoLink screen has real, non-placeholder implementations for:
- **Onboarding / pairing:** generate code + QR + countdown + regenerate/revoke; partner code input/QR scan + password; distinct errors (expired, used, max attempts, space full); recovery code display/ack.
- **Conversation:** date separators, grouped bubbles, status ticks (`sending`/`sent`/`delivered`/`failed` with retry/`read` if enabled), reply/copy/delete, multiline composer, paginated history, offline/reconnecting banner, empty first-message prompt.
- **Incoming call:** full-screen layout with partner name/avatar-initial, call type, large separated Accept/Decline buttons (`>= 56 dp`), lock-screen safe presentation, heads-up fallback.
- **Outgoing / active voice / active video:** explicit status labels (`ringing`, `connecting`, `reconnecting`, `busy`, `declined`, `no answer`, `failed`), mute/speaker/Bluetooth route, draggable local video corner, auto-hiding controls, "video paused to protect audio" banner + resume action, landscape support.
- **Settings, Privacy, Call History & Diagnostics:** honest "What is and isn't encrypted" copy, real Diagnostics values only when live/recorded (hide or label empty state honestly when no call data exists).
