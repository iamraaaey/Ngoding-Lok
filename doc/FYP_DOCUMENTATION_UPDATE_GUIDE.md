# FYP Documentation Update Guide & Action Checklist

**Repository:** Ngoding Lok  
**Prepared:** 2026-12-09 (on branch `chore/repo-cleanup`, branched from `main` / `v1.0-fyp-baseline`)

---

## 1. Summary of What Was Updated vs. What You Need to Update

On `chore/repo-cleanup`, the repository's **operational docs** ([README.md](../README.md), [DOCUMENTATION.md](../DOCUMENTATION.md), [SETUP_AND_DEPLOYMENT.md](../SETUP_AND_DEPLOYMENT.md), and [functions/README.md](../functions/README.md)) have been updated to match the actual codebase, and [AI_DEVELOPMENT_LOG.md](AI_DEVELOPMENT_LOG.md) has been added.

However, your **academic FYP documents** (Proposal, Final Report / Thesis Chapters, Viva Slides) and a few **pending code/repo cleanups** still require your decision and update before final submission.

---

## 2. Critical Discrepancies Found Between Docs & Actual Code

Use this table when updating your **FYP Report (Chapters 1, 3, 4, and 5)** and viva slides so your claims match the actual source code:

| Topic | Old / Outdated Claim in Docs | Actual Verified Codebase State | Where to Update |
| --- | --- | --- | --- |
| **LLM Provider** | "Claude Haiku", "Anthropic SDK", `ANTHROPIC_API_KEY`, or "GPT-powered hints" / `LLM_API_KEY` | **Google Gemini 2.5 Flash** (`@google/genai`, `gemini-2.5-flash`, `GEMINI_API_KEY`) migrated in commit `e620ffd` | FYP Report (Methodology, Implementation, Architecture diagrams), viva slides |
| **Mission & Track Count** | "3 modules" (`fyp_proposal.md`, `architecture_spec.md`) or "21 missions / 4 tracks / 4 engines" (`README.md`) | **22 playable missions** across **5 tracks** (`Python`: 9, `SQL`: 5, `Java`: 2, `Cybersecurity`: 5, `Arduino Lab`: 1) and **5 engine types** (`ModuleType`) | FYP Report (Scope, System Features, Evaluation), [doc/architecture_spec.md](architecture_spec.md) |
| **Hint Coverage** | "Only 3 core code-game engines" | All **5 module types** supported (`logic_grid`, `sql_terminal`, `rocket_flight`, `cybersecurity_room`, `arduino_simulator`) as of commit `177001c` | FYP Report (Socratic Hint Engine chapter) |
| **Authentication & Persistence** | "Mock auth / local `SharedPreferences` only / out of scope" (`fyp_proposal.md`, old `README.md` table) | Real **Firebase Auth** (Google, GitHub, Email/Password, verification, SMS MFA) + **Cloud Firestore** (`users`, `referralCodes`, `referralRedemptions`, `certificates`, `codeGolfEntries`) + local cache fallback | FYP Report (Scope evolution / Achieved vs. Proposed, Database Design) |
| **Rewarded Ads** | "Simulated placeholders" (`fyp_proposal.md`) | Real **AdMob** (mobile) and **AdSense H5 Games** (`web/index.html`) integration; debug/test bypass flags exist for local testing | FYP Report (Integration & Limitations) |
| **Broken Doc Links** | `README.md` pointed to deleted `DEPLOY.md` | Replaced with `SETUP_AND_DEPLOYMENT.md` & `DEPLOYMENT_CHECKLIST.md` on `chore/repo-cleanup` | Keep repo links pointing to active files |

> [!NOTE]
> [doc/fyp_proposal.md](fyp_proposal.md) was intentionally **left unchanged** because it represents your original approved FYP proposal. In your Final FYP Report, explain the upgrades (Gemini 2.5 Flash, Firebase/Firestore, Cybersecurity & Arduino tracks) as **scope enhancements beyond the baseline proposal**.

---

## 3. Recommended Updates Before FYP Submission

