import 'dart:async';

import 'package:flutter/foundation.dart';

import '../curriculum/curriculum_module.dart';
import '../timer/game_timer_controller.dart';
import 'hint_service.dart';
import 'module_activity.dart';

/// Whatever a learner does to unlock a hint, such as watching an ad. Calls
/// exactly one of the two callbacks.
typedef HintGate =
    void Function({
      required VoidCallback onGranted,
      required VoidCallback onCancelled,
    });

/// Called when a level is solved, with what its score depends on.
typedef WinCallback =
    Future<void> Function({
      required int linesUsed,
      required int executionMs,
      String? sourceCode,
    });

class LevelHint {
  final String title;
  final String message;

  /// False for the hint that ships with the lesson.
  final bool isAi;

  const LevelHint({
    required this.title,
    required this.message,
    required this.isAi,
  });
}

/// One visit to a level: its clock, its failed runs and its hints. All five
/// game screens share this, so hints and statistics work the same in each.
class LevelSession extends ChangeNotifier {
  static const int maxHints = 3;

  final CurriculumModule module;

  /// Runs while the level is on screen, and stops for ads.
  final GameTimerController timer = GameTimerController();

  /// Whether the learner had already cleared this level before this visit.
  final bool isReplay;

  final ModuleActivity? _earlier;
  final HintGate _unlockHint;
  final HintService _hintService;
  final DateTime _openedAt = DateTime.now();

  final List<LevelHint> _hints = [];
  int _failedRuns = 0;
  int _lessonHints = 0;
  DateTime? _solvedAt;
  bool _waitingForUnlock = false;
  bool _loadingHint = false;
  bool _outOfHints = false;
  bool _inBackground = false;
  bool _disposed = false;

  /// [earlier] holds the counts from previous visits. Replays count for
  /// nothing.
  LevelSession({
    required this.module,
    required HintGate unlockHint,
    ModuleActivity? earlier,
    this.isReplay = false,
    HintService? hintService,
  }) : _earlier = earlier,
       _unlockHint = unlockHint,
       _hintService = hintService ?? HintService() {
    timer.start();
  }

  int get elapsedMs => timer.elapsedSeconds.value * 1000;

  /// The hints unlocked so far, from broad to focused.
  List<LevelHint> get hints => List.unmodifiable(_hints);

  bool get isLoadingHint => _loadingHint;

  bool get hasHintsLeft => !_outOfHints && _hints.length < maxHints;

  bool get canGetHint => hasHintsLeft && !_waitingForUnlock && !_loadingHint;

  /// Counts for this module over all visits, or null if it was cleared before
  /// the app kept them.
  ModuleActivity? get activity {
    if (isReplay) return _earlier;
    final earlier = _earlier ?? const ModuleActivity();
    return ModuleActivity(
      sessions: earlier.sessions + 1,
      failedRuns: earlier.failedRuns + _failedRuns,
      aiHints: earlier.aiHints + _hints.where((hint) => hint.isAi).length,
      lessonHints: earlier.lessonHints + _lessonHints,
      activeMs: earlier.activeMs + elapsedMs,
      startedAt: earlier.startedAt ?? _openedAt,
      solvedAt: _solvedAt,
    );
  }

  void recordFailedRun() => _failedRuns++;

  /// For hints that a level shows by itself, without unlocking them here.
  void recordLessonHints([int count = 1]) => _lessonHints += count;

  void markSolved() {
    _solvedAt ??= DateTime.now();
    _updateTimer();
  }

  /// Stops the clock while the app is out of sight.
  set inBackground(bool value) {
    _inBackground = value;
    _updateTimer();
  }

  /// Unlocks the next hint about [currentWork], which is read once the hint
  /// is unlocked. Falls back to the lesson's own hint when the tutor cannot
  /// be reached. After that there is nothing more to unlock.
  void getHint(String Function() currentWork) {
    if (!canGetHint) return;
    _waitingForUnlock = true;
    _update();
    _unlockHint(
      onGranted: () {
        if (_disposed) return;
        _waitingForUnlock = false;
        _loadingHint = true;
        _update();
        unawaited(_loadHint(currentWork()));
      },
      onCancelled: () {
        _waitingForUnlock = false;
        _update();
      },
    );
  }

  Future<void> _loadHint(String currentWork) async {
    final hint = await _hintService.fetchSocraticHint(
      moduleId: module.id,
      currentCode: currentWork,
      attemptCount: _failedRuns + (isReplay ? 0 : _earlier?.failedRuns ?? 0),
      previousHints: [for (final hint in _hints) hint.message],
    );
    if (hint != null) {
      _hints.add(
        LevelHint(title: hint.hintTitle, message: hint.hintMessage, isAi: true),
      );
    } else {
      _hints.add(
        LevelHint(title: 'Lesson hint', message: module.hint, isAi: false),
      );
      _lessonHints++;
      _outOfHints = true;
    }
    _loadingHint = false;
    _update();
  }

  void _update() {
    if (_disposed) return;
    _updateTimer();
    notifyListeners();
  }

  void _updateTimer() {
    if (_disposed) return;
    if (_waitingForUnlock || _inBackground || _solvedAt != null) {
      timer.stop();
    } else {
      timer.start();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    timer.dispose();
    super.dispose();
  }
}
