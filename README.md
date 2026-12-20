<p align="center">
  <img src="doc/assets/banner.svg" alt="Ngoding Lok — write, run, learn" width="100%">
</p>

<p align="center">
  <a href="https://ngoding-lok.web.app">
    <img src="https://img.shields.io/badge/Live%20demo-ngoding--lok.web.app-FF5C01?logo=googlechrome&amp;logoColor=white" alt="Live demo">
  </a>
  <a href="https://github.com/iamraaaey/Ngoding-Lok/actions/workflows/web-deploy.yml">
    <img src="https://github.com/iamraaaey/Ngoding-Lok/actions/workflows/web-deploy.yml/badge.svg" alt="CI status">
  </a>
  <a href="https://flutter.dev">
    <img src="https://img.shields.io/badge/Flutter-Dart%203.10%2B-02569B?logo=flutter&amp;logoColor=white" alt="Flutter and Dart">
  </a>
  <a href="https://firebase.google.com/docs/auth">
    <img src="https://img.shields.io/badge/Auth-Firebase-FFCA28?logo=firebase&amp;logoColor=black" alt="Firebase Authentication">
  </a>
  <a href="https://ai.google.dev">
    <img src="https://img.shields.io/badge/Hints-Google%20Gemini-4285F4?logo=googlegemini&amp;logoColor=white" alt="Hints by Google Gemini">
  </a>
  <a href="#build-week-codex-and-gpt-56-collaboration">
    <img src="https://img.shields.io/badge/Built%20with-Codex%20%2B%20GPT--5.6-111827?logo=openai&amp;logoColor=white" alt="Built with Codex and GPT-5.6">
  </a>
</p>

<p align="center">
  <strong>▶ Live web build:</strong> <a href="https://ngoding-lok.web.app">ngoding-lok.web.app</a>
  &nbsp;·&nbsp; <a href="https://ngoding-lok.web.app/privacy">Privacy policy</a>
</p>

<p align="center">
  <strong>Android:</strong> <a href="https://github.com/iamraaaey/Ngoding-Lok/releases">Download the APK from Releases</a>
</p>

<p align="center">
  <strong>A responsive, gamified learning arena for coding fundamentals and safe cybersecurity practice.</strong><br>
  Write code, inspect the outcome, earn XP, and get an optional nudge when you are stuck.
</p>

<p align="center">
  <a href="DOCUMENTATION.md">📚 Full Documentation</a> ·
  <a href="doc/architecture_spec.md">🧱 Architecture</a> ·
  <a href="SETUP_AND_DEPLOYMENT.md">🚀 Setup & Deploy</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#curriculum">Curriculum</a> ·
  <a href="#build-week-codex-and-gpt-56-collaboration">Codex + GPT-5.6 use</a>
</p>

> **Naming note:** the user-facing application, the GitHub repository, and the Firebase project are branded **Ngoding Lok**. The Dart package and the Android application ID retain the original **NgeCode-Juh** / `com.ngecodejuh.ngecode_juh` identifiers.

---

<table>
  <tr>
    <td align="center"><strong>27</strong><br><sub>playable missions</sub></td>
    <td align="center"><strong>5</strong><br><sub>learning tracks</sub></td>
    <td align="center"><strong>5</strong><br><sub>interactive engines</sub></td>
    <td align="center"><strong>3</strong><br><sub>supported targets</sub></td>
  </tr>
</table>

## What is Ngoding Lok?

Ngoding Lok is a Flutter Final Year Project that turns beginner-friendly coding exercises into a progression-driven learning experience. It combines a responsive terminal-noir interface with editable code, visual or textual feedback, XP-based progression, achievements, and optional Socratic hints that get more focused step by step.

The app currently targets **web, Android, and Windows**. Its learning paths are grouped into Python, SQL, Java, cybersecurity, and Arduino tracks on the League Map.

## AI-assisted build highlight

