---
name: duolink-ui-craft
description: >-
  Guides DuoLink Flutter mobile UI design and implementation with an intimate,
  calm, instrument-like aesthetic (Signal-like restraint plus WhatsApp-like
  messaging ergonomics). Use when creating or editing DuoLink themes, light/dark
  ColorSchemes, ThemeExtensions, typography (Inter), screen layouts, message
  bubbles, call controls, loading/empty/error/offline states, accessibility
  (WCAG AA contrast, 48dp/56dp tap targets, 200% text scaling, reduce-motion),
  or conducting end-of-milestone visual reviews. Rejects generic AI gradients,
  glassmorphism, neon glows, decorative blobs, emoji icons, and fake charts.
---

# DuoLink UI Craft

*Adapted for DuoLink Flutter Android UI from `anthropics/skills` (`skills/frontend-design/SKILL.md`, Apache 2.0) and `zakariaf/Flutter-Skills` (`design-system-structure`, `ui-states-and-feedback`, `accessibility-as-code`, `design-review-workflow`, MIT). Modified for DuoLink's Flutter-only two-person messaging and calling specification.*

Build a calm, intimate, instrument-like native Android interface: quiet neutral surfaces, **one** restrained deep green-teal accent, strong typographic hierarchy, and familiar two-person messaging ergonomics. Before designing or editing UI, verify `docs/design-system.md` (when present) and `Duolink Build Prompt.md` §C.

Read [DuoLink tokens, contrast & visual-review reference](./references/duolink-tokens-and-a11y.md) for the proposed light/dark palette, 4-pt spacing/radii/motion tokens, WCAG contrast test template, and screen-state checklist.

## Non-negotiable visual & structural rules

1. **Reject generic AI aesthetics.** Never use purple/blue AI gradients, glassmorphism/blur cards, neon glows, decorative blobs, identical rounded SaaS cards, tracked-out ALL-CAPS eyebrow labels above every heading, arbitrary font mixes, emoji as primary navigation/status icons, fake charts, or dead controls.
2. **Respect single-conversation navigation.** DuoLink has no inbox and no tab bar. Launch goes directly to onboarding/pairing (if unpaired) or the single conversation (if paired). Keep app-bar actions scoped to partner name + connection/presence state, voice call, video call, and overflow (*Call history*, *Settings & privacy*, *Connection diagnostics*).
3. **Two-tier token discipline via `ThemeExtension`.**
   - Tier 1 (`lib/design_system/primitives.dart` or `lib/theme/primitives.dart`): raw color/dimension literals live only here.
   - Tier 2 (`ThemeExtension` semantic slots such as `surfaceBase`, `surfaceRaised`, `surfaceSunken`, `textPrimary`, `textSecondary`, `accentPrimary`, `accentOnPrimary`, `bubbleOutgoing`, `bubbleIncoming`, `statusOk`, `statusWarn`, `statusDanger`): widgets read only semantic slots via an asserting `of(context)` — never `?? fallback` and never raw `Color(0x...)` or `Colors.*` (except `Colors.transparent`) in feature widgets.
4. **Hand-author both light and dark `ColorScheme`.** Never use `ColorScheme.fromSeed` or `dynamic_color` (seed overrides do not propagate across all M3 surface container roles, and wallpaper-derived palettes break verified contrast). Register every `ThemeExtension` on both `light` and `dark` `ThemeData`, implement complete `copyWith` and `lerp`, and restore saved `ThemeMode` before `runApp` to prevent first-frame luminance flash.
5. **Bundle typography and icons locally.** Use **Inter** (SIL OFL) bundled as an asset via `pubspec.yaml` and registered with `LicenseRegistry` — never `google_fonts` runtime network fetching. Use one verified open-source icon family (**Lucide**, ISC, or **Material Symbols**, Apache 2.0) consistently across the app.
6. **Non-happy UI states resolved in one exhaustive `switch`.** Every screen explicitly handles loading, empty, error, offline/reconnecting, and content in a single `switch` over its sealed state or `AsyncValue` — never a triad of `isLoading`/`error`/`items` booleans.
   - Never display `e.toString()`, stack traces, or exception class names in UI; map typed `Failure.code` values to plain, active-voice copy explaining what happened and how to retry/recover.
   - Use the lowest adequate surface: inline (field/per-message failure with retry) < snackbar (transient result/Undo) < banner (persistent offline/reconnecting/audio-only degradation) < modal dialog (only decisions requiring immediate resolution, handling `null` dismissal explicitly).
