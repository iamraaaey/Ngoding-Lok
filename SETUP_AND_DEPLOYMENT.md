# Setup and deployment

- [Run the app](#run-the-app)
- [Firebase project](#firebase-project)
- [Rewarded ads](#rewarded-ads)
- [Deploy](#deploy)
- [Automatic deployment](#automatic-deployment)
- [Android release](#android-release)
- [Before a demo](#before-a-demo)
- [Configuration files](#configuration-files)

The live site is https://ngoding-lok.web.app and its privacy policy is at
https://ngoding-lok.web.app/privacy.

---

## Run the app

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install). CI uses
version 3.47.7.

```bash
flutter pub get
flutter run -d chrome --web-port=5000
```

Google sign-in accepts `http://localhost:5000` only, so keep that port on the web.
For the other targets use `-d windows` or `-d android`.

This command uses the live Firebase project. To work without touching it, run the
[emulators](functions/README.md#run-it-on-your-computer).

### Checks

| What | Where | Command |
| --- | --- | --- |
| App | Root folder | `flutter analyze`, then `flutter test` |
| Cloud Function | `functions/` | `npm test` |
| Security rules | Root folder | `npm install` once, then `npm test` |

The rules tests need Node.js 24.12 or newer, Java 21 or newer and the Firebase
CLI. The first run downloads the Firestore emulator.

### Build options

Pass these with `--dart-define=NAME=value`.

| Name | Effect |
| --- | --- |
| `USE_FIREBASE_EMULATORS=true` | Uses Auth, Firestore and Functions on this computer. Web only |
| `HINT_ENDPOINT_URL=https://...` | Calls the hint function of another project |
| `DEBUG_HINT_FLOW=true` | Unlocks hints without an ad |
| `ADMOB_LIVE_ADS=true` | Uses real AdMob units instead of Google's test units |
| `ADMOB_ANDROID_REWARDED_AD_UNIT_ID=...` | The real Android unit |

---

## Firebase project

The repository is linked to the project `ngoding-lok` in `.firebaserc`, and
`lib/firebase_options.dart` contains its public client settings. A fork needs a
project of its own: run `firebase use --add` and `flutterfire configure`.

### Authentication

1. In **Authentication → Sign-in method**, enable Google, GitHub, Email/Password
   and Phone.
2. Add your domains to the authorized domains, and to the allowed origins of each
   provider. For local web work that is `http://localhost:5000`.
3. In **Authentication → Templates**, adjust the sender name and the texts for
   email verification, password reset, email change and multi-factor enrolment.
   Firebase sends these emails. A sender address of your own needs custom SMTP and
   DNS records, which are set up in the console and not in the app.
4. For SMS codes as a second factor, upgrade to **Identity Platform** and enable
   SMS multi-factor authentication. Android also needs the SHA-256 fingerprint of
   the signing key. Enrolling requires a verified email address.
5. Use Firebase's test phone numbers while developing. They send no SMS.

### Hints

The Cloud Function needs the Blaze plan and a Gemini key. See
[functions/README.md](functions/README.md). Without it, learners get the hints that
ship with the lessons.

---

## Rewarded ads

A learner watches a short ad to unlock a hint. If no ad can be shown, the hint is
free, so ads can never block a lesson.

### Web: AdSense H5 Games Ads

`web/index.html` holds the publisher ID and the script tag. The attribute
`data-adbreak-test="on"` on that tag asks for **test ads, which earn nothing**. It is
set on purpose while the project is being demonstrated:

- With it, a demo shows a test ad, or none, and the hint opens either way.
- To earn from ads, remove the attribute, build and deploy. Live ads also need
  AdSense to approve the domain for H5 Games Ads.

### Android: AdMob

Development builds use Google's test units. For real ads, replace the application ID
in `android/app/src/main/AndroidManifest.xml` and build with your own unit:

```powershell
flutter build apk --release `
  --dart-define=ADMOB_LIVE_ADS=true `
  --dart-define=ADMOB_ANDROID_REWARDED_AD_UNIT_ID=ca-app-pub-YOUR_ID/YOUR_UNIT
```

---

## Deploy

Log in once with `firebase login`. Always build the web app first, because hosting
publishes whatever is in `build/web`.

```bash
flutter build web --release
firebase deploy --only hosting,firestore:rules
```

Publish the app and the security rules together. They check each other: an older app
writes data that newer rules refuse. That is also why `firebase.json` makes browsers
check for a new version on every visit.

The function is separate:

```bash
cd functions
npm run deploy
```

### The first deployment after December 2026

The data layout changed, so the order matters:

1. Run all three test suites.
2. Deploy the function.
3. Build the web app, and deploy hosting and rules together.
4. Run the [data migration](functions/README.md#cleaning-up-data-from-older-versions).
   Until then, learners who have not been back yet are missing from the leaderboard
   and from their friends' lists.
5. Publish a new APK. Older ones can no longer save progress to the account.

To undo a hosting release, use **Hosting → Release history → Roll back** in the
Firebase console. Rules have a history there too. Roll both back together.

---

## Automatic deployment

`.github/workflows/web-deploy.yml` runs the checks for every pull request and every
push to `main`. It can also publish the site and the rules after a push to `main`,
once all checks have passed. That part is off until you switch it on:

1. In the Google Cloud console, open **IAM & Admin → Service Accounts** for the
   project and create an account with these roles:
   - Firebase Hosting Admin
   - Firebase Rules Admin
   - API Keys Viewer
   - Service Usage Consumer
2. Create a JSON key for it. This file is a password. Do not put it into the
   repository or into a chat.
3. In the GitHub repository, open **Settings → Secrets and variables → Actions**.
   Save the content of the file as the **secret** `FIREBASE_SERVICE_ACCOUNT`, then
   delete the file.
4. On the same page, add the **variable** `DEPLOY_ENABLED` with the value `true`.

To stop automatic deployments, change the variable. The Cloud Function is never
deployed this way, because that needs much wider access to the project.

---

## Android release

The APK is not part of the repository. Build it and attach it to a GitHub release:

```bash
flutter build apk --release
```

The file is `build/app/outputs/flutter-apk/app-release.apk`. The README links to the
[releases page](https://github.com/iamraaaey/Ngoding-Lok/releases).

Raise `version` in `pubspec.yaml` before each release. The build is signed with
Android's debug key at the moment, see `android/app/build.gradle.kts`. That is fine
for handing out a demo, but the Play Store needs a key of your own.

---

## Before a demo

- [ ] The last CI run on `main` is green.
- [ ] Billing is active, and calling the function without a token returns `401`
      ([how to check](functions/README.md#api)).
- [ ] Sign in on the live site, solve a mission and ask for a hint.
- [ ] Open a certificate link in a private window.
- [ ] Have an account ready that already has some progress for the report.

---

## Configuration files

| File | Content |
| --- | --- |
| `firebase.json` | Hosting, rules, function and emulator ports |
| `.firebaserc` | The linked Firebase project |
| `firestore.rules` | Who may read and write what |
| `lib/core/config/backend_config.dart` | Address of the hint function, emulator switch |
| `web/index.html` | AdSense publisher ID and test mode |
| `android/app/src/main/AndroidManifest.xml` | AdMob application ID |
