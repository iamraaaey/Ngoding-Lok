import '../curriculum/module_config.dart';
import 'parser.dart';

/// Runs the small Java subset taught on the Java track and turns it into the
/// same [ExecutionStep] queue the grid [Parser] produces, so the game screen
/// animates both the same way.
///
/// Supported: `int` and `boolean` variables, assignment (`=`, `+=`, `-=`,
/// `++`, `--`), `for`, `while`, `if`/`else`, blocks, comments, the usual
/// arithmetic, comparison and logical operators, the moves `move.right()`,
/// `move.left()`, `move.up()`, `move.down()`, and the sensors
/// `move.canGoRight()` and friends.
///
/// Names and types are checked before anything runs, as a Java compiler would,
/// so a mistake in a branch that never executes is still reported.
class JavaInterpreter {
  /// A run is stopped after this many moves, so a looping program that misses
  /// the flag ends quickly instead of animating for minutes.
  static const int maxMoves = 100;

  /// Upper bound on loop iterations, for loops that never move the robot.
  static const int maxIterations = 10000;

  final LogicGridConfig config;

  const JavaInterpreter(this.config);

  List<ExecutionStep> run(String source) {
    final robot = _Robot(config);
    try {
      final compiler = _Compiler(_tokenize(source), robot);
      final program = compiler.compile();
      _checkLevelRules(compiler);
      for (final statement in program) {
        statement();
      }
    } on _JavaError catch (error) {
      robot.steps.add(
        ExecutionStep(
          error.line,
          ExecutionResultType.syntaxError,
          robot.x,
          robot.y,
          detail: error.message,
        ),
      );
    } on _Halt {
      // The robot reached the flag or hit something; the last step says which.
    }
    return robot.steps;
  }

  void _checkLevelRules(_Compiler compiler) {
    final keyword = config.requiredKeyword;
    if (keyword != null && !compiler.keywordsUsed.contains(keyword)) {
      throw _JavaError(
        1,
        "This level practises '$keyword'. Use it somewhere in your program.",
      );
    }
    final limit = config.maxMoveCalls;
    if (limit != null && compiler.moveCalls > limit) {
      throw _JavaError(
        1,
        'This level allows $limit move calls and you wrote '
        '${compiler.moveCalls}. Repeat them with a loop instead.',
      );
    }
  }
}

class _JavaError implements Exception {
  final int line;
  final String message;

  const _JavaError(this.line, this.message);
}

/// Ends the program early once the outcome is known.
class _Halt implements Exception {
  const _Halt();
}

// ---------------------------------------------------------------------------
// Robot
// ---------------------------------------------------------------------------

class _Robot {
  static const Map<String, (int, int)> directions = {
    'Right': (1, 0),
    'Left': (-1, 0),
    'Up': (0, -1),
    'Down': (0, 1),
  };

  final LogicGridConfig config;
  final List<ExecutionStep> steps = [];
  int x;
  int y;
  int _iterations = 0;

  _Robot(this.config) : x = config.playerX, y = config.playerY;

  bool canGo(String direction) {
    final (dx, dy) = directions[direction]!;
    return _isInside(x + dx, y + dy) &&
        !config.walls.contains((x + dx, y + dy));
  }

  bool _isInside(int nextX, int nextY) =>
      nextX >= 0 &&
      nextY >= 0 &&
      nextX < config.gridSize &&
      nextY < config.gridSize;

  void move(int line, String direction) {
    final (dx, dy) = directions[direction]!;
    if (!canGo(direction)) {
      steps.add(
        ExecutionStep(
          line,
          ExecutionResultType.outOfBounds,
          x,
          y,
          detail: _isInside(x + dx, y + dy)
              ? 'Blocked by a wall ($direction)'
              : 'Out of bounds ($direction)',
        ),
      );
      throw const _Halt();
    }
    x += dx;
    y += dy;
    if (x == config.targetX && y == config.targetY) {
      steps.add(ExecutionStep(line, ExecutionResultType.goalReached, x, y));
      throw const _Halt();
    }
    steps.add(ExecutionStep(line, ExecutionResultType.moved, x, y));
    if (steps.length >= JavaInterpreter.maxMoves) {
      throw _JavaError(
        line,
        'Stopped after ${JavaInterpreter.maxMoves} moves without reaching '
        'the flag.',
      );
    }
  }

