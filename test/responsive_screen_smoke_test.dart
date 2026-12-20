import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/session/user_session.dart';
import 'package:ngecode_juh/data/repositories/user_repository.dart';
import 'package:ngecode_juh/presentation/screens/auth_screen.dart';
import 'package:ngecode_juh/presentation/screens/code_golf_screen.dart';
import 'package:ngecode_juh/presentation/screens/certificates_screen.dart';
import 'package:ngecode_juh/presentation/screens/dashboard_screen.dart';
import 'package:ngecode_juh/presentation/screens/forgot_password_screen.dart';
import 'package:ngecode_juh/presentation/screens/friends_screen.dart';
import 'package:ngecode_juh/presentation/screens/home_dashboard_screen.dart';
import 'package:ngecode_juh/presentation/screens/league_map_screen.dart';
import 'package:ngecode_juh/presentation/screens/landing_screen.dart';
import 'package:ngecode_juh/presentation/screens/level_screen.dart';
import 'package:ngecode_juh/presentation/screens/profile_screen.dart';
import 'package:ngecode_juh/presentation/screens/performance_report_screen.dart';
import 'package:ngecode_juh/presentation/screens/settings_screen.dart';
import 'package:ngecode_juh/presentation/screens/signup_screen.dart';
import 'package:ngecode_juh/presentation/screens/splash_screen.dart';

final _user = UserSession(email: 'detective@example.com', name: 'Detective');

Future<void> _pumpScreen(WidgetTester tester, Widget screen, Size size) async {
  await tester.binding.setSurfaceSize(size);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump(const Duration(milliseconds: 250));
  final exception = tester.takeException();
  expect(
    exception,
    isNull,
    reason: '${screen.runtimeType} overflowed at ${size.width}x${size.height}',
  );
}

/// One level of every type, hosted the way the app does it.
Widget _level(String moduleId) => LevelScreen(
  key: ValueKey(moduleId),
  module: Curriculum.byId(moduleId),
  user: _user,
  unlockHint: ({required onGranted, required onCancelled}) {},
  onWin: (_) async {},
  onActivity: (_) {},
  onRoomProgress: (_) {},
  onBadgeAwarded: (_) {},
  onBack: () {},
);

void main() {
  final sizes = <Size>[
    const Size(320, 640),
    const Size(360, 800),
    const Size(768, 1024),
    const Size(1440, 900),
    const Size(1920, 1080),
  ];
  final screens = <String, Widget Function()>{
    'landing': () => LandingScreen(onGetStarted: () {}, onSignUp: () {}),
    'splash': () => SplashScreen(onComplete: () {}),
    'auth': () => AuthScreen(
      onLogin: (_, {name, photoUrl}) {},
      onBack: () {},
      onCreateAccount: () {},
      onForgotPassword: () {},
    ),
    'sign up': () => SignUpScreen(
      onRegister: (_, {name, photoUrl}) {},
      onBackToLogin: () {},
    ),
    'forgot password': () => ForgotPasswordScreen(
      onBackToLogin: () {},
      onSendResetLink: (_) async {},
    ),
    'home': () => HomeDashboardScreen(
      user: _user,
      nextModule: Curriculum.byId('m1'),
      onResume: (_) {},
      onOpenMap: () {},
      onOpenCodeGolf: () {},
      onOpenProfile: () {},
      onOpenSettings: () {},
      onLogout: () {},
    ),
    'dashboard': () => DashboardScreen(
      user: _user,
      uid: null,
      repository: UserRepository(),
      onLogout: () {},
      onLaunchModule: (_) {},
      onBack: () {},
    ),
    'performance report': () => PerformanceReportScreen(
      user: _user,
      uid: null,
      repository: UserRepository(),
      onBack: () {},
    ),
    'league map': () =>
        LeagueMapScreen(user: _user, onLaunch: (_) {}, onBack: () {}),
    'code golf': () => CodeGolfScreen(
      user: _user,
      uid: null,
      repository: UserRepository(),
      onBack: () {},
    ),
    'profile': () => ProfileScreen(
      user: _user,
      onPurchaseStreakFreeze: () async => '',
      onBack: () {},
    ),
    'friends': () => FriendsScreen(
      user: _user,
      uid: null,
      repository: UserRepository(),
      onUserUpdated: (_) {},
      onBack: () {},
    ),
    'certificates': () => CertificatesScreen(
      user: _user,
      uid: null,
      repository: UserRepository(),
      onBack: () {},
    ),
    'settings': () => SettingsScreen(
      user: _user,
      darkMode: true,
      soundEnabled: true,
      onSetDarkMode: (_) {},
      onSetSound: (_) {},
      onLogout: () {},
      onBack: () {},
    ),
    'grid game': () => _level('m1'),
    'Java grid game': () => _level('j6'),
    'SQL game': () => _level('m2'),
    'rocket game': () => _level('m3'),
    'Arduino': () => _level('arduino-blink-timing'),
    'cybersecurity room': () => _level('cyber-warmup'),
  };

  testWidgets('primary screens render at phone, tablet, and desktop widths', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final entry in screens.entries) {
      for (final size in sizes) {
        await _pumpScreen(tester, entry.value(), size);
      }
    }
  });

  testWidgets('mission cards fit large text', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pumpScreen(tester, screens['dashboard']!(), const Size(360, 800));
  });
}