7. **Accessibility as code, not an afterthought.**
   - **Contrast:** Verify every semantic foreground/background pair in **both** light and dark themes via a `Color.computeLuminance()` unit test (`>= 4.5:1` normal text, `>= 3.0:1` large text and non-text UI). Never rely on `meetsGuideline(textContrastGuideline)` alone.
   - **Tap targets:** Enforce `>= 48x48 dp` on all interactive controls (`>= 56x56 dp` with generous separation on incoming/active call Accept/Decline/End controls).
   - **Text scaling:** Respect system `MediaQuery.textScalerOf(context)` up to at least `2.0x`. Never use `MediaQuery.withClampedTextScaling`, deprecated `textScaleFactor`, `FittedBox`, or `ellipsis` on essential labels to hide overflow; build flexible wrapping layouts instead. Use `FontFeature.tabularFigures()` for call timers, timestamps, and live diagnostics counters.
   - **No color-only state:** Pair every status (message ticks, connection state, call quality, validation) with at least two non-color signals (distinct glyph/icon + text label/semantic value).
   - **Semantics & motion:** Label every `Icon`/`Image` or mark decorative elements `ExcludeSemantics`; use `Semantics(liveRegion: true)` for transient status changes (reconnecting, video paused for audio). Read `MediaQuery.disableAnimationsOf(context)` and collapse transitions (`120/200/320 ms`) to `Duration.zero` under reduced motion.

## Design & copy workflow

1. **Check the spec first:** Read the target screen requirements in `Duolink Build Prompt.md` §C3 before composing widgets.
2. **Design in two passes:** Map screen hierarchy, states (empty, loading, error, offline, permission-denied, landscape video), and token slots before writing widget code. Check if any element looks like a generic template dashboard — strip decorative chrome and keep every control functional.
3. **Copywriting discipline:** Plain verbs, sentence case, user-facing language (e.g., "Calls use device-to-device encryption; messages are readable on the server" — never jargon or dishonest privacy claims). Keep action labels consistent from trigger to feedback.
4. **Visual verification at milestone end:** Capture real screenshots (light + dark, `2.0x` text scale, key call/chat/error states, landscape video) on target Android hardware/emulator and inspect them. Run `flutter_a11y_agent` and widget overflow/contrast tests before signing off a UI milestone.

## Definition of done

- [ ] No raw hex colors, `Colors.*` (other than `transparent`), hardcoded `fontSize`, or magic `Duration`/`BorderRadius` outside the design-system folder.
- [ ] Both light and dark themes hand-authored, `ThemeExtension`s attached to both, and pure-Dart WCAG AA luminance tests pass for all paired tokens.
- [ ] Every screen implements loading, empty, error, offline, and permission states cleanly with active-voice recovery actions.
- [ ] All interactive targets `>= 48 dp` (`>= 56 dp` for primary call actions), `2.0x` text scale tested without clipping, `disableAnimations` collapses motion to `Duration.zero`, and no status relies on color alone.
- [ ] Zero placeholder text, fake network metrics, emoji icons, gradients, glows, or non-functional buttons.

## Attribution & License

- Incorporates principles adapted from `anthropics/skills` (`skills/frontend-design/SKILL.md`), licensed under the **Apache License 2.0** (see [LICENSE-APACHE-2.0.txt](./LICENSE-APACHE-2.0.txt)). Modified for DuoLink Flutter mobile UI.
- Incorporates structural Flutter design-system, UI-state, accessibility, and review patterns adapted from `zakariaf/Flutter-Skills` (`Copyright (c) 2026 Zakaria Fatahi`), licensed under the **MIT License**.