This submission explicitly used **Codex** and **GPT-5.6** as a build partner for product planning, code changes, debugging, responsive UI review, Firebase/social-flow fixes, and release checks. The detailed evidence trail, session IDs, and model-history note are collected in [Build Week: Codex and GPT-5.6 collaboration](#build-week-codex-and-gpt-56-collaboration).

## What you can do

| Area | What it offers |
| --- | --- |
| **Learn by doing** | A code editor, live console feedback and deterministic engines for grids, SQL, rockets, security rooms and Arduino labs. |
| **Get unstuck** | Up to three hints per visit, from a broad nudge to a focused clue. None of them gives the solution away. |
| **See your progress** | XP, stars, leagues, streaks, 21 achievements, and a performance report with completion rate, retries, time to solve and solves with and without hints. |
| **Compare and share** | A global leaderboard, Code Golf boards, friends, invite links, and certificates that anyone can verify. |
| **Continue anywhere** | Sign in with Google, GitHub or email. Progress is saved in Cloud Firestore and cached on the device. |
| **Use any screen** | Dark and light themes, from phones to wide desktops. |

## Curriculum

| Track | Missions | What learners do |
| --- | ---: | --- |
| **Python Track** | 9 | Steer a robot across grids with sequential commands, and launch rockets in the right order. |
| **SQL Track** | 5 | Query case files with filtering, sorting and counting. |
| **Java Track** | 5 | Method calls, then `for` loops, `while` loops and `if`/`else` on grids with walls. |
| **Cybersecurity Track** | 5 | Investigate fictional rooms: a web server, a login page, phishing, a suspicious laptop and public WiFi. |
| **Arduino Lab** | 3 | Run sketches in the Wokwi simulator: a web request, blink timing and integer overflow. |

The security rooms are closed simulations. Commands return text written by the
author. Nothing runs a program, opens a connection or touches a real system.

## How a mission works

```mermaid
flowchart LR
    A[Choose a track] --> B[Write code or explore a room]
    B --> C[Run it in the app]
    C --> D{Solved?}
    D -->|No| E[Read the feedback]
    E --> B
    D -->|Yes| F[Earn XP, open the next mission]
    B -. stuck .-> G[Hint 1: broad nudge]
    G -. still stuck .-> H[Hint 2: where to look]
    H -. still stuck .-> I[Hint 3: what kind of change]
```

## Socratic hints

A signed-in learner asks for a hint, and a Firebase Cloud Function asks Google
**Gemini** to write one. The app sends only the mission ID, the current work, the
number of failed runs and the earlier hints. The function looks up the objective
itself, allows 20 hints per learner per hour, and throws away answers that contain
the solution.

```mermaid
flowchart LR
    A[Learner's work] --> B[Rewarded ad, if one is available]
    B --> C[Cloud Function: sign-in, quota, objective]
    C --> D[Gemini]
    D --> E[Check for leaked solutions]
    E --> F[Hint]
    C -. any failure .-> G[Hint that ships with the lesson]
    D -. any failure .-> G
```

A missing ad, a missing connection or a missing backend never leaves a learner
without a hint. See [functions/README.md](functions/README.md) for the API.

## Architecture

```mermaid
flowchart LR
    subgraph App[Flutter app]
        O[RootOrchestrator] --> L[LevelScreen and five games]
        L --> I[Interpreters in plain Dart]
        O --> R[UserRepository]
    end
    R --> F[(Cloud Firestore and its security rules)]
    O --> A[Firebase Authentication]
    L --> H[generateSocraticHint]
    H --> G[Google Gemini]
```

| Layer | Technology |
| --- | --- |
| Client | Flutter and Dart (`^3.10.4`) for web, Android and Windows |
| Accounts and data | Firebase Authentication (Google, GitHub, email, SMS as a second factor), Cloud Firestore |
| Hints | Cloud Functions v2, TypeScript, Google GenAI SDK |
| Exports | `pdf`, `printing` |
| Checks | `flutter_test`, `flutter_lints`, Node's test runner, the Firestore emulator, GitHub Actions |

[doc/architecture_spec.md](doc/architecture_spec.md) explains the layers, the data
model and what the security rules can and cannot guarantee.

## Project layout

```text
Ngoding-Lok/
├── .github/workflows/web-deploy.yml    Checks, web build, optional deployment
├── assets/rooms/                       Scripted cybersecurity rooms
├── doc/                                Architecture, AI log, guides, archive
├── firestore.rules                     Who may read and write what
├── functions/                          The hint function, its tests, a data migration
├── lib/
│   ├── main.dart                       Firebase start-up and app root
│   ├── core/
│   │   ├── ads/                        AdMob and AdSense rewarded ads
│   │   ├── curriculum/                 Missions and their configurations
│   │   ├── cybersecurity/              Room model
│   │   ├── interpreter/                Grid, Java, SQL and rocket engines
│   │   ├── session/                    Learner state, hints, statistics, sign-in
│   │   └── social/                     Achievements, certificates, reports
│   ├── data/                           Firestore repository
│   └── presentation/                   Screens, themes, widgets
├── test/                               App tests, and test/rules for the security rules
└── tool/                               Generates the copies of the curriculum
```

## Documentation

- [DOCUMENTATION.md](DOCUMENTATION.md): every feature and how it works
- [doc/architecture_spec.md](doc/architecture_spec.md): structure, data model, security
- [SETUP_AND_DEPLOYMENT.md](SETUP_AND_DEPLOYMENT.md): Firebase, ads, releases, automatic deployment
- [functions/README.md](functions/README.md): the hint function
- [doc/AI_DEVELOPMENT_LOG.md](doc/AI_DEVELOPMENT_LOG.md): how AI was used, in the app and to build it
- [doc/FYP_DOCUMENTATION_UPDATE_GUIDE.md](doc/FYP_DOCUMENTATION_UPDATE_GUIDE.md): what the thesis and slides must match

---

## Quick start

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (CI uses
3.47.7) and Chrome, Windows desktop tools or an Android device.

```bash
flutter pub get
flutter run -d chrome --web-port=5000
```

Use port 5000, because Google sign-in only accepts that address on your computer.
`flutter run -d windows` and `flutter run -d android` work too.

Playing needs an account, and this command uses the live project. To try things
without touching it, use the [Firebase emulators](functions/README.md#run-it-on-your-computer).

### Checks

```bash
flutter analyze
flutter test
```

The Cloud Function and the security rules have their own tests. Run `npm test` in
`functions/` and in the root folder.

GitHub Actions runs all of this for every pull request and every push to `main`,
and builds the web app. It can also
[publish the site](SETUP_AND_DEPLOYMENT.md#automatic-deployment) once you switch
that on.

## Build Week: Codex and GPT-5.6 collaboration

Ngoding Lok was built iteratively with **Codex** and **GPT-5.6** during the Build Week submission period. The AI collaboration was used as a hands-on engineering loop: inspect the current app, choose a scoped improvement, implement it in the Flutter/Firebase codebase, run targeted validation, then review the result against the live product and judging requirements.

### What Codex and GPT-5.6 contributed

- **Planning and product focus:** Codex helped inspect the existing app, README, documentation, UI references, and Build Week requirements, then shaped the work into judge-visible improvements rather than loose polish.
- **Implementation:** GPT-5.6/Codex were used to modify the Flutter and Firebase code paths for Friends/referrals, Certificates, profile achievements, responsive screens, and public credential export.
- **Debugging:** The AI-assisted workflow diagnosed the one-sided referral issue and guided a Firestore transaction/reconciliation fix that links both accounts consistently while preserving existing friend IDs.
- **UX refinement:** Codex reviewed the terminal-noir interface across desktop and mobile widths, improving scanability and layout behavior for social and credential flows.
- **Validation:** The collaboration included Flutter analysis, targeted tests, release web-build checks, and final README/submission evidence review.

### Required evidence for the submission

The primary Codex build thread must be cited in Devpost’s `/feedback` field. Add the real value below before submitting; do not leave a placeholder:

```text
Primary /feedback Session ID: 019f7881-913b-7b91-9e51-266f05217d73

Supporting Build Week Session IDs:
- 019f7861-b7f0-7d81-93bc-e4f731b26b38
- 019f781c-91b0-7e51-9dfa-2f32d39bd0ba
- 019f7593-8912-7c13-b29a-16db92b48544
- 019f6981-51f4-7e20-8c7a-e92eb24167f0
- 019f742f-aeb9-73e3-a62f-19a43831feb4
```

The Devpost submission should also include the exact GPT-5.6 model-history evidence from that thread and describe which decisions or changes it supported. This README documents the contribution areas; the session ID and model-history details are the source-of-truth evidence.

## Build Week judge access

### Public project links

- Live demo: [https://ngoding-lok.web.app](https://ngoding-lok.web.app)
- Canonical repository: [https://github.com/iamraaaey/Ngoding-Lok](https://github.com/iamraaaey/Ngoding-Lok)

The repository is public, so judges need no invitation.

### Judge test path

1. Open the live demo and select a learning track.
2. Complete a short interactive mission and confirm that feedback, XP and completion state respond.
3. Open Profile and check the responsive achievements layout at desktop and mobile widths.
4. Open Friends. For referral testing, use two non-personal test accounts and confirm that a successful referral appears in both users’ crews after refresh.
5. Open an earned Certificate, verify the public credential details, and use the PDF download action.

The product is free to access. If Firebase authentication is required for a flow, use a dedicated non-personal judge/test account rather than sharing a private personal account or password in the public repository.

## Known limits

- Puzzles are checked in the app. The security rules keep progress within each
  mission's limits, but a modified client can still claim a mission without
  solving it.
- The SQL missions look for the required clauses. They do not run the query.
- Hints written by Gemini need the deployed Cloud Function and a Firebase project
  on the Blaze plan. Without them, learners get the hint that ships with the lesson.
- The Arduino labs need the Wokwi website. On Android and Windows they open in the
  browser.

## Roadmap

- Evaluate with learners: compare retries and time with and without hints.
- Check solutions on a server before they count for Code Golf.
- Finish the approval of the ad accounts, so that live rewarded ads can be shown.
- Test email, SMS and provider sign-in on every supported platform.
- Add more missions, and test the app with screen readers.

## Project context

Ngoding Lok / NgeCode-Juh is a **Final Year Project** by **Raynold Anak Kabai** for the Bachelor of Software Engineering (Hons) programme at Universiti Malaysia Sarawak (UNIMAS). The project explores whether a lightweight, gamified, multi-paradigm learning platform with Socratic AI hints can improve learner engagement and problem-solving persistence.

## License

This project is currently unlicensed and is not intended for redistribution (`publish_to: none`). Please contact the author regarding reuse.