  void countIteration(int line) {
    _iterations++;
    if (_iterations > JavaInterpreter.maxIterations) {
      throw _JavaError(line, 'This loop never ends. Check its condition.');
    }
  }
}

// ---------------------------------------------------------------------------
// Tokens
// ---------------------------------------------------------------------------

enum _Kind { name, integer, symbol, end }

class _Token {
  final _Kind kind;
  final String text;
  final int line;

  const _Token(this.kind, this.text, this.line);
}

final RegExp _tokenPattern = RegExp(
  r'(?<space>\s+)'
  r'|(?<comment>//[^\n]*|/\*[\s\S]*?\*/)'
  r'|(?<name>[A-Za-z_]\w*)'
  r'|(?<integer>\d+)'
  r'|(?<symbol>\+\+|--|\+=|-=|==|!=|<=|>=|&&|\|\||[-+*/%=<>!(){};.])',
);

List<_Token> _tokenize(String source) {
  final tokens = <_Token>[];
  var line = 1;
  var offset = 0;
  while (offset < source.length) {
    final match = _tokenPattern.matchAsPrefix(source, offset) as RegExpMatch?;
    if (match == null) {
      throw _JavaError(line, "Unexpected character '${source[offset]}'");
    }
    final text = match.group(0)!;
    if (match.namedGroup('name') != null) {
      tokens.add(_Token(_Kind.name, text, line));
    } else if (match.namedGroup('integer') != null) {
      tokens.add(_Token(_Kind.integer, text, line));
    } else if (match.namedGroup('symbol') != null) {
      tokens.add(_Token(_Kind.symbol, text, line));
    }
    line += '\n'.allMatches(text).length;
    offset = match.end;
  }
  return tokens..add(_Token(_Kind.end, 'end of program', line));
}

// ---------------------------------------------------------------------------
// Compiler: turns tokens into Dart closures
// ---------------------------------------------------------------------------

typedef _Statement = void Function();

enum _Type {
  integer('int'),
  boolean('boolean');

  final String label;
  const _Type(this.label);
}

class _Expression {
  final _Type type;
  final Object Function() value;

  const _Expression(this.type, this.value);

  int get asInt => value() as int;
  bool get asBool => value() as bool;
}

/// One declared variable. The subset has no methods or recursion, so each
/// declaration needs exactly one storage cell.
class _Variable {
  final _Type type;
  Object value;

  _Variable(this.type) : value = type == _Type.integer ? 0 : false;
}

class _Compiler {
  static const Set<String> _reserved = {
    'boolean',
    'else',
    'false',
    'for',
    'if',
    'int',
    'move',
    'true',
    'while',
  };
  static const Set<String> _outsideSubset = {
    'break',
    'class',
    'continue',
    'do',
    'double',
    'final',
    'float',
    'import',
    'long',
    'new',
    'package',
    'private',
    'public',
    'return',
    'static',
    'switch',
    'void',
  };

  final List<_Token> _tokens;
  final _Robot _robot;
  final List<Map<String, _Variable>> _scopes = [{}];
  int _position = 0;

  int moveCalls = 0;
  final Set<String> keywordsUsed = {};

  _Compiler(this._tokens, this._robot);

  List<_Statement> compile() {
    final program = <_Statement>[];
    while (_peek.kind != _Kind.end) {
      program.add(_statement());
    }
    return program;
  }

  // --- token helpers ---

  _Token get _peek => _tokens[_position];

  bool _isNext(String text) => _peek.text == text && _peek.kind != _Kind.end;

  _Token _advance() => _tokens[_position++];

