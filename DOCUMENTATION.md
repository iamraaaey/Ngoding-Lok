# Ngoding Lok documentation

What the app does and how each feature works. For the structure of the code, see
the [architecture](doc/architecture_spec.md). For building and publishing, see
[setup and deployment](SETUP_AND_DEPLOYMENT.md).

- [Missions](#missions)
- [Hints](#hints)
- [XP, levels and leagues](#xp-levels-and-leagues)
- [Streaks](#streaks)
- [Achievements](#achievements)
- [Code Golf](#code-golf)
- [Friends and referrals](#friends-and-referrals)
- [Certificates](#certificates)
- [Performance report](#performance-report)
- [Accounts and saving](#accounts-and-saving)
- [Stored data](#stored-data)
- [Adding a mission](#adding-a-mission)

---

## Missions

There are 27 missions in five tracks.

| Track | Missions | Max. XP | What learners do |
| --- | ---: | ---: | --- |
| Python | 9 | 3,350 | Steer a robot across grids with one command per line, and launch rockets in the right order |
| SQL | 5 | 1,850 | Query case files with `SELECT`, `WHERE`, `ORDER BY` and `COUNT` |
| Java | 5 | 1,700 | Method calls, then `for` loops, `while` loops and `if`/`else` on grids with walls |
| Cybersecurity | 5 | 2,175 | Investigate fictional rooms: a web server, a login page, phishing, malware and public WiFi |
| Arduino | 3 | 800 | Run sketches in the Wokwi simulator: a web request, blink timing and integer overflow |

Five engines run them:

| Engine | Used by | How a mission is solved |
| --- | --- | --- |
| Logic grid | Python, Java | The robot reaches the flag. Java missions 2, 4 and 5 also limit how many move calls may appear in the code |
| SQL terminal | SQL | The query contains every clause that the task asks for |
| Rocket flight | Python, Java | Preflight, ignition and throttle in the right order, up to the target altitude |
| Cybersecurity room | Cybersecurity | All tasks of the room are answered |
| Arduino simulator | Arduino | The checkpoint questions are answered from what the simulation shows |

Nothing in the cybersecurity rooms is real. Commands return text written by the
author, and no room runs a program or opens a connection.

On Android and Windows the Arduino labs open the simulator in the browser, because
it cannot be embedded there.

## Hints

A learner can unlock up to three hints per visit. Each one is more focused than
the last: a broad nudge, then the part of the work that needs another look, then
the kind of change that is missing. None of them contains the solution.

1. On the web and on phones, a short rewarded ad plays first. Closing it early
   unlocks nothing. When no ad can be shown, for example on Windows or behind an
   ad blocker, the hint is free.
2. The app sends the mission ID, the current work, the number of failed runs and
   the earlier hints to the Cloud Function.
3. The function asks Gemini and checks the answer. Each learner gets 20 hints per
   hour.
4. If anything fails, the app shows the hint that ships with the lesson.

The clock stops while an ad is playing. Details are in
[functions/README.md](functions/README.md).

## XP, levels and leagues

A solved mission is worth its maximum XP minus a penalty for lines and time, with a
minimum of 10:

```text
score = max(10, maximum XP - floor(lines * 5 + milliseconds * 0.02))
```

Only the best score counts. Solving a mission again adds the improvement, so a
mission cannot be farmed.

Every 250 XP is a level. Leagues start at 0 (Wood), 500 (Bronze), 1,500 (Silver),
3,000 (Gold) and 5,000 XP (Platinum). The leaderboard shows the 50 learners with
the most XP, and always the learner's own row.

## Streaks

A day counts as active when the learner signs in or solves a mission. Days follow
the clock of the device.

| Since the last active day | Streak |
| --- | --- |
| Same day | Unchanged |
| One day | Plus one |
| One day missed, with a Streak Freeze | Plus one, and one freeze is used |
| Anything longer | Starts again at 1 |

A Streak Freeze costs 200 XP on the Profile screen.

## Achievements

There are 21 achievements. They are worked out from the learner's progress each
time they are shown, so they cannot disagree with it.

| Group | Achievements |
| --- | --- |
| First clears | First Steps, Sequential Steps, Grid Master, SQL Sleuth, Rocket Scientist, Cyber Defender, Java Starter, Graduation Flight |
| Progress | Module Runner (3 missions), Halfway There, Curriculum Complete, The Polyglot Badge (a whole track) |
| Streaks | The Persistence Badge (3 days), Week Warrior (7), Streak Legend (14) |
| Performance | High Roller (500 XP), Efficiency Expert (90% of a mission's maximum XP), Speedrunner (under 60 seconds) |
| Code Golf | Code Golfer (1 entry), Golf Enthusiast (3), Golf Master (all) |

## Code Golf

Solutions to grid, SQL and rocket missions enter a public board. Entries can be
ranked by size, by date or by score, for everyone or for friends only. An entry
changes only when the new solution is better: fewer bytes, then faster, then a
higher score.

The board shows sizes and times to everyone. The solution itself opens only for
learners who have cleared that mission. Firestore enforces this, not just the app.

## Friends and referrals

Every account has one invite code, derived from its UID. Redeeming a code makes
both learners friends and gives each of them 50 XP, once per invited account. An
invite link (`?ref=CODE`) does the same after sign-up.

Friends see each other's name, photo, XP, streak and number of cleared missions.

## Certificates

A cleared mission can have a certificate with the learner's name, the score, the
date and a QR code. It can be downloaded as a PDF. Its page is public for anyone
who has the link, which is how an employer can check it. An issued certificate
never changes.

## Performance report

The report shows the learner's own numbers, and exports them as a PDF.

| Number | Meaning |
| --- | --- |
| Completion rate | Solved missions, out of those started with at least one run or hint |
| Average retries | Failed runs per solved mission |
| Median time to solve | Active time until the first solution, without ads and without time in the background |
| Solved without hints | Share of solved missions where no hint was used |
| Hints compared | Retries and time for missions solved with hints, next to those solved without |

Counting stops at the first solution, so replays do not change these numbers. They
exist for missions started with the version of December 2026 or later. The report
says how many older ones are missing.

Learners ask for hints on the missions they find hard. A difference between the two
rows therefore does not show by itself what the hints did.

## Accounts and saving

Learners sign in with Google, GitHub or email and password. Email accounts can be
verified, reset and protected with SMS codes. There is no guest mode.

Progress is saved in Cloud Firestore and cached on the device. Missions solved
without a connection are saved at the next sign-in. Signing out clears the cache
for that account.

## Stored data

`users/{uid}`, private to its owner:

| Field | Content |
| --- | --- |
| `email`, `name`, `photoUrl` | From the sign-in provider |
| `xp`, `completedModuleIds`, `moduleScores` | Progress, with the best score per mission |
| `modulePerformance.{id}` | Score, lines, time, number of clears, first and last clear |
| `moduleActivity.{id}` | Visits, failed runs, AI hints, lesson hints, active time, start and first solution |
| `streak`, `bestStreak`, `lastActivityDate`, `streakFreezes` | Streak |
| `cyberRoomProgress`, `badges`, `achievementIds` | Open rooms and badges |
| `referralCode`, `referredBy`, `referralRewardClaimed`, `friendIds` | Friends |

The other collections, and who may read and write what, are listed in the
[architecture](doc/architecture_spec.md#data).

## Adding a mission

1. Add a `CurriculumModule` to `lib/core/curriculum/curriculum.dart`. Never reuse an
   ID, because progress is stored under it.
2. Update the copies in the hint function and the security rules:

   ```bash
   dart run tool/generate_module_catalogs.dart
   ```

3. Run `flutter test`. It fails if step 2 was forgotten.
4. Deploy the function and the rules before the app. The old rules refuse progress
   in a mission they do not know.
