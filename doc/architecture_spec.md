# Ngoding Lok: architecture

Ngoding Lok is a Flutter app for the web, Android and Windows. Puzzles run
entirely inside the app. Firebase holds accounts and progress, and one Cloud
Function writes the Socratic hints.

This document describes the code as of December 2026. The first version, with
three modules and no backend, is in the Git history and in the
[proposal](fyp_proposal.md).

## Overview

```mermaid
flowchart TB
    subgraph App["Flutter app"]
        RO[RootOrchestrator<br>route, session, saving]
        LS[LevelScreen<br>one visit to a mission]
        G1[Grid]
        G2[SQL]
        G3[Rocket]
        G4[Cyber room]
        G5[Arduino lab]
        EN[Interpreters and checkers<br>plain Dart, no widgets]
        UR[UserRepository]
        HS[HintService]
        CA[(Local cache)]
    end
    subgraph Firebase
        AU[Authentication]
        FS[(Cloud Firestore<br>guarded by firestore.rules)]
        CF[generateSocraticHint]
    end
    GM[Google Gemini]
    RO --> LS
    LS --> G1 & G2 & G3 & G4 & G5
    G1 & G2 & G3 --> EN
    RO --> UR --> FS
    RO --> CA
    RO --> AU
    LS --> HS --> CF
    CF -- checks the ID token --> AU
    CF -- counts the quota --> FS
    CF --> GM
```

## Layers

| Folder | Responsibility | Depends on Flutter widgets |
| --- | --- | --- |
| `lib/core/curriculum` | The 27 missions, as typed constants | No |
| `lib/core/interpreter` | Runs learner code and checks SQL answers | No |
| `lib/core/cybersecurity` | Reads the scripted rooms from JSON | No |
| `lib/core/session` | Learner state, hints, statistics, sign-in | No |
| `lib/core/social` | Achievements, certificates, PDF reports | No |
| `lib/core/ads` | AdMob and AdSense rewarded ads | No |
| `lib/data` | Firestore reads and writes | No |
| `lib/presentation` | Screens, widgets, themes | Yes |

## Navigation and state

`RootOrchestrator` owns the signed-in learner and the current screen, one of the
15 values of `AppRoute`. Screens get data and callbacks from it. No
state-management package is used.

`UserSession` is immutable. Its rules are plain functions: `withCompletion` adds
a solved mission and its XP, `withActivity` moves the streak, and
`withUnsyncedProgress` adds what a device has not saved yet. The repository and
the offline path use the same functions, so both give the same result.

## A mission from start to finish

`LevelScreen` picks one of five game screens by `ModuleType`. Every visit has one
`LevelSession`, which holds the clock, the failed runs and the hints. The games do
not know about ads, quotas or Firestore.

```mermaid
sequenceDiagram
    actor L as Learner
    participant G as Game screen
    participant S as LevelSession
    participant O as RootOrchestrator
    participant R as UserRepository
    participant F as Firestore
    L->>G: Run
    G->>S: recordFailedRun()
    L->>G: Run again, solved
    G->>S: markSolved()
    G->>O: lines, time, source, activity
    O->>O: work out the score
    O->>R: recordModuleCompletion()
    R->>F: transaction on users/{uid}
    F-->>F: firestore.rules checks that the step adds up
    O->>R: submitCodeGolfEntry() for code missions
```

If saving fails, the progress stays in the local cache, and the next sign-in
saves it.

### Interpreters

Each interpreter is a pure function from the learner's text to a result. The grid
and rocket games get a list of steps and play it back as an animation. Wrong input
becomes a message in the console and never an exception.

| Engine | Files | How it works |
| --- | --- | --- |
| Python and Java grids | `lexer.dart`, `parser.dart` | One command per line. `#` and `//` start a comment |
| Java loops and conditions | `java_interpreter.dart` | A small Java subset: variables, `for`, `while`, `if`/`else`, moves and sensors. Endless loops are stopped |
| SQL | `sql_checker.dart` | Looks for the clauses that the mission asks for. It is not a database, so the result rows are written by the author |
| Rocket | `rocket_lexer.dart`, `rocket_parser.dart` | Enforces the launch order |

