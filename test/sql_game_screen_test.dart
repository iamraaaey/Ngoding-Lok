import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/session/user_session.dart';
import 'package:ngecode_juh/presentation/screens/level_screen.dart';

void main() {
  Future<void> openCase(WidgetTester tester, String moduleId) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: LevelScreen(
          module: Curriculum.byId(moduleId),
          user: const UserSession(email: 'detective@example.com'),
          unlockHint: ({required onGranted, required onCancelled}) {},
          onWin: (_) async {},
          onActivity: (_) {},
          onRoomProgress: (_) {},
          onBadgeAwarded: (_) {},
          onBack: () {},
        ),
      ),
    );
    // Case 001 loads its database first.
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a run from the brief opens the results', (tester) async {
    await openCase(tester, 'm6');
    final feedback = find.textContaining('Missing required clause');

    await tester.tap(find.text('RUN QUERY'));
    await tester.pump(const Duration(seconds: 1));

    expect(feedback.hitTestable(), findsOneWidget);
  });

  testWidgets('only a case with a suspect asks for a name', (tester) async {
    await openCase(tester, 'm6');
    expect(find.text('Submit'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await openCase(tester, 'm2');
    expect(find.text('Submit'), findsOneWidget);
  });
}