  bool _accept(String text) {
    if (!_isNext(text)) return false;
    _position++;
    return true;
  }

  void _expect(String text) {
    if (_accept(text)) return;
    // Like javac, blame the line the missing symbol should have ended.
    final line = _position == 0 ? _peek.line : _tokens[_position - 1].line;
    throw _JavaError(line, "'$text' expected");
  }

  // --- statements ---

  _Statement _statement() {
    if (_peek.kind == _Kind.name && _outsideSubset.contains(_peek.text)) {
      throw _JavaError(
        _peek.line,
        "'${_peek.text}' is not needed here. Write only the statements that "
        'move the robot.',
      );
    }
    if (_accept(';')) return () {};
    if (_isNext('{')) return _block();
    if (_isNext('for')) return _forLoop();
    if (_isNext('while')) return _whileLoop();
    if (_isNext('if')) return _ifElse();
    final statement = _declarationOrSimple();
    _expect(';');
    return statement;
  }

  _Statement _block() {
    _expect('{');
    _scopes.add({});
    final body = <_Statement>[];
    while (!_isNext('}')) {
      if (_peek.kind == _Kind.end) {
        throw _JavaError(_peek.line, "'}' expected");
      }
      body.add(_statement());
    }
    _expect('}');
    _scopes.removeLast();
    return () {
      for (final statement in body) {
        statement();
      }
    };
  }

  _Statement _forLoop() {
    final line = _advance().line;
    keywordsUsed.add('for');
    _expect('(');
    _scopes.add({});
    final start = _isNext(';') ? () {} : _declarationOrSimple();
    _expect(';');
    final condition = _isNext(';') ? null : _condition();
    _expect(';');
    final update = _isNext(')') ? () {} : _simpleStatement();
    _expect(')');
    final body = _statement();
    _scopes.removeLast();
    return () {
      start();
      while (condition == null || condition.asBool) {
        _robot.countIteration(line);
        body();
        update();
      }
    };
  }

  _Statement _whileLoop() {
    final line = _advance().line;
    keywordsUsed.add('while');
    _expect('(');
    final condition = _condition();
    _expect(')');
    final body = _statement();
    return () {
      while (condition.asBool) {
        _robot.countIteration(line);
        body();
      }
    };
  }

  _Statement _ifElse() {
    _advance();
    keywordsUsed.add('if');
    _expect('(');
    final condition = _condition();
    _expect(')');
    final whenTrue = _statement();
    final whenFalse = _accept('else') ? _statement() : () {};
    return () => condition.asBool ? whenTrue() : whenFalse();
  }

  _Statement _declarationOrSimple() => _isNext('int') || _isNext('boolean')
      ? _declaration()
      : _simpleStatement();

  _Statement _declaration() {
    final type = _advance().text == 'int' ? _Type.integer : _Type.boolean;
    final name = _advance();
    if (name.kind != _Kind.name || _reserved.contains(name.text)) {
      throw _JavaError(
        name.line,
        "Expected a variable name, not '${name.text}'",
      );
    }
    if (_scopes.any((scope) => scope.containsKey(name.text))) {
      throw _JavaError(name.line, "Variable '${name.text}' is already defined");
    }
    if (!_isNext('=')) {
      throw _JavaError(
        name.line,
        "Give '${name.text}' a starting value, such as "
        "${type.label} ${name.text} = ${type == _Type.integer ? '0' : 'true'};",
      );
    }
    _expect('=');
    final initial = _expression();
    _requireType(initial, type, name.line);
    final variable = _Variable(type);
    _scopes.last[name.text] = variable;
    return () => variable.value = initial.value();
  }

