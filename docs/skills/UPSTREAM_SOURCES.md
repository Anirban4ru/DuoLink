# Upstream Sources & License Attribution

*Retrieved and verified on **2026-12-06**.*

All upstream repositories below were inspected read-only (repository metadata, licenses, directory trees, READMEs, and full `SKILL.md` / reference files). No upstream shell scripts or installers were executed, and `.agents/skills/` contains Markdown and license text only.

---

## 1. Upstream Sources Used or Evaluated

| Repository | URL | Author / Maintainer | License | Commit Inspected | Latest Commit Date | Role in DuoLink |
|---|---|---|---|---|---|---|
| `flutter/agent-plugins` | https://github.com/flutter/agent-plugins | The Flutter Authors | `BSD-3-Clause` | `ff6d472ee66dbed566c4500edee460c94fde0a02` | 2026-11-18 | Already installed globally in Antigravity (`flutter` plugin v1.0.7). Inspected to prevent duplication and reconcile architecture guidance (`flutter-apply-architecture-best-practices`). |
| `dart-lang/skills` | https://github.com/dart-lang/skills | The Dart Project Authors | `BSD-3-Clause` | `20cd17cd8ffb1e4502dbc9facd5bc91f5800aac4` | 2026-12-02 | Already bundled in installed `flutter` plugin (`dart-add-unit-test`, `dart-run-static-analysis`, `dart-resolve-package-conflicts`, etc.). Inspected `repo_tool/test/lint_skills_test.dart` for skill validation norms. |
| `zakariaf/Flutter-Skills` | https://github.com/zakariaf/Flutter-Skills | Zakaria Fatahi | `MIT` | `e073e5ea10c963d2c52ab1e423bd314c28a56154` | 2026-09-23 | Adapted core Flutter architecture, Riverpod 3.x, async safety, typed `Result`/`Failure`, Drift, design-system structure, UI states, a11y, performance, testing strategy, widget/a11y matrix, design review, and release hygiene. |
| `ariaramin/flutter-skills` | https://github.com/ariaramin/flutter-skills | ariaramin | `MIT` | `17d516b0c3a035a37f188f5abf79d0a477715110` | 2026-11-06 | Adapted FCM background/lifecycle rules, `permission_handler` discipline, UI frame-pipeline performance, Flutter Supabase client invariants, application security, `flutter_secure_storage` lifecycle, production log sanitization, risk-based test selection, and release verification. |
| `anthropics/skills` | https://github.com/anthropics/skills | Anthropic & Contributors | `Apache-2.0` (per `skills/frontend-design/LICENSE.txt`) | `c82f95bc9d46711013adb11f692bcd915f559ce0` | 2026-12-04 | Adapted non-web visual craft, anti-AI-template discipline, copywriting tone, and screenshot self-critique from `skills/frontend-design/SKILL.md`. Full license retained at `.agents/skills/duolink-ui-craft/LICENSE-APACHE-2.0.txt`. |
| `supabase/agent-skills` | https://github.com/supabase/agent-skills | Supabase | `MIT` | `c9be0e931b7930f7d02126d04774d904c381e7d7` | 2026-10-02 | **Added beyond candidate list** (3,198 stars, official Supabase repo). Adapted RLS `(select auth.uid())` caching, `SECURITY DEFINER` private-schema lockdown, least-privilege grants, `auth.role()` deprecation, `UPDATE` `WITH CHECK`, and schema/migration checklist. |

---

## 2. Exact Source Paths Adapted

- **`duolink-ui-craft`**
  - `anthropics/skills`: `skills/frontend-design/SKILL.md`, `skills/frontend-design/LICENSE.txt`
  - `zakariaf/Flutter-Skills`: `skills/design-system-structure/SKILL.md`, `skills/design-system-structure/references/token-tiers-and-themeextension.md`, `skills/design-system-structure/references/contrast-and-redundant-encoding.md`, `skills/ui-states-and-feedback/SKILL.md`, `skills/accessibility-as-code/SKILL.md`, `skills/design-review-workflow/SKILL.md`
