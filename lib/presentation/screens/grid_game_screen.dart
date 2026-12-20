import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/curriculum/curriculum_module.dart';
import '../../core/curriculum/language_track.dart';
import '../../core/curriculum/module_config.dart';
import '../../core/interpreter/java_interpreter.dart';
import '../../core/interpreter/lexer.dart';
import '../../core/interpreter/parser.dart';
import '../../core/session/api_service.dart';
import '../../core/session/level_session.dart';
import '../../core/state/game_state.dart';
import '../theme/landing_tokens.dart';
import '../widgets/code_editor.dart';
import '../widgets/console_log.dart';
import '../widgets/game_canvas.dart';
import '../widgets/game_header.dart';
import '../widgets/hint_banner.dart';
import '../widgets/landing/landing_surface.dart';

/// Logic-grid gameplay screen: turns the code into a queue of steps and plays
/// them on the game canvas and console log, one tick at a time. Java levels
/// run in the [JavaInterpreter]; the others are plain lists of moves.
class GridGameScreen extends StatefulWidget {
  final LevelSession session;
  final WinCallback onWin;
  final VoidCallback onBack;

  const GridGameScreen({
    super.key,
    required this.session,
    required this.onWin,
    required this.onBack,
  });

  @override
  State<GridGameScreen> createState() => _GridGameScreenState();
}

class _GridGameScreenState extends State<GridGameScreen> {
  late final CurriculumModule _module = widget.session.module;
  late final LogicGridConfig _config = _module.config as LogicGridConfig;
  late final TextEditingController _codeController = TextEditingController(
    text: _module.initialCode,
  );
  final List<String> _consoleLogs = [];

  late GameState _state = _startState;
  bool _isSyncing = false;

  GameState get _startState => GameState(
    playerX: _config.playerX,
    playerY: _config.playerY,
    targetX: _config.targetX,
    targetY: _config.targetY,
    gridSize: _config.gridSize,
    walls: _config.walls,
  );

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  List<ExecutionStep> _interpret(String source) =>
      _module.track == LanguageTrack.java
      ? JavaInterpreter(_config).run(source)
      : Parser(gridSize: _config.gridSize).run(
          Lexer().tokenize(source),
          startX: _config.playerX,
          startY: _config.playerY,
          targetX: _config.targetX,
          targetY: _config.targetY,
        );

  /// Loops can take many steps. Those play faster, so that the longest run
  /// still ends within ten seconds.
  static Duration _tickFor(int stepCount) => Duration(
    milliseconds: stepCount <= 10 ? 600 : math.max(80, 6000 ~/ stepCount),
  );

  Future<void> _executeCode() async {
    if (_state.isExecuting) return;

    final source = _codeController.text;
    final steps = _interpret(source);
    setState(() {
      _consoleLogs
        ..clear()
        ..add('Starting execution loop...');
      _state = _startState.copyWith(isExecuting: true);
    });

    for (final step in steps) {
      setState(() => _state = _state.copyWith(activeLineIndex: step.line - 1));
      await Future<void>.delayed(_tickFor(steps.length));
      if (!mounted) return;
      setState(() => _show(step));
    }

    final solved = _state.goalReached;
    setState(() {
      if (steps.isEmpty || steps.last.result == ExecutionResultType.moved) {
        _consoleLogs.add(
          'Program ended at (${_state.playerX}, ${_state.playerY}). '
          'The flag is at (${_state.targetX}, ${_state.targetY}).',
        );
      }
      _state = _state.copyWith(isExecuting: false, activeLineIndex: -1);
      _isSyncing = solved;
    });
    if (!solved) {
      widget.session.recordFailedRun();
      return;
    }
    await widget.onWin(
      linesUsed: ApiService.countLines(source),
      executionMs: widget.session.elapsedMs,
      sourceCode: source,
    );
  }

  void _show(ExecutionStep step) {
    switch (step.result) {
      case ExecutionResultType.moved:
        _state = _state.copyWith(playerX: step.x, playerY: step.y);
        _consoleLogs.add('Line ${step.line}: Moved to (${step.x}, ${step.y})');
      case ExecutionResultType.goalReached:
        _state = _state.copyWith(
          playerX: step.x,
          playerY: step.y,
          goalReached: true,
        );
        _consoleLogs.add('Success! Goal reached successfully.');
      case ExecutionResultType.outOfBounds:
      case ExecutionResultType.syntaxError:
        _consoleLogs.add('Line ${step.line}: Error - ${step.detail}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LandingTokens.voidBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const CinematicBackdrop(),
          SafeArea(
            child: Column(
              children: [
                GameHeader(
                  title: _module.title,
                  icon: Icons.videogame_asset,
                  session: widget.session,
                  currentWork: () => _codeController.text,
                  isExecuting: _state.isExecuting,
                  isSyncing: _isSyncing,
                  onBack: widget.onBack,
                  onRun: _executeCode,
                ),
                HintBanner(session: widget.session),
                Expanded(flex: 3, child: GameCanvas(state: _state)),
                Expanded(
                  flex: 2,
                  child: CodeEditor(
                    controller: _codeController,
                    activeLineIndex: _state.activeLineIndex,
                  ),
                ),
                ConsoleLog(logs: _consoleLogs),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
