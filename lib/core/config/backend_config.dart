import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

/// Runs the web app against the Firebase emulators on this computer. Start
/// them with `npm run serve` in `functions/`, then run the app with
/// `--dart-define=USE_FIREBASE_EMULATORS=true`.
const bool useFirebaseEmulators = bool.fromEnvironment(
  'USE_FIREBASE_EMULATORS',
);

const String _emulatorProjectId = 'demo-ngoding-lok';

/// A project that exists in the emulators only. With it, emulator mode cannot
/// reach live accounts or data, not even when an emulator is not running.
const FirebaseOptions emulatorFirebaseOptions = FirebaseOptions(
  apiKey: 'emulator',
  appId: '1:0:web:0',
  messagingSenderId: '0',
  projectId: _emulatorProjectId,
);

/// Deployed Cloud Function endpoint for the Socratic Hint Engine.
///
/// The default points at this repository's Firebase project. A fork can use
/// `--dart-define=HINT_ENDPOINT_URL=...` without editing source code.
const String hintEndpointUrl = String.fromEnvironment(
  'HINT_ENDPOINT_URL',
  defaultValue: useFirebaseEmulators
      ? 'http://localhost:5001/$_emulatorProjectId/us-central1/generateSocraticHint'
      : 'https://us-central1-ngoding-lok.cloudfunctions.net/generateSocraticHint',
);
