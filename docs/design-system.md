# DuoLink Design System & WCAG Contrast Report

*Milestone M1 deliverable (`Duolink Build Prompt.md` §C).*

## 1. Visual Direction

- **Character:** Calm, intimate, instrument-like (Signal-like restraint with WhatsApp-like messaging ergonomics).
- **Typography:** Bundled **Inter** variable font (`assets/fonts/Inter.ttf`, SIL OFL 1.1, registered in `LicenseRegistry`), scale `12 / 14 / 16 / 18 / 22 / 28`, weights `400 / 500 / 600`, `FontFeature.tabularFigures()` on call timers, timestamps, and live diagnostics.
- **Icons:** **Lucide** (`lucide_icons_flutter`, MIT / ISC) — single consistent vector family across the app.
- **Spacing & Radii:** 4-pt grid (`4, 8, 12, 16, 24, 32`); radii `4, 8, 12, 16` (bubbles with `4` tail corner), `20`, `full`.
- **Motion:** `120 / 200 / 320 ms` (`easeOut` enter / `easeIn` exit); `AppTokens.resolveMotion` collapses durations to `Duration.zero` under OS reduce-motion (`MediaQuery.disableAnimationsOf`).

## 2. Semantic Palette & Verified WCAG 2.2 AA Contrast Ratios

> **Adjustment recorded:** Starting proposal `statusWarn` (`#9A6A00`) scored `4.34:1` on `surfaceBase` (`#F6F5F2`) and `3.94:1` on `surfaceSunken` (`#ECEAE5`), failing the `4.5:1` text floor. Darkened light `statusWarn` to **`#7C5200`**, achieving `6.29:1` on `surfaceBase`, `6.85:1` on `surfaceRaised`, and `5.70:1` on `surfaceSunken`.

| Slot | Light Hex | Dark Hex | Light Ratio (on Base / Primary) | Dark Ratio (on Base / Primary) |
|---|---|---|---|---|
| `surfaceBase` | `#F6F5F2` | `#121513` | — | — |
| `surfaceRaised` | `#FFFFFF` | `#1A1E1C` | — | — |
| `surfaceSunken` | `#ECEAE5` | `#0D0F0E` | — | — |
| `textPrimary` | `#171A18` | `#ECEFEC` | `16.09:1` | `15.87:1` |
| `textSecondary` | `#55605A` | `#A3ADA6` | `6.01:1` (`5.45:1` sunken) | `7.95:1` |
| `accentPrimary` / `accentOnPrimary` | `#1F6F5C` / `#FFFFFF` | `#6BC4A6` / `#0B1411` | `6.02:1` text (`5.52:1` on base) | `8.97:1` text (`8.82:1` on base) |
| `bubbleOutgoing` / `bubbleOutgoingText` | `#1F6F5C` / `#FFFFFF` | `#24493F` / `#ECEFEC` | `6.02:1` | `8.63:1` |
| `bubbleIncoming` (`textPrimary` / `textSecondary`) | `#E9E7E1` | `#222826` | `14.18:1` / `5.30:1` | `12.95:1` / `6.49:1` |
| `statusOk` | `#2E7D4F` | `#7FD39D` | `4.63:1` | `10.25:1` |
| `statusWarn` | `#7C5200` *(tuned)* | `#E0B04A` | `6.29:1` (`5.70:1` sunken) | `9.17:1` |
| `statusDanger` | `#B3261E` | `#F2928C` | `6.00:1` | `8.11:1` |

Automated verification lives in `app/test/design_system/contrast_test.dart` and `app/test/design_system/gallery_widget_test.dart`.
