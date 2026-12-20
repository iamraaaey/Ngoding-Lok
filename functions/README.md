# Ngoding Lok Functions: Socratic hints

One HTTPS function, `generateSocraticHint`, asks Google Gemini for a hint about
a learner's unfinished work. A hint points to the problem. It never contains the
solution.

| File | What it does |
| --- | --- |
| `src/index.ts` | The endpoint: sign-in check, validation, quota, Gemini call |
| `src/hints.ts` | Request rules, the prompt, the three hint levels, the check for leaked solutions |
| `src/quota.ts` | 20 hints per learner per hour, counted in Firestore |
| `src/hint_catalog.json` | Title, objective and context of every mission, generated from the curriculum |
| `scripts/migrate_live_data.js` | One-time cleanup of data saved by older app versions |
| `test/` | Tests for all of the above. They need no network and no API key |

## Set up

You need Node.js 22, the [Firebase CLI](https://firebase.google.com/docs/cli), a
Firebase project on the Blaze plan and a
[Gemini API key](https://aistudio.google.com/apikey).

```bash
cd functions
npm install
npm test
firebase login
firebase functions:secrets:set GEMINI_API_KEY
npm run deploy
```

Paste the key when the CLI asks for it. Never write it into a file that Git
tracks. Deploying prints the function's URL. The app calls the `ngoding-lok`
project by default, so a fork builds with
`--dart-define=HINT_ENDPOINT_URL=https://.../generateSocraticHint` and puts its
own addresses in `ALLOWED_ORIGINS` in `src/index.ts`.

### Changing the model

The default model is in `src/index.ts`. When Google retires it, set another one
in `functions/.env` and deploy again:

```text
HINT_MODEL=gemini-3.5-flash-lite
```

## Run it on your computer

The Firebase emulators replace Auth, Firestore and Functions. They run as
`demo-ngoding-lok`, a project that does not exist online, so nothing can touch the
live one. They need Java 21 or newer, and download themselves on first use.

1. Put a Gemini key into `functions/.secret.local`, which Git ignores:

   ```text
   GEMINI_API_KEY=your-key
   ```

2. Start the emulators:

   ```bash
   npm run serve
   ```

3. In a second terminal, run the app against them from the repository root:

   ```bash
   flutter run -d chrome --web-port=5000 --dart-define=USE_FIREBASE_EMULATORS=true
   ```

Create an account in the app. It exists in the Auth emulator only, and is gone
when the emulators stop. This mode works in a browser, not on Android or Windows.

## API

```http
POST /generateSocraticHint
Authorization: Bearer <Firebase ID token>
Content-Type: application/json

{
  "moduleId": "m1",
  "currentCode": "move.right()\nmove.right()",
  "attemptCount": 2,
  "previousHints": ["Which direction have you not used yet?"]
}
```

| Field | Meaning |
| --- | --- |
| `moduleId` | Required. The function looks up the objective itself, so a request cannot replace it |
| `currentCode` | The learner's work, up to 12,000 characters |
| `attemptCount` | Failed runs so far |
| `previousHints` | Hints the learner already has. The next one is more focused |

A successful answer:

```json
{ "hintTitle": "Check the target row", "hintMessage": "...", "hintLevel": 2 }
```

The level is the number of earlier hints plus one: 1 is a broad nudge, 2 points to
the part of the work that needs another look, 3 describes the kind of change that
is missing.

| Status | Reason |
| --- | --- |
| 400 | `moduleId` is missing or unknown |
| 401 | No valid Firebase ID token |
| 405 | Not a `POST` request |
| 413 | `currentCode` is too long |
| 429 | 20 hints in the last hour. `Retry-After` says how many seconds to wait |
| 502 | Gemini failed, or gave the solution away twice |
| 503 | The quota could not be checked |

After any of these the app shows the hint that ships with the lesson, so a
learner is never left without one.

To see whether a deployed function is up, call it without a token. `401` means
it is running:

```bash
curl -i -X POST https://us-central1-ngoding-lok.cloudfunctions.net/generateSocraticHint
```

## Protection against misuse

- Only signed-in learners get hints, and browsers can call the function from the
  hosted app only.
- The quota is counted in `hintUsage`, which no client can read or write.
- The objective comes from the server. The learner's work and earlier hints are
  marked as data in the prompt, and cannot close that marking.
- Every answer is checked for runnable code that the learner did not write. If it
  has some, Gemini is asked once more, and then the request fails.

## After changing missions

Regenerate the catalog, and the score table in `firestore.rules`, from the
repository root. A Flutter test fails when either one is out of date.

```bash
dart run tool/generate_module_catalogs.dart
```

## Cleaning up data from older versions

Accounts saved before December 2026 have no public profile, older referral codes
contain names and email addresses, and older Code Golf entries contain the
solution. The migration script fixes all three. It only lists what it would do
until you add `-- --apply`.

```bash
gcloud auth application-default login
npm run migrate
npm run migrate -- --apply
```

Without the Google Cloud CLI, set `GOOGLE_APPLICATION_CREDENTIALS` to the path of
a service account key instead. Keep that file outside the repository.
