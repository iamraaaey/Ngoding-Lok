import 'package:flutter/material.dart';
import '../../core/curriculum/curriculum_module.dart';
import '../../core/curriculum/module_config.dart';
import '../../core/interpreter/rocket_lexer.dart';
import '../../core/interpreter/rocket_parser.dart';
import '../../core/session/api_service.dart';
import '../../core/session/level_session.dart';
import '../../core/state/rocket_state.dart';
import '../theme/landing_tokens.dart';
import '../widgets/altitude_gauge.dart';
import '../widgets/code_editor.dart';
import '../widgets/console_log.dart';
import '../widgets/game_header.dart';
import '../widgets/hint_banner.dart';
import '../widgets/landing/landing_surface.dart';

/// Rocket-flight gameplay screen: tokenizes/parses the launch script and
/// steps through the resulting [RocketStep] queue against [RocketState],
/// mirroring [GridGameScreen]'s execution-loop shape.
class RocketGameScreen extends StatefulWidget {
  final LevelSession session;
  final WinCallback onWin;
  final VoidCallback onBack;

  const RocketGameScreen({
    super.key,
    required this.session,
    required this.onWin,
    required this.onBack,
  });

  @override
  State<RocketGameScreen> createState() => _RocketGameScreenState();
}

class _RocketGameScreenState extends State<RocketGameScreen> {
  late final CurriculumModule _module = widget.session.module;
  late final TextEditingController _codeController = TextEditingController(
    text: _module.initialCode,
  );
  final List<String> _consoleLogs = [];

  late RocketState _state = RocketState(
    targetAltitude: (_module.config as RocketFlightConfig).targetAltitude,
  );
  bool _isSyncing = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _executeCode() async {
    if (_state.isExecuting) return;

    final source = _codeController.text;
    final steps = RocketParser(
      targetAltitude: _state.targetAltitude,
    ).run(RocketLexer().tokenize(source));
    setState(() {
      _consoleLogs
        ..clear()
        ..add('Initiating Launch Sequence...');
      _state = _state.reset().copyWith(isExecuting: true);
    });

    for (final step in steps) {
      setState(() => _state = _state.copyWith(activeLineIndex: step.line - 1));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      setState(() => _show(step));
    }

    final solved = _state.goalReached;
    setState(() {
      if (!solved && _state.engineStarted) {
        _consoleLogs.add(
          'Altitude ${_state.altitude}m of ${_state.targetAltitude}m.',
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

  void _show(RocketStep step) {
    switch (step.result) {
      case RocketResultType.preflightOk:
        _state = _state.copyWith(preflightDone: true);
        _consoleLogs.add('Preflight checks passed.');
      case RocketResultType.engineStarted:
        _state = _state.copyWith(engineStarted: true);
        _consoleLogs.add('Main engines ignited.');
      case RocketResultType.throttled:
        _state = _state.copyWith(altitude: step.altitude);
        _consoleLogs.add(
          'Line ${step.line}: Thrust applied. Altitude ${step.altitude}m',
        );
      case RocketResultType.exploded:
        _state = _state.copyWith(exploded: true, altitude: step.altitude);
        _consoleLogs.add('CATASTROPHIC FAILURE: ${step.detail}');
      case RocketResultType.invalidThrottle:
      case RocketResultType.syntaxError:
        _consoleLogs.add('Line ${step.line}: Error - ${step.detail}');
      case RocketResultType.goalReached:
        _state = _state.copyWith(altitude: step.altitude, goalReached: true);
        _consoleLogs.add('ORBIT REACHED. Mission Success!');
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
                  icon: Icons.rocket_launch,
                  session: widget.session,
                  currentWork: () => _codeController.text,
                  isExecuting: _state.isExecuting,
                  isSyncing: _isSyncing,
                  onBack: widget.onBack,
                  onRun: _executeCode,
                ),
                HintBanner(session: widget.session),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: AltitudeGauge(state: _state),
                ),
                Expanded(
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
