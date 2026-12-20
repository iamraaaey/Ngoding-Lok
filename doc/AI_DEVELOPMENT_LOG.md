# AI Development & Usage Log — Ngoding Lok (FYP)

**Project:** Ngoding Lok (package / Android ID: `NgeCode-Juh` / `com.ngecodejuh.ngecode_juh`)  
**Author:** Raynold Anak Kabai (Bachelor of Software Engineering (Hons), UNIMAS)  
**Baseline Tag:** `v1.0-fyp-baseline` (`main` at commit `354063b`)  
**Last Updated:** 2026-12-20

---

## 1. Purpose of This Log

This log provides an auditable record for Final Year Project (FYP) evaluation covering two distinct uses of Artificial Intelligence in Ngoding Lok:

1. **Product-Level AI Integration (Runtime Feature):** How the application uses an LLM (**Google Gemini**) via a Firebase Cloud Function to generate Socratic coding hints.
2. **Engineering-Level AI Assistance (Development Workflow):** How AI coding assistants were used iteratively for planning, implementation, debugging, refactoring, testing, and repository organization—all grounded in verified Git history and session records.

---

## 2. Runtime AI Architecture (Socratic Hint Engine)

### 2.1 Current Implementation Summary

This is the state on `feat/fyp-hardening`. The live site has it after the next deployment.

| Component | Verified Implementation | Source File |
| --- | --- | --- |
| **LLM Model** | `gemini-3.5-flash-lite` via `@google/genai` (`^2.12.0`), changeable with `HINT_MODEL`. Before December 2026: `gemini-2.5-flash`, which Google has since retired | [functions/src/index.ts](../functions/src/index.ts) |
| **Secret Management** | Firebase Secret (`GEMINI_API_KEY`) via `defineSecret` | [functions/src/index.ts](../functions/src/index.ts) |
| **Endpoint & Region** | HTTPS Cloud Function v2 `generateSocraticHint` (`us-central1`) | [lib/core/config/backend_config.dart](../lib/core/config/backend_config.dart) |
| **Access Control** | Firebase ID token, browser access from the hosted app only, 20 hints per learner per hour, input length limits | [functions/src/index.ts](../functions/src/index.ts), [quota.ts](../functions/src/quota.ts) |
| **Scaffolding** | Three hint levels. Each request carries the failed runs and the earlier hints, and the next hint is more focused | [functions/src/hints.ts](../functions/src/hints.ts) |
| **Objective** | Looked up on the server by mission ID, so a request cannot replace it | [functions/src/hint_catalog.json](../functions/src/hint_catalog.json) |
| **Structured Output** | JSON schema enforcing `{ hintTitle, hintMessage }` | [functions/src/index.ts](../functions/src/index.ts) |
| **Client Fallback** | `HintService` degrades gracefully to each module's authored static hint on error/timeout | [lib/core/session/hint_service.dart](../lib/core/session/hint_service.dart) |
| **Covered Module Types** | All five, with separate language notes for the Java grid missions | [functions/src/hints.ts](../functions/src/hints.ts) |

### 2.2 Pedagogical & Safety Guardrails

- **Non-revealing Socratic Prompt:** `SYSTEM_PROMPT` instructs the model to identify the single main flaw in the learner's work and respond with 1–2 sentences as a guiding question or observation—never revealing corrected code or restating the objective verbatim.
- **Leak Check:** An answer with runnable code that the learner did not write is discarded, and Gemini is asked once more. The prompt marks the learner's work as data and tells the model to ignore instructions inside it.
- **Cybersecurity Guardrail:** `LANGUAGE_NOTES['cybersecurity_room']` explicitly restricts guidance to defensive, simulation-specific hints and prohibits real-world exploitation steps, malicious payloads, or credential-harvesting instructions.
- **No-Deadlock Fallback:** If the user is offline, unauthenticated, or the Cloud Function returns a non-2xx response or malformed JSON, the client displays the static hint authored inside [curriculum.dart](../lib/core/curriculum/curriculum.dart).

---

## 3. Chronological AI-Assisted Development Log

The entries below trace key milestones directly observed in the repository's Git commit history (`git log`) and documented collaboration records.

### Phase 1 — Core Prototype & Three-Module Engine (`2026-07-01` – `2026-07-05`)

