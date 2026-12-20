import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/presentation/widgets/code_editor.dart';

void main() {
  testWidgets('line numbers stay level with the code, also when scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = TextEditingController(
      text: List.filled(40, 'move.right();').join('\n'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        // What Flutter uses on desktop, also in a browser.
        theme: ThemeData(visualDensity: VisualDensity.compact),
        home: Scaffold(body: CodeEditor(controller: controller)),
      ),
    );
    final scroll = tester
        .widget<EditableText>(find.byType(EditableText))
        .scrollController!;
    final editorTop = tester.getTopLeft(find.byType(EditableText)).dy;

    expect(tester.getTopLeft(find.text('1')).dy, moreOrLessEquals(editorTop));

    scroll.jumpTo(100);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('1')).dy,
      moreOrLessEquals(editorTop - 100),
    );
  });
}