- **`duolink-flutter-architecture`**
  - `zakariaf/Flutter-Skills`: `skills/flutter-architecture/SKILL.md`, `skills/state-management-riverpod/SKILL.md`, `skills/async-safety/SKILL.md`, `skills/error-handling-typed-results/SKILL.md`, `skills/persistence-drift/SKILL.md`, `skills/service-boundary-and-native/SKILL.md`
  - `flutter/agent-plugins`: `skills/flutter-apply-architecture-best-practices/SKILL.md` (reconciled)
- **`duolink-supabase-backend`**
  - `supabase/agent-skills`: `skills/supabase/SKILL.md`, `skills/supabase-postgres-best-practices/SKILL.md`, `skills/supabase-postgres-best-practices/references/security-rls-basics.md`, `skills/supabase-postgres-best-practices/references/security-rls-performance.md`, `skills/supabase-postgres-best-practices/references/security-privileges.md`
  - `ariaramin/flutter-skills`: `skills/flutter-supabase-engineering/SKILL.md`
- **`duolink-webrtc-calling`**
  - `ariaramin/flutter-skills`: `skills/flutter-firebase-messaging/SKILL.md`, `skills/flutter-permission-handler-engineering/SKILL.md`
  - Primary docs verified 2026-12-06: `flutter_webrtc`, Android 14+/15 foreground service & full-screen intent docs, Supabase Realtime private Broadcast docs (`realtime.messages`, `RealtimeChannelConfig`).
- **`duolink-performance-data-saver`**
  - `zakariaf/Flutter-Skills`: `skills/flutter-performance/SKILL.md`
  - `ariaramin/flutter-skills`: `skills/flutter-ui-performance-engineering/SKILL.md`
  - DuoLink spec: `Duolink Build Prompt.md` §B9 + verified `flutter_webrtc` `getStats`/`RTCRtpEncoding` docs.
- **`duolink-privacy-security`**
  - `ariaramin/flutter-skills`: `skills/flutter-application-security-engineering/SKILL.md`, `skills/flutter-secure-storage-security-engineering/SKILL.md`, `skills/flutter-production-logging/SKILL.md`
  - DuoLink spec: `Duolink Build Prompt.md` §B7–B8, M8.
- **`duolink-testing-release`**
  - `zakariaf/Flutter-Skills`: `skills/testing-strategy/SKILL.md`, `skills/widget-golden-and-a11y-testing/SKILL.md`, `skills/release-and-store-shipping/SKILL.md`
  - `ariaramin/flutter-skills`: `skills/test-before-deploy/SKILL.md`, `skills/flutter-production-build-release/SKILL.md`

---

## 3. Preserved License & Copyright Notices

### MIT License — `zakariaf/Flutter-Skills`

```text
MIT License

Copyright (c) 2026 Zakaria Fatahi

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### MIT License — `ariaramin/flutter-skills`

```text
MIT License

Copyright (c) 2026 ariaramin

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### MIT License — `supabase/agent-skills`

```text
MIT License

Copyright (c) 2026 Supabase

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### Apache License 2.0 — `anthropics/skills` (`skills/frontend-design`)

Licensed under the Apache License, Version 2.0. The full license text is included alongside the derived skill at [`.agents/skills/duolink-ui-craft/LICENSE-APACHE-2.0.txt`](../../.agents/skills/duolink-ui-craft/LICENSE-APACHE-2.0.txt), and modified files carry notices of adaptation.

### BSD-3-Clause — `flutter/agent-plugins` & `dart-lang/skills`

```text
Copyright 2026 The Flutter Authors. All rights reserved.
Copyright 2012, the Dart project authors.
```

Both official BSD-3-Clause repositories are already installed globally via the Antigravity `flutter` plugin (`v1.0.7`) and referenced rather than duplicated.