| Date | Key Commits | Scope & Engineering Changes | Verification / Notes |
| --- | --- | --- | --- |
| 2026-07-01 | `dbbee91`, `53d6d69`, `ec8cf06`, `fb16128` | Initialized Flutter project, lexer/parser pipeline (`logicGrid`, `sqlTerminal`, `rocketFlight`), `UserSession`, and initial Anthropic-based `generateSocraticHint` prototype. | Pure-function interpreter tests in `test/`. |
| 2026-07-02 – 2026-07-05 | `8228789`, `78ab528`, `87f54b0`, `932b656` | Added Google sign-in, sign-up consent flow, password recovery, Home Hub, League Map, profile/settings, and 10 additional missions. | Verified UI navigation flows. |

### Phase 2 — Rebrand, Multi-Track Expansion & Terminal-Noir UI (`2026-07-14` – `2026-07-17`)

| Date | Key Commits | Scope & Engineering Changes | Verification / Notes |
| --- | --- | --- | --- |
| 2026-07-14 – 2026-07-15 | `c3088f5`, `4b42790`, `77fa353`, `63d922d`, `82c5f56` | Rebranded user-facing app to **Ngoding Lok!**; added Java track modules, landing page architecture, and dashboard hub. | Track structure defined in [language_track.dart](../lib/core/curriculum/language_track.dart). |
| 2026-07-16 | `8099642`, `a61537d`, `45a1614`, `c2c08c9` | Added **Cybersecurity Track** (5 safe simulated rooms) and **Arduino Lab** (`arduino-wokwi-starter` ESP32 Wokwi embed), plus terminal-noir design alignment. | Expanded platform to **5 tracks / 22 missions / 5 engines**. |
| 2026-07-17 | `e342e88`, `f056df3`, `48c5493`, `eba9490` | Added responsive breakpoints, AdMob/AdSense rewarded ad integration, Firebase Hosting config, privacy page, and fixed web startup blank screen. | Web build verified for Firebase Hosting (`ngoding-lok.web.app`). |

### Phase 3 — Production Firebase, Social/Certificates, Build Week AI Collab & Gemini Migration (`2026-07-18` – `2026-07-20`)

