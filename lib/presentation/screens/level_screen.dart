import 'package:flutter/material.dart';

import '../../core/curriculum/curriculum_module.dart';
import '../../core/curriculum/module_type.dart';
import '../../core/cybersecurity/cyber_room.dart';
import '../../core/session/level_session.dart';
import '../../core/session/module_activity.dart';
import '../../core/session/user_session.dart';
import 'arduino_simulator_screen.dart';
import 'cybersecurity_room_screen.dart';
import 'grid_game_screen.dart';
import 'rocket_game_screen.dart';
import 'sql_game_screen.dart';

/// A solved level.
class LevelResult {
  final CurriculumModule module;
  final int linesUsed;
  final int executionMs;
  final String? sourceCode;

  /// What it took, over all visits. Null for a level that was first cleared
  /// before the app kept these numbers.
  final ModuleActivity? activity;

  const LevelResult({
    required this.module,
    required this.linesUsed,
    required this.executionMs,
    required this.sourceCode,
    required this.activity,
  });
}

/// One visit to a level. Picks the game for the module's type, and owns the
/// clock, the hints and the statistics that all games share.
class LevelScreen extends StatefulWidget {
  final CurriculumModule module;
  final UserSession user;
  final HintGate unlockHint;
  final Future<void> Function(LevelResult result) onWin;

  /// Gets the numbers of a level that is not solved yet, when the learner
  /// leaves it or the app goes out of sight.
  final ValueChanged<ModuleActivity> onActivity;
  final ValueChanged<CyberRoomProgress> onRoomProgress;
  final ValueChanged<String> onBadgeAwarded;
  final VoidCallback onBack;

  const LevelScreen({
    super.key,
    required this.module,
    required this.user,
    required this.unlockHint,
    required this.onWin,
    required this.onActivity,
    required this.onRoomProgress,
    required this.onBadgeAwarded,
    required this.onBack,
  });

  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  late final LevelSession _session;
  late final CyberRoomProgress? _roomProgress;
  late final AppLifecycleListener _lifecycle;

  /// Solved or left. The screen stays up for a moment after that, and a run
  /// that is still playing must not count any more.
  bool _isOver = false;

  @override
  void initState() {
    super.initState();
    final id = widget.module.id;
    _session = LevelSession(
      module: widget.module,
      unlockHint: widget.unlockHint,
      earlier: widget.user.moduleActivity[id],
      isReplay: widget.user.completedModuleIds.contains(id),
    );
    // A replay starts the room over.
    _roomProgress = _session.isReplay
        ? null
        : widget.user.cyberRoomProgress[id];
    // Not onInactive: that also fires when a click goes to the simulator.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _session.inBackground = true;
        _reportActivity();
      },
      onShow: () => _session.inBackground = false,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _session.dispose();
    super.dispose();
  }

  void _reportActivity() {
    if (_isOver || _session.isReplay) return;
    widget.onActivity(_session.activity!);
  }

  void _leave() {
    _reportActivity();
    _isOver = true;
    widget.onBack();
  }

  Future<void> _win({
    required int linesUsed,
    required int executionMs,
    String? sourceCode,
  }) async {
    if (_isOver) return;
    _isOver = true;
    _session.markSolved();
    await widget.onWin(
      LevelResult(
        module: widget.module,
        linesUsed: linesUsed,
        executionMs: executionMs,
        sourceCode: sourceCode,
        activity: _session.activity,
      ),
    );
  }

  void _saveRoom(CyberRoomProgress progress) {
    if (!_session.isReplay) widget.onRoomProgress(progress);
  }

  @override
  Widget build(BuildContext context) => switch (widget.module.type) {
    ModuleType.logicGrid => GridGameScreen(
      session: _session,
      onWin: _win,
      onBack: _leave,
    ),
    ModuleType.sqlTerminal => SqlGameScreen(
      session: _session,
      onWin: _win,
      onBack: _leave,
    ),
    ModuleType.rocketFlight => RocketGameScreen(
      session: _session,
      onWin: _win,
      onBack: _leave,
    ),
    ModuleType.cybersecurityRoom => CybersecurityRoomScreen(
      session: _session,
      onWin: _win,
      onBack: _leave,
      savedProgress: _roomProgress,
      onProgressChanged: _saveRoom,
      onBadgeAwarded: widget.onBadgeAwarded,
    ),
    ModuleType.arduinoSimulator => ArduinoSimulatorScreen(
      session: _session,
      onWin: _win,
      onBack: _leave,
    ),
  };
}