The cybersecurity rooms only return text written in `assets/rooms/*.json`. They
never run a command or open a connection. The Arduino labs run in the
[Wokwi](https://wokwi.com) simulator, where the app cannot see the sketch, so
learners answer checkpoint questions about what they observed.

## Socratic hints

```mermaid
sequenceDiagram
    actor L as Learner
    participant S as LevelSession
    participant A as Rewarded ad
    participant C as generateSocraticHint
    participant G as Gemini
    L->>S: Get hint
    S->>A: Unlock
    A-->>S: Watched, or no ad available
    S->>C: mission ID, current work, attempts, earlier hints
    C->>C: ID token, input, 20 per hour
    C->>G: objective from the server, hint level 1 to 3
    G-->>C: JSON
    C->>C: discard answers that contain the solution
    C-->>S: title and message
    Note over S: On any failure: the hint that ships with the lesson
```

Each hint is more focused than the one before, up to three per visit. Details are
in [functions/README.md](../functions/README.md).

## Data

| Collection | Content | Who can read | Who can write |
| --- | --- | --- | --- |
| `users/{uid}` | Private profile and progress | The owner | The owner, one kind of change at a time |
| `publicProfiles/{uid}` | Name, photo, XP, streak, number of cleared missions | Signed-in learners | The owner. The numbers must match `users` |
| `certificates/{uid_moduleId}` | Name, mission, score, date | Anyone with the link, one at a time | The owner, once. Never changed |
| `codeGolfEntries/{moduleId_uid}` | Size, time and score of a solution | Everyone | The owner, after clearing the mission |
| `codeGolfSources/{moduleId_uid}` | The solution itself | Learners who cleared that mission | The owner |
| `referralCodes/{code}` | The UID behind an invite code | Signed-in learners, by code | The owner. The code follows from the UID |
| `referralRedemptions/{uid}` | Who invited whom | The invited learner | The invited learner, once |
| `hintUsage/{uid}` | Times of recent hints | Nobody | The Cloud Function |

### What the rules guarantee

- A new account starts from zero.
- A completion adds exactly one mission. Its XP is the improvement over the best
  earlier score, up to that mission's maximum.
- A streak grows by one day at a time, or over one missed day with a Streak
  Freeze, which costs 200 XP.
- A referral pays 50 XP to each side, once per invited account.
- A certificate needs a cleared mission, shows the stored score and cannot be
  changed.

### What they cannot guarantee

The puzzles are checked in the app. A learner who writes their own client can
still claim a mission without solving it, up to the normal score of that mission.
Preventing that would mean running every solution again on a server. The learning
statistics come from the app too, so they are only as reliable as the app.

`firestore.rules` contains a table of maximum scores, and the Cloud Function a
catalog of objectives. `tool/generate_module_catalogs.dart` generates both from
the curriculum, and a test fails when they are out of date.

## Learning analytics

For every mission the app counts visits, failed runs, AI hints, lesson hints and
active time, until the mission is solved for the first time. Time stops during ads
and while the app is in the background.

The performance report and its PDF show completion rate, average retries, median
time to solve and the share solved without hints. They also compare missions
solved with hints to missions solved without. Missions cleared before December
2026 have no such numbers, and the report says how many there are.

## Tests and automation

| Part | Command | Covers |
| --- | --- | --- |
| App | `flutter test` | Interpreters, session rules, repository, screens |
| Cloud Function | `npm test` in `functions/` | Validation, prompt, quota, endpoint, migration |
| Security rules | `npm test` in the root folder | Allowed and refused writes, on the Firestore emulator |

GitHub Actions runs all three for every pull request and push to `main`. It can
also publish the site and the rules, see
[SETUP_AND_DEPLOYMENT.md](../SETUP_AND_DEPLOYMENT.md#automatic-deployment).
