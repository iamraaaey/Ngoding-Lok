import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/cybersecurity/cyber_room.dart';
import 'package:ngecode_juh/core/session/module_activity.dart';
import 'package:ngecode_juh/core/session/user_session.dart';
import 'package:ngecode_juh/presentation/screens/level_screen.dart';

/// What a level told the app.
class _Log {
  final wins = <LevelResult>[];
  final activity = <ModuleActivity>[];
  final rooms = <CyberRoomProgress>[];
  final badges = <String>[];
  int timesLeft = 0;
}

const _learner = UserSession(email: 'aina@example.com');

Future<_Log> _open(
  WidgetTester tester,
  String moduleId, {
  UserSession user = _learner,
}) async {
  tester.view
    ..physicalSize = const Size(1440, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final log = _Log();
  await tester.pumpWidget(
    MaterialApp(
      home: LevelScreen(
        module: Curriculum.byId(moduleId),
        user: user,
        unlockHint: ({required onGranted, required onCancelled}) => onGranted(),
        onWin: (result) async => log.wins.add(result),
        onActivity: log.activity.add,
        onRoomProgress: log.rooms.add,
        onBadgeAwarded: log.badges.add,
        onBack: () => log.timesLeft++,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  return log;
}

Future<void> _run(WidgetTester tester, String source) async {
  await tester.enterText(find.byType(TextField), source);
  await tester.tap(find.text('COMPILE & RUN'));
  await tester.pump();
}

/// Lets a program play to its end. Runs take at most ten seconds.
Future<void> _playToEnd(WidgetTester tester) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('a Java level counts failed runs until it is solved', (
    tester,
  ) async {
    final log = await _open(tester, 'j4');

    await _run(tester, 'for (int i = 0; i < 7; i++) { move.right(); }');
    await _playToEnd(tester);
    expect(log.wins, isEmpty);
    expect(find.textContaining('Program ended at (7, 0)'), findsOneWidget);

    await _run(tester, '''
for (int i = 0; i < 7; i++) { move.right(); }
for (int i = 0; i < 7; i++) { move.down(); }
''');
    await _playToEnd(tester);

    final result = log.wins.single;
    expect(result.module.id, 'j4');
    expect(result.linesUsed, 2);
    expect(result.sourceCode, contains('move.down()'));
    expect(result.activity!.failedRuns, 1);
    expect(result.activity!.isSolved, isTrue);
  });

  testWidgets('leaving while a program runs does not count as solving', (
    tester,
  ) async {
    final log = await _open(tester, 'j4');
    await _run(tester, '''
for (int i = 0; i < 7; i++) { move.right(); }
for (int i = 0; i < 7; i++) { move.down(); }
''');

    await tester.tap(find.byTooltip('Back to dashboard'));
    await _playToEnd(tester);

    expect(log.timesLeft, 1);
    expect(log.wins, isEmpty);
    expect(log.activity.single.isSolved, isFalse);
  });

  testWidgets('a lab is completed by answering its questions', (tester) async {
    final log = await _open(tester, 'arduino-blink-timing');

    Future<void> answer(String text) async {
      await tester.enterText(find.byType(TextField).first, text);
      await tester.ensureVisible(find.text('CHECK').first);
      await tester.tap(find.text('CHECK').first);
      await tester.pump();
    }

    await answer('10');
    expect(find.textContaining('Not quite'), findsOneWidget);
    await answer('5');
    expect(find.text('COMPLETE LAB'), findsNothing);
    await answer('250');

    await tester.ensureVisible(find.text('COMPLETE LAB'));
    await tester.tap(find.text('COMPLETE LAB'));
    await tester.pump();

    expect(log.wins.single.activity!.failedRuns, 1);
    expect(log.wins.single.activity!.isSolved, isTrue);
  });

  testWidgets('a cyber room that was solved but not claimed can be finished', (
    tester,
  ) async {
    final log = await _open(
      tester,
      'cyber-warmup',
      user: _learner.withCyberRoomProgress(
        'cyber-warmup',
        const CyberRoomProgress(completedTasks: [0, 1, 2], elapsedSeconds: 90),
      ),
    );

    await tester.tap(find.text('CLAIM FIRST FLAG'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(seconds: 1));

    expect(log.wins.single.module.id, 'cyber-warmup');
    expect(log.wins.single.executionMs, greaterThanOrEqualTo(90000));
  });

  testWidgets('a replay starts over and leaves the statistics alone', (
    tester,
  ) async {
    const first = ModuleActivity(sessions: 1, failedRuns: 4, activeMs: 60000);
    final log = await _open(
      tester,
      'm1',
      user: _learner
          .withCompletion(
            Curriculum.byId('m1'),
            score: 50,
            linesUsed: 6,
            executionMs: 60000,
          )
          .withModuleActivity('m1', first),
    );

    await _run(tester, 'move.right()');
    await _playToEnd(tester);
    await _run(tester, 'move.right()\n' * 3 + 'move.down()\n' * 3);
    await _playToEnd(tester);

    expect(log.wins.single.activity, same(first));
    expect(log.activity, isEmpty);
  });
}