### A. Academic / Report Updates (For Your Thesis & Viva)
1. **Update Architecture & Sequence Diagrams**
   - Update [doc/architecture_spec.md](architecture_spec.md) (currently still describes the early 3-module `NgeCode Juh!` prototype with `arena_view.dart`) or draw updated UML / Flowchart diagrams for your thesis showing:
     - `RootOrchestrator` + `AppRoute` (15 routes)
     - 5 game engines (`GridGameScreen`, `SqlGameScreen`, `RocketGameScreen`, `CybersecurityRoomScreen`, `ArduinoSimulatorScreen`)
     - Firebase Auth → Cloud Function (`generateSocraticHint`) → Gemini 2.5 Flash → Static Fallback
     - `UserRepository` → Cloud Firestore (`users`, `codeGolfEntries`, `certificates`, referrals)
2. **Include AI Usage Transparency Statement**
   - Cite [AI_DEVELOPMENT_LOG.md](AI_DEVELOPMENT_LOG.md) in your methodology/appendix to demonstrate structured human-in-the-loop engineering, verification via `flutter analyze` and `flutter test`, and clear separation between AI-assisted coding and the system's own Socratic Hint Engine.
3. **Update Evaluation & Screenshots**
   - Capture fresh screenshots from the current build (`ngoding-lok.web.app` or local `flutter run`) covering all 5 tracks, Code Golf, Friends/Referrals, PDF Certificates, and Socratic Hints.

### B. Technical / Repository Cleanup Checklist (On Branches)

1. **Decide on Unwired Draft Screens (on `feat/enhanced-ui-analytics` or `chore/repo-cleanup`)**
   - Four screens currently exist in `lib/presentation/screens/` with **no references** in `RootOrchestrator` or `test/`:
     - [enhanced_auth_screen.dart](../lib/presentation/screens/enhanced_auth_screen.dart)
     - [performance_report_enhanced.dart](../lib/presentation/screens/performance_report_enhanced.dart)
     - [performance_report_enhanced_v2.dart](../lib/presentation/screens/performance_report_enhanced_v2.dart)
     - [user_analytics_dashboard.dart](../lib/presentation/screens/user_analytics_dashboard.dart)
   - **Action:** Either wire the ones you want on `feat/enhanced-ui-analytics` (alongside the `google_fonts` WIP commit already saved there) or archive/delete unused duplicates before final FYP submission so examiners don't ask about dead code.
2. **Tidy Root Markdown Clutter (on `chore/repo-cleanup`)**
   - Commit `2ad19b6` added 15+ standalone `.md` guides in the repository root (`AUTH_BEFORE_AFTER.md`, `DEBUG_AND_FIX.md`, `DESIGN_REFERENCE.md`, `IMPROVEMENTS_*.md`, etc.).
   - **Action:** Move supplementary guides into `doc/guides/` (keep `README.md`, `DOCUMENTATION.md`, and `SETUP_AND_DEPLOYMENT.md` at root) once you finish reviewing them.
3. **Review AdSense / Debug Modes Before Final Demo**
   - Check `web/index.html` (`__NGECODE_ADSENSE_TEST_MODE__`) and [root_orchestrator.dart](../lib/presentation/screens/root_orchestrator.dart#L421-L437) so hint behavior during live FYP demo is predictable (e.g., whether ad-fill fallback/debug auto-grant is intentional for demo environments).
4. **Ignore `.vscode/` Locally or in `.gitignore`**
   - `.vscode/settings.json` contains a machine-specific Windows CMake path (`C:/Users/RAEY/Desktop/...`). Keep it untracked or uncomment `.vscode/` in [.gitignore](../.gitignore#L27) so it is never accidentally committed.

---

## 4. How to Merge These Doc Updates Into `main`

Right now, `main` is untouched at `v1.0-fyp-baseline` (`354063b`) and these documentation updates live safely on `chore/repo-cleanup`. Once you have reviewed them:

```bash
git checkout main
git merge --no-ff chore/repo-cleanup
git push origin main
```

When merging, GitHub Actions ([.github/workflows/web-deploy.yml](../.github/workflows/web-deploy.yml)) will automatically validate `flutter analyze`, `flutter test`, and `flutter build web --release`.
