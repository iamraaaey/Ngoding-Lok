import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/session/user_session.dart';
import 'package:ngecode_juh/presentation/screens/home_dashboard_screen.dart';

void main() {
  testWidgets('the league bar keeps its full width without any XP', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          user: UserSession(email: 'learner@example.com', name: 'Learner'),
          nextModule: Curriculum.byId('m1'),
          onResume: (_) {},
          onOpenMap: () {},
          onOpenCodeGolf: () {},
          onOpenProfile: () {},
          onOpenSettings: () {},
          onLogout: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final bar = tester.getSize(find.byType(FractionallySizedBox));
    expect(bar.width, greaterThan(200));
  });
}