  /// A move, an assignment, `x++` or `++x`.
  _Statement _simpleStatement() {
    if (_isNext('++') || _isNext('--')) {
      final change = _advance().text == '++' ? 1 : -1;
      final name = _advance();
      return _addTo(name, () => change);
    }

    final name = _advance();
    if (name.kind != _Kind.name) {
      throw _JavaError(name.line, "Unexpected '${name.text}'");
    }
    if (name.text == 'move') return _moveStatement(name.line);
    if (_isNext('(') || _isNext('.')) throw _unknownName(name);

    final operator = _advance();
    switch (operator.text) {
      case '++':
        return _addTo(name, () => 1);
      case '--':
        return _addTo(name, () => -1);
      case '+=' || '-=':
        final amount = _expression();
        _requireType(amount, _Type.integer, operator.line);
        return _addTo(
          name,
          operator.text == '+=' ? () => amount.asInt : () => -amount.asInt,
        );
      case '=':
        final variable = _lookUp(name);
        final value = _expression();
        _requireType(value, variable.type, operator.line);
        return () => variable.value = value.value();
      default:
        _lookUp(name);
        throw _JavaError(name.line, "'${name.text}' alone is not a statement");
    }
  }

  _Statement _addTo(_Token name, int Function() amount) {
    final variable = _lookUp(name);
    if (variable.type != _Type.integer) {
      throw _JavaError(name.line, "'${name.text}' is a boolean, not a number");
    }
    return () =>
        variable.value = _wrapToInt32((variable.value as int) + amount());
  }

  _Statement _moveStatement(int line) {
    final method = _methodName();
    final direction = _directionFor(method.text, prefix: '');
    if (direction != null) {
      moveCalls++;
      return () => _robot.move(line, direction);
    }
    if (_directionFor(method.text, prefix: 'canGo') != null) return () {};
    throw _unknownMethod(method);
  }

  // --- expressions, lowest precedence first ---

  _Expression _condition() {
    final line = _peek.line;
    final condition = _expression();
    _requireType(condition, _Type.boolean, line);
    return condition;
  }

  _Expression _expression() => _logical(
    '||',
    () => _logical('&&', _equality, (left, right) => left() && right()),
    (left, right) => left() || right(),
  );

  _Expression _logical(
    String operator,
    _Expression Function() operand,
    bool Function(bool Function() left, bool Function() right) combine,
  ) {
    var left = operand();
    while (_isNext(operator)) {
      final line = _advance().line;
      final first = left;
      final second = operand();
      _requireType(first, _Type.boolean, line);
      _requireType(second, _Type.boolean, line);
      left = _Expression(
        _Type.boolean,
        () => combine(() => first.asBool, () => second.asBool),
      );
    }
    return left;
  }

  _Expression _equality() {
    var left = _comparison();
    while (_isNext('==') || _isNext('!=')) {
      final operator = _advance();
      final first = left;
      final second = _comparison();
      _requireType(second, first.type, operator.line);
      left = _Expression(
        _Type.boolean,
        operator.text == '=='
            ? () => first.value() == second.value()
            : () => first.value() != second.value(),
      );
    }
    return left;
  }

  _Expression _comparison() {
    final left = _sum();
    if (!const {'<', '<=', '>', '>='}.contains(_peek.text)) return left;
    final operator = _advance();
    final right = _sum();
    _requireType(left, _Type.integer, operator.line);
    _requireType(right, _Type.integer, operator.line);
    return _Expression(_Type.boolean, switch (operator.text) {
      '<' => () => left.asInt < right.asInt,
      '<=' => () => left.asInt <= right.asInt,
      '>' => () => left.asInt > right.asInt,
      _ => () => left.asInt >= right.asInt,
    });
  }

  _Expression _sum() => _arithmetic(const {'+', '-'}, _product);

  _Expression _product() => _arithmetic(const {'*', '/', '%'}, _unary);

  _Expression _arithmetic(
    Set<String> operators,
    _Expression Function() operand,
  ) {
    var left = operand();
    while (operators.contains(_peek.text)) {
      final operator = _advance();
      final first = left;
      final second = operand();
      _requireType(first, _Type.integer, operator.line);
      _requireType(second, _Type.integer, operator.line);
      left = _Expression(
        _Type.integer,
        () => _calculate(operator, first.asInt, second.asInt),
      );
    }
    return left;
  }

