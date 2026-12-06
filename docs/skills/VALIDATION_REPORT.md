# DuoLink Skills Library — Validation Report

*Generated on **2026-12-06** after installing `.agents/skills/`, `AGENTS.md`, and `docs/skills/`.*

---

## 1. Repository & Environment Baseline Observed

- **Workspace:** `c:\Users\anirb\OneDrive\Desktop\DuoLink`
- **Pre-existing workspace files:** `Duolink Build Prompt.md` (authoritative product/architecture/UX/milestone spec, confirmed renamed by the user) and `DuoLink Skilla Prompt.md`.
- **Implementation baseline:** Updating Flutter SDK & completing M0–M7 per `Duolink Build Prompt.md` (with `sqlite3` `3.x` + `drift_flutter` replacing EOL `sqlite3_flutter_libs`).
- **Local toolchain observed:**
  - `Flutter 3.38.7` (stable, 326 days old; `flutter --version` logged a git `fetch --tags` exit code 128 repo-tag warning on the local Flutter SDK clone) / `Dart 3.10.7`
  - `git 2.56.1`, `gh 2.106.0`, `Python 3.14.6` (`PyYAML` not installed)
  - Global Antigravity `flutter` plugin (`v1.0.7`, `BSD-3-Clause`) already active at `C:\Users\anirb\.gemini\config\plugins\flutter` (bundling `flutter/agent-plugins` and `dart-lang/skills`).

---

## 2. Checks Actually Performed & Results

