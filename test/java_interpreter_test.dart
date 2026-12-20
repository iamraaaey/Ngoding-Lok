import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/curriculum/module_config.dart';
import 'package:ngecode_juh/core/interpreter/java_interpreter.dart';
import 'package:ngecode_juh/core/interpreter/parser.dart';

const _open = LogicGridConfig(targetX: 4, targetY: 4);

ExecutionStep _last(String source, [LogicGridConfig config = _open]) =>
    JavaInterpreter(config).run(source).last;

void _expectError(String source, String message, {int line = 1}) {
  final steps = const JavaInterpreter(_open).run(source);
  expect(steps.last.result, ExecutionResultType.syntaxError, reason: source);
  expect(steps.last.detail, contains(message), reason: source);
  expect(steps.last.line, line, reason: source);
}

void main() {
  group('running programs', () {
    test('moves one square per call and stops on the flag', () {
      final steps = const JavaInterpreter(
        LogicGridConfig(targetX: 1, targetY: 1),
      ).run('move.right();\nmove.down();\nmove.down();');

      expect(steps.map((step) => step.result), [
        ExecutionResultType.moved,
        ExecutionResultType.goalReached,
      ]);
      expect((steps.last.x, steps.last.y, steps.last.line), (1, 1, 2));
    });

    test('evaluates arithmetic, precedence and truncating division', () {
      // 2 + 3 * 4 - 14 / 3 - 7 = 3, and -7 / 2 is -3 in Java, not -4.
      final step = _last('''
int steps = 2 + 3 * 4 - 14 / 3 - 7;
steps += -7 / 2 + 3;
for (int i = 0; i < steps; i++) { move.right(); }
''');
      expect((step.x, step.y), (3, 0));
    });

    test('wraps int overflow at 32 bits', () {
      final step = _last('''
int big = 2147483647;
big++;
if (big < 0) { move.down(); }
''');
      expect((step.x, step.y), (0, 1));
    });

    test('short-circuits && and ||', () {
      final step = _last('''
int zero = 0;
if (zero != 0 && 1 / zero > 0) { move.right(); }
if (zero == 0 || 1 / zero > 0) { move.down(); }
''');
      expect((step.x, step.y), (0, 1));
    });

    test('scopes a loop variable to its loop', () {
      final step = _last('''
for (int i = 0; i < 2; i++) move.right();
for (int i = 0; i < 2; i++) move.down();
''');
      expect((step.x, step.y), (2, 2));
      _expectError(
        'for (int i = 0; i < 1; i++) { move.right(); }\ni = 3;',
        "Cannot find symbol 'i'",
        line: 2,
      );
    });

    test('ignores line and block comments', () {
      final step = _last('/* two\nlines */ move.right(); // done\n');
      expect((step.x, step.line), (1, 2));
    });
  });

  group('running into things', () {
    test('stops at the edge', () {
      final step = _last('move.left();');
      expect(step.result, ExecutionResultType.outOfBounds);
      expect(step.detail, 'Out of bounds (Left)');
    });

    test('stops at a wall, and sensors see it coming', () {
      const walled = LogicGridConfig(targetX: 4, targetY: 4, walls: {(1, 0)});
      final blocked = _last('move.right();', walled);
      expect(blocked.result, ExecutionResultType.outOfBounds);
      expect(blocked.detail, 'Blocked by a wall (Right)');

      final avoided = _last(
        'if (move.canGoRight()) { move.right(); } else { move.down(); }',
        walled,
      );
      expect((avoided.x, avoided.y), (0, 1));
    });

    test('ends a loop that never moves, and one that moves for ever', () {
      _expectError('while (true) { }', 'never ends');
      final steps = const JavaInterpreter(
        _open,
      ).run('while (true) { move.right(); move.left(); }');
      expect(steps.length, JavaInterpreter.maxMoves + 1);
      expect(steps.last.detail, contains('100 moves'));
    });
  });

  group('compile errors', () {
    test('are reported with their line, before anything runs', () {
      final steps = const JavaInterpreter(
        _open,
      ).run('move.right();\nmove.right()\nmove.down();');
      expect(steps, hasLength(1));
      expect(steps.single.detail, "';' expected");
      expect(steps.single.line, 2);
    });

    test('cover names, types and unfinished code', () {
      _expectError('moveRight();', "Cannot find symbol 'moveRight'");
      _expectError('Move.right();', "Cannot find symbol 'Move'");
      _expectError('move.forward();', "Cannot find method 'move.forward()'");
      _expectError('int x;', "Give 'x' a starting value");
      _expectError('int x = true;', 'expected int, found boolean');
      _expectError('if (1) { move.right(); }', 'expected boolean, found int');
      _expectError('int x = 1; int x = 2;', "'x' is already defined");
      _expectError('int x = 1; x;', "'x' alone is not a statement");
      _expectError('int x = 9999999999;', 'too large');
      _expectError('while (move.right()) { }', 'gives no value back');
      _expectError('{ move.right();', "'}' expected");
      _expectError('move.right(); @', "Unexpected character '@'");
      _expectError('public class Main { }', "'public' is not needed here");
      _expectError('int x = 1 / 0;', '/ by zero');
      _expectError('int', 'Expected a variable name');
      _expectError('int x = ', 'Expected a value');
    });

    test('are found even in a branch that would not run', () {
      _expectError('if (false) { jump(); }', "Cannot find symbol 'jump'");
    });
  });

  group('Java track levels', () {
    LogicGridConfig level(String id) =>
        Curriculum.byId(id).config as LogicGridConfig;

    const solutions = {
      'j1': '''
int steps = 3;
for (int i = 0; i < steps; i++) { move.right(); }
for (int i = 0; i < steps; i++) { move.down(); }
''',
      'j4': '''
for (int i = 0; i < 7; i++) { move.right(); }
for (int i = 0; i < 7; i++) { move.down(); }
''',
      'j5': '''
while (move.canGoRight()) { move.right(); }
while (move.canGoDown()) { move.down(); }
while (move.canGoRight()) { move.right(); }
''',
      'j6': '''
for (int step = 0; step < 14; step++) {
  if (move.canGoRight()) { move.right(); } else { move.down(); }
}
''',
    };

    for (final MapEntry(key: id, value: source) in solutions.entries) {
      test('$id can be solved, and its starter code does not solve it', () {
        expect(
          _last(source, level(id)).result,
          ExecutionResultType.goalReached,
        );
        final starter = _last(Curriculum.byId(id).initialCode, level(id));
        expect(starter.result, ExecutionResultType.moved);
      });
    }

    test('loop levels reject writing every move out', () {
      final everyMove = 'move.right();' * 7 + 'move.down();' * 7;
      final step = _last(everyMove, level('j4'));
      expect(step.result, ExecutionResultType.syntaxError);
      expect(step.detail, contains('allows 2 move calls and you wrote 14'));
    });

    test('a level about if/else needs an if', () {
      final step = _last('''
while (true) {
  while (move.canGoRight()) { move.right(); }
  move.down();
}
''', level('j6'));
      expect(step.detail, contains("practises 'if'"));
    });
  });
}
