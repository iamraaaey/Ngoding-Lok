import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/session/user_session.dart';
import 'package:ngecode_juh/data/repositories/user_repository.dart';
import 'package:ngecode_juh/presentation/screens/root_orchestrator.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _uid = 'amira-0000-0000-0000-000000a';

class _Account extends Fake implements User {
  @override
  String get uid => _uid;
  @override
  String? get email => 'amira@example.com';
  @override
  String? get displayName => 'Amira';
  @override
  String? get photoURL => null;
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _Account();
}

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    firestore = FakeFirebaseFirestore();
  });

  Future<void> wait(WidgetTester tester, Duration time) async {
    const step = Duration(milliseconds: 100);
    for (var passed = Duration.zero; passed < time; passed += step) {
      await tester.pump(step);
    }
  }

  Future<void> start(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1440, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RootOrchestrator(
          darkMode: true,
          soundEnabled: false,
          onSetDarkMode: (_) {},
          onSetSound: (_) {},
          auth: _Auth(),
          repository: UserRepository(firestore: firestore),
        ),
      ),
    );
    await wait(tester, const Duration(seconds: 2));
  }

  testWidgets('a solved level is saved and the next one starts fresh', (
    tester,
  ) async {
    var learner = const UserSession(email: 'amira@example.com', name: 'Amira');
    for (final id in ['m1', 'm3']) {
      learner = learner.withCompletion(
        Curriculum.byId(id),
        score: 50,
        linesUsed: 4,
        executionMs: 20000,
      );
    }
    await firestore.doc('users/$_uid').set(learner.toJson());
    await start(tester);

    await tester.ensureVisible(find.text('RESUME PLAYING'));
    await tester.tap(find.text('RESUME PLAYING'));
    await wait(tester, const Duration(seconds: 1));
    expect(find.text('Module 4: Backtrack Basics'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'move.left()\n' * 4 + 'move.up()\n' * 4,
    );
    await tester.tap(find.text('COMPILE & RUN'));
    await wait(tester, const Duration(seconds: 7));

    // Level 5 uses the same kind of screen. It must not inherit anything.
    final next = Curriculum.byId('m5');
    expect(find.text(next.title), findsOneWidget);
    expect(find.text('Module 4: Backtrack Basics'), findsNothing);
    final editor = tester.widget<TextField>(find.byType(TextField));
    expect(editor.controller!.text, next.initialCode);
    expect(find.textContaining('Goal reached'), findsNothing);
    expect(find.text('COMPILE & RUN'), findsOneWidget);

    final stored = (await firestore.doc('users/$_uid').get()).data()!;
    expect(stored['completedModuleIds'], ['m1', 'm3', 'm4']);
    final activity = (stored['moduleActivity'] as Map)['m4'] as Map;
    expect(activity['solvedAt'], isNotNull);
    expect(activity['failedRuns'], 0);
  });

  testWidgets('a level that was left keeps its failed runs', (tester) async {
    await start(tester);
    await tester.ensureVisible(find.text('RESUME PLAYING'));
    await tester.tap(find.text('RESUME PLAYING'));
    await wait(tester, const Duration(seconds: 1));

    await tester.tap(find.text('COMPILE & RUN'));
    await wait(tester, const Duration(seconds: 2));
    await tester.tap(find.byTooltip('Back to dashboard'));
    await wait(tester, const Duration(seconds: 1));

    expect(find.text('RESUME PLAYING'), findsOneWidget);
    final stored = (await firestore.doc('users/$_uid').get()).data()!;
    expect(stored['completedModuleIds'], isEmpty);
    final activity = (stored['moduleActivity'] as Map)['m1'] as Map;
    expect(activity['failedRuns'], 1);
    expect(activity['solvedAt'], isNull);
  });
}