| Check | Scope | Result | Notes |
|---|---|---|---|
| **Directory & manifest structure** | `.agents/skills/*` | **PASS** (7/7) | All 7 directories contain `SKILL.md` (`duolink-ui-craft`, `duolink-flutter-architecture`, `duolink-supabase-backend`, `duolink-webrtc-calling`, `duolink-performance-data-saver`, `duolink-privacy-security`, `duolink-testing-release`). |
| **YAML frontmatter validation** | All 7 `SKILL.md` files | **PASS** | Verified via Python regex extraction + direct inspection of lines 1–15 of every `SKILL.md`: each has `---` delimiters, lowercase hyphenated `name` matching its directory name, and non-empty `description`. *(Note: `PyYAML` was not installed in Python 3.14.6, so full parser AST execution was not run; indentation and block scalar syntax inspected directly.)* |
| **Markdown-only / zero-executable safety** | All files under `.agents/skills/` | **PASS** | Verified only `.md` and `.txt` (`LICENSE-APACHE-2.0.txt`) files exist; 0 `.sh`, `.py`, `.js`, `.ts`, `.bat`, `.ps1`, or binary files present. Zero upstream scripts executed. |
| **Relative link & containment check** | `.agents/skills/**/*.md`, `AGENTS.md`, `docs/skills/*.md` | **PASS** (0 errors) | Every relative link resolves to an existing file, stays within its owning skill folder (for `.agents/skills/`), and uses no local filesystem absolute paths. |
| **Web / React cross-contamination scan** | `.agents/skills/**/*.md` | **PASS** (0 warnings) | Verified zero references to `React`, `Next.js`, `Tailwind`, `useState`, or `document.querySelector`. |
| **Secret & token scan** | `.agents/`, `docs/`, `AGENTS.md` | **PASS** (0 hits) | Scanned for JWTs (`eyJ...`), Google API keys (`AIza...`), GitHub tokens (`gho_`/`ghp_`), Stripe keys, and PEM private keys; 0 hits. |
| **Rule file budget check** | `AGENTS.md` | **PASS** | `2,732` bytes (well under Antigravity's `24,000`-byte per-file rule limit). |
| **Antigravity discovery structure check** | `.agents/skills/*/SKILL.md` + `AGENTS.md` | **PASS (structural)** | Matches `agy-customizations` (`docs/skills.md` & `docs/rules.md`) discovery paths. Note: Antigravity loads new workspace skills into the system skill list on the next prompt/new session start. |
| **Flutter project build/analyze/test** | Workspace root | **NOT RUN (N/A)** | No `pubspec.yaml` or Dart/Flutter source exists yet (per prompt: do not start implementing DuoLink features during this task). |

---

## 3. Candidate Sources Evaluated & Rejected (or Not Duplicated)

1. **`flutter/agent-plugins` (`BSD-3-Clause`) & `dart-lang/skills` (`BSD-3-Clause`):**
   - **Action:** Inspected, **not copied** into `.agents/skills/`.
   - **Reason:** Already installed globally in Antigravity (`flutter` plugin `v1.0.7`). Copying them would violate the no-duplicates rule. Where `flutter-apply-architecture-best-practices` recommends `ChangeNotifier` + `provider`/`get_it`, `duolink-flutter-architecture` reconciles this cleanly with DuoLink's Riverpod/ADR architecture while staying compatible if M0 chooses `ChangeNotifier`.
2. **`zakariaf/Flutter-Skills` (`MIT`) — rejected individual skills & scripts:**
   - **Excluded skills:** `ads-and-iap-monetization` (DuoLink is ad-free private ₹0 app), `value-objects-money-and-units` (finance/money math unneeded), `custom-canvas-and-gestures` (unneeded for MVP), `seeded-determinism-and-golden-vectors`, `i18n-rtl-l10n` (DuoLink MVP is single-language; official `flutter-setup-localization` covers l10n if needed later), and separate micro-skills (`naming-conventions`, `dartdoc-conventions`, `lint-and-style-config`, `run-codegen`, `run-migration`, `run-goldens-rebaseline`) avoided to prevent exceeding the 5–8 skill cap.
   - **Excluded scripts:** `scripts/*.sh` (bash linters) were intentionally not copied to adhere strictly to Markdown-only skills and Windows PowerShell compatibility.
3. **`ariaramin/flutter-skills` (`MIT`) — rejected individual skills:**
   - `flutter-design-system-from-design-md`: **Rejected** — forbids using Material `Scaffold`, `TextField`, `AppBar`, `Switch`, `SnackBar`, or `ListTile` as component bases, and mandates an interactive `lib/design_system/` vs package prompt. That conflicts with DuoLink's Material 3 `ThemeExtension` + `Duolink Build Prompt.md` §C specification.
   - `react-to-flutter`, `html-to-flutter`, `persian-number-utility`, `hydrated-bloc`, `flutter-get-it-injectable-dependency-injection`, `flutter-confetti-engineering`, `flutter-pro-image-editor-engineering`, `document-*`: **Rejected** — out of scope, competing DI/state (`Bloc`/`get_it`), or web-migration content.
   - `flutter-app-hardening-reverse-engineering`: **Rejected** — generic anti-tamper / RASP claims risk false security confidence; DuoLink focuses on server-authoritative RLS, secret isolation, and honest threat modeling.
4. **`anthropics/skills` (`Apache-2.0` on `frontend-design`) — rejected sibling skills:**
   - Repo root has no top-level `LICENSE` file; only per-skill `LICENSE.txt` files exist. `skills/frontend-design/LICENSE.txt` confirms `Apache-2.0` for `frontend-design`, so only non-web design principles from `frontend-design` were adapted (with `LICENSE-APACHE-2.0.txt` preserved). Web-specific skills (`web-artifacts-builder`, `webapp-testing`, `theme-factory`) were rejected.
5. **Additional GitHub search candidates:**
   - **Selected:** `supabase/agent-skills` (`MIT`, official Supabase repo, 3,198 stars) — fills a major gap in the initial 5 candidate repos around Postgres RLS performance (`(select auth.uid())`), `SECURITY DEFINER` safety, and Supabase security pitfalls.
   - **Rejected:** `Nice-Wolf-Studio/claude-code-supabase-skills`, `OpenSIN-Code/supabase-skill`, `oldirty/supabase-skill`, `m2015agg/supabase-skill`, `brunofp01/supabase-skill` (missing license field in search metadata, Next.js/OCI-specific, or low maintenance vs official `supabase/agent-skills`); `CiprianDaniel/webrtc-skill` (stale 2024, missing license); `hcabel/HugoMeet` (demo app, not an agent skill).

---

## 4. Known Limitations & Package Version Caveats

1. **No codebase / ADR yet:** Once M0 produces `docs/adr/0001-stack.md` and M1 initializes `pubspec.yaml` + `supabase/`, verify that `duolink-flutter-architecture` and `duolink-supabase-backend` match the locked packages (Riverpod vs `ChangeNotifier`, Drift, `supabase_flutter`, `flutter_webrtc`).
2. **Version-sensitive APIs:** `Duolink Build Prompt.md` cited `flutter_webrtc 1.6.3` and `libsignal 9.0.1` as of 2026-12-06; `ariaramin` baselines targeted `supabase_flutter 2.17.1`, `flutter_secure_storage 11.0.0`, and `permission_handler 12.0.3`. Every DuoLink skill explicitly instructs the agent to inspect `pubspec.lock` and current official docs before coding (notably `RTCRtpSender.setParameters` support for `scaleResolutionDownBy` / `maxBitrate` on specific Android devices and `flutter_webrtc` `Helper` audio routing methods).
3. **Unresolved license/compatibility issues:** None for the 7 installed skills. All adapted sources carry verified `MIT`, `Apache-2.0`, or `BSD-3-Clause` licenses with notices preserved.