| Date | Key Commits | Scope & Engineering Changes | AI Tools & Verification |
| --- | --- | --- | --- |
| 2026-07-18 | `6f449e6`, `c09fe8e`, `96d439e`, `b6b235b`, `13354e8`, `3dea9cd`, `13060e9`, `6a2f00c`, `e7fbe7a`, `690471c` | Implemented Firebase Email Auth, SMS MFA, Firebase ID token verification on `generateSocraticHint`, Firestore `UserRepository` sync, live Code Golf board, Friends/referrals, and PDF certificates. | Authenticated hint endpoint + Firestore security rules (`firestore.rules`). |
| 2026-07-19 | `533e909`, `896dbe7`, `ab209f1`, `3b3bfef`, `65398ce`, `e620ffd`, `2ad19b6`, `177001c` | **Build Week AI Collaboration (Codex + GPT-5.6):** Diagnosed and fixed reciprocal referral link writes, web PDF download path, and responsive credential layouts; **migrated Socratic hints from Anthropic Claude to Gemini 2.5 Flash** (`e620ffd`) and enabled AI hints across **all 5 module types** (`177001c`); added draft enhanced auth/analytics screens (`2ad19b6`). | Primary Codex Session ID: `019f7881-913b-7b91-9e51-266f05217d73` (Supporting IDs listed in [README.md](../README.md#required-evidence-for-the-submission)). |
| 2026-07-20 | `2ec5dbc`, `354063b` | Built Android release APK (`app-release.apk`) and documented APK download link in README. | Established baseline snapshot (`354063b`). |

### Phase 4 — FYP Git Branching Workflow & Documentation Audit (`2026-12-09`)

| Date | Branch / Tag | AI Assistance & Action Taken | Verification |
| --- | --- | --- | --- |
| 2026-12-09 | Tag `v1.0-fyp-baseline`, branches `feat/*`, `chore/repo-cleanup` | Audited repository structure, uncommitted workspace changes, and stale docs. Preserved local WIP edits (`google_fonts`, `analysis_options.yaml`, `lib/app_theme.dart`) on `feat/enhanced-ui-analytics`, restored `main` cleanly (`app-release.apk`), created domain feature branches from `main`, and generated this AI log + FYP documentation update guide on `chore/repo-cleanup`. | Verified clean `main` working tree, branch topology, `flutter analyze` (`No issues found`), and `flutter test --no-pub` (`79` tests passed). |

### Phase 5 — Security, Analytics & Curriculum (`2026-12-19` – `2026-12-20`)

Done on `feat/fyp-hardening` with **Claude Code (Claude Opus 5.5)**, starting from a written review of the project. The developer gave the review and decides what is merged and deployed.

| Area | Change |
| --- | --- |
| Security rules | Rewrote `firestore.rules`: private profiles, checked progress steps, certificates that never change. Added rules tests. |
| Hint function | Three hint levels, server-side objectives, hourly quota, origin limit, leak check, new model, Node.js 22. Added tests. |
| Curriculum | Three new Java missions with a small Java interpreter, and two new Arduino labs: 27 missions in total. |
| Analytics | Runs, hints and active time per mission. Completion, retries, time to solve and a hint comparison in the report and its PDF. |
| Bugs found on the way | One level reusing the state of the one before, cybersecurity rooms that could not be finished after a restart, SQL tasks that did not fit their story, Streak Freezes without a cost, repeatable referral XP, a leaderboard that could not be opened. |
| Cleanup | Removed unused screens, scripts and the tracked APK. Moved old notes to `doc/archive`. Rewrote the documents, and extended CI. |

Verification: `flutter analyze` without findings, 151 app tests, 27 Cloud Function tests and a release web build. The app was also walked through in a browser against the local sign-in emulator. The tests of the security rules run in CI, on the Firestore emulator.

---

## 4. Branch Topology Created for Safe FYP Maintenance

To avoid breaking the working application on `main` while editing individual modules:

| Branch / Tag | Purpose | Current Base / Status |
| --- | --- | --- |
| `main` (`v1.0-fyp-baseline`) | Locked stable demo / CI-checked / Firebase Hosting branch | Clean at `354063b` |
| `feat/ai-hints` | Socratic Hint Engine (`HintService`, Cloud Functions, Gemini prompts) | Renamed from `ai_features` (`354063b`) |
| `feat/learning-modules` | Python, SQL, Java, Cybersecurity & Arduino/Wokwi missions | Branched from `main` (`354063b`) |
| `feat/social-certificates` | Code Golf, Friends, Referral reconciliation, PDF Certificates | Branched from `main` (`354063b`) |
| `feat/enhanced-ui-analytics` | Theme/typography (`google_fonts`), enhanced auth & analytics UI | `354063b` + WIP commit `2015cf9` |
| `chore/repo-cleanup` | Documentation sync, AI log, root cleanup, draft-screen triage | Merged into `main` (`e27a620`) |
| `feat/fyp-hardening` | Phase 5: security rules, hint function, analytics, new missions, cleanup | Branched from `main` (`869a40f`) |

### Recommended Daily Git Commands

```bash
# 1. Switch to the feature branch you want to edit (never edit directly on main)
git checkout feat/ai-hints

# 2. Work, test, and commit on that branch
flutter analyze
flutter test
git add -A
git commit -m "feat(hints): describe your change"

# 3. Only merge into main after checks pass
git checkout main
git merge --no-ff feat/ai-hints
```

---

## 5. Human-in-the-Loop & Academic Integrity Summary

For FYP thesis/viva defense, all AI-assisted contributions were scoped under developer direction and verified through deterministic engineering checks:

- **Architectural Ownership:** Domain separation (`core/curriculum`, `core/interpreter`, `core/cybersecurity`, `core/session`, `core/social`, `data`, `presentation`) and the `RootOrchestrator` state machine were defined and maintained across iterations.
- **Verification Gate:** Every code change is validated against Dart static analysis (`flutter analyze`), unit/widget tests in `test/`, and release web builds (`flutter build web --release`) via [.github/workflows/web-deploy.yml](../.github/workflows/web-deploy.yml).
- **Documentation Auditability:** Where prior docs lagged behind code changes (e.g., the AI provider, the number of missions, deleted `DEPLOY.md` links), discrepancies are explicitly logged in [FYP_DOCUMENTATION_UPDATE_GUIDE.md](FYP_DOCUMENTATION_UPDATE_GUIDE.md).