  static int _calculate(_Token operator, int left, int right) {
    if (right == 0 && (operator.text == '/' || operator.text == '%')) {
      throw _JavaError(operator.line, 'ArithmeticException: / by zero');
    }
    return _wrapToInt32(switch (operator.text) {
      '+' => left + right,
      '-' => left - right,
      '*' => left * right,
      '/' => left ~/ right,
      _ => left.remainder(right),
    });
  }

  _Expression _unary() {
    if (_isNext('!')) {
      final line = _advance().line;
      final operand = _unary();
      _requireType(operand, _Type.boolean, line);
      return _Expression(_Type.boolean, () => !operand.asBool);
    }
    if (_isNext('-')) {
      final line = _advance().line;
      final operand = _unary();
      _requireType(operand, _Type.integer, line);
      return _Expression(_Type.integer, () => _wrapToInt32(-operand.asInt));
    }
    return _primary();
  }

  _Expression _primary() {
    final token = _advance();
    if (token.kind == _Kind.integer) {
      final value = int.tryParse(token.text);
      if (value == null || value > 2147483647) {
        throw _JavaError(token.line, 'Integer number too large: ${token.text}');
      }
      return _Expression(_Type.integer, () => value);
    }
    if (token.text == '(') {
      final inner = _expression();
      _expect(')');
      return inner;
    }
    if (token.text == 'true' || token.text == 'false') {
      final value = token.text == 'true';
      return _Expression(_Type.boolean, () => value);
    }
    if (token.text == 'move') return _sensor();
    if (token.kind == _Kind.name) {
      if (_isNext('(') || _isNext('.')) throw _unknownName(token);
      final variable = _lookUp(token);
      return _Expression(variable.type, () => variable.value);
    }
    throw _JavaError(token.line, "Expected a value, found '${token.text}'");
  }

  _Expression _sensor() {
    final method = _methodName();
    final direction = _directionFor(method.text, prefix: 'canGo');
    if (direction != null) {
      return _Expression(_Type.boolean, () => _robot.canGo(direction));
    }
    if (_directionFor(method.text, prefix: '') != null) {
      throw _JavaError(
        method.line,
        'move.${method.text}() moves the robot and gives no value back. '
        'Did you mean a sensor such as move.canGoRight()?',
      );
    }
    throw _unknownMethod(method);
  }

  // --- names ---

  /// Reads `.method()` after `move`.
  _Token _methodName() {
    _expect('.');
    final method = _advance();
    _expect('(');
    _expect(')');
    return method;
  }

  /// `right` and `canGoRight` both map to `Right`. Matching is
  /// case-sensitive, as it is in Java.
  static String? _directionFor(String method, {required String prefix}) {
    for (final direction in _Robot.directions.keys) {
      final name = prefix.isEmpty
          ? direction.toLowerCase()
          : '$prefix$direction';
      if (method == name) return direction;
    }
    return null;
  }

  _Variable _lookUp(_Token name) {
    for (final scope in _scopes.reversed) {
      final variable = scope[name.text];
      if (variable != null) return variable;
    }
    throw _unknownName(name);
  }

  _JavaError _unknownName(_Token name) =>
      _JavaError(name.line, "Cannot find symbol '${name.text}'");

  _JavaError _unknownMethod(_Token method) => _JavaError(
    method.line,
    "Cannot find method 'move.${method.text}()'. Use right, left, up or down, "
    'or a sensor such as canGoRight.',
  );

  void _requireType(_Expression expression, _Type expected, int line) {
    if (expression.type == expected) return;
    throw _JavaError(
      line,
      'Incompatible types: expected ${expected.label}, '
      'found ${expression.type.label}',
    );
  }
}

/// Java's `int` is 32 bits wide and wraps around on overflow.
int _wrapToInt32(int value) => value.toSigned(32);
