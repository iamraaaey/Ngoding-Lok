# What the thesis and slides must match

Use this page when you update the report chapters and the viva slides. It lists what
the code does now, next to what older documents say.

First written on 9 December 2026 and updated on 20 December 2026. The
[proposal](fyp_proposal.md) is left as it was approved. Describe everything beyond it
as an extension of the original scope.

## Facts to check against your chapters

| Topic | Older claim | Now | Chapter |
| --- | --- | --- | --- |
| AI provider | Claude Haiku, Anthropic, GPT, `ANTHROPIC_API_KEY` | Google Gemini through `@google/genai`, with the key in Firebase Secret Manager | Methodology, implementation |
| AI model | Gemini 2.5 Flash | `gemini-3.5-flash-lite`, set in one place. Google [retired 2.5 Flash](https://ai.google.dev/gemini-api/docs/deprecations), and has sent its requests to this model since 1 December 2026 | Implementation |
| Hints | One hint without context | Up to three hints, each more focused, based on failed runs and earlier hints | Implementation, design |
| Hint safety | The prompt forbids solutions | The prompt, and a check that discards answers with runnable code. The objective comes from the server. 20 hints per hour | Design, security |
| Missions | 3 modules, 21 or 22 missions | 27 missions in 5 tracks: Python 9, SQL 5, Java 5, Cybersecurity 5, Arduino 3 | Scope, features |
| Engines | 3 or 4 | 5 game screens, plus an interpreter for a small Java subset with loops and conditions | Design, implementation |
| Accounts | Simulated sign-in, out of scope | Firebase Authentication: Google, GitHub, email, SMS as a second factor | Scope, implementation |
| Data | On the device only | Cloud Firestore with 8 collections, and a cache on the device | Database design |
| Public data | Any signed-in user could read whole profiles | Only a small public profile. Email and progress are private | Security |
| Integrity | Owners could write any XP | Rules accept one checked step at a time | Security, limitations |
| Ads | Simulated | AdMob and AdSense H5 Games, in test mode for demonstrations. Without an ad the hint is free | Integration, limitations |
| Learning data | None | Completion, retries, time to solve, hint use, per learner | Evaluation |
| CI/CD | Build only | Tests for the app, the function and the rules. Optional deployment | Methodology |

The new version has to be deployed before the live site matches this table.

## Diagrams

[architecture_spec.md](architecture_spec.md) has current diagrams of the system, a
mission and a hint, and a table of the data model. They are written in Mermaid, which
GitHub displays. To use one in the thesis, paste it into
[mermaid.live](https://mermaid.live) and export it as SVG or PNG.

## Evaluation chapter

The performance report gives four numbers for each learner, and compares missions
solved with hints to missions solved without. [DOCUMENTATION.md](../DOCUMENTATION.md#performance-report)
defines them. Three points to settle before you collect data:

- **Hints are not assigned at random.** Learners ask for them on the missions they
  find hard, so missions with hints will probably show more retries and more time.
  That does not mean hints slow people down. For a claim about their effect, compare
  groups: for example, one group with hints and one without on the same missions.
- **Gamification needs a comparison too.** The app has no version without XP and
  streaks. A questionnaire or a before-and-after test can cover that part.
- **Ask for consent.** The privacy policy covers storing these numbers to run the app.
  A study needs its own consent form, and possibly the approval of your faculty.

Clears from before December 2026 have none of these numbers.

## Limitations to state openly

Examiners will ask about these, so it is better to name them first.

- Puzzles are checked in the app. A modified client can claim a mission without
  solving it, up to the normal score of that mission.
- The learning numbers are reported by the app and cannot be verified.
- SQL missions look for required clauses. They do not run the query.
- Arduino missions check answers about the simulation, not the learner's sketch.
- Hints come from a language model. The check catches runnable code, but not every
  hint that says too much.

## Still to do

- [ ] Replace the old claims above in chapters 1, 3, 4 and 5 and in the slides.
- [ ] Take new screenshots after the deployment: all five tracks, three hints in a row,
      the performance report, Code Golf, a certificate.
- [ ] Cite [AI_DEVELOPMENT_LOG.md](AI_DEVELOPMENT_LOG.md) in the methodology or the
      appendix, following your faculty's rules on AI use.
- [ ] Fill in the GitHub "About" panel: description, https://ngoding-lok.web.app and
      the topics `flutter`, `firebase`, `gemini`, `edtech`.
- [ ] Publish the APK as a GitHub release. The README links there.
