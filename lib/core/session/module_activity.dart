/// What it took a learner to clear one module for the first time.
///
/// Counting stops at the first clear, so replays do not change the numbers.
/// The performance report and the evaluation export are built from this.
class ModuleActivity {
  /// How often the level was opened.
  final int sessions;

  /// Runs and answers that did not solve the level.
  final int failedRuns;

  /// Hints written by the AI tutor.
  final int aiHints;

  /// Hints that ship with the lesson.
  final int lessonHints;

  /// Time spent in the level, without ads and time in the background.
  final int activeMs;

  final DateTime? startedAt;
  final DateTime? solvedAt;

  const ModuleActivity({
    this.sessions = 0,
    this.failedRuns = 0,
    this.aiHints = 0,
    this.lessonHints = 0,
    this.activeMs = 0,
    this.startedAt,
    this.solvedAt,
  });

  int get hints => aiHints + lessonHints;

  bool get isSolved => solvedAt != null;

  /// Opening a level and leaving again is not an attempt.
  bool get isAttempted => isSolved || failedRuns > 0 || hints > 0;

  /// Whether this is a later state of the same visits than [other].
  bool isAheadOf(ModuleActivity? other) =>
      other == null ||
      (!other.isSolved &&
          (isSolved ||
              sessions > other.sessions ||
              activeMs > other.activeMs ||
              failedRuns + hints > other.failedRuns + other.hints));

  Map<String, dynamic> toMap() => {
    'sessions': sessions,
    'failedRuns': failedRuns,
    'aiHints': aiHints,
    'lessonHints': lessonHints,
    'activeMs': activeMs,
    'startedAt': startedAt?.toUtc().toIso8601String(),
    'solvedAt': solvedAt?.toUtc().toIso8601String(),
  };

  factory ModuleActivity.fromMap(Object? raw) {
    final data = raw is Map ? raw : const {};
    int count(String key) => switch (data[key]) {
      final num value => value.toInt(),
      _ => 0,
    };
    DateTime? date(String key) => switch (data[key]) {
      final String value => DateTime.tryParse(value)?.toLocal(),
      _ => null,
    };
    return ModuleActivity(
      sessions: count('sessions'),
      failedRuns: count('failedRuns'),
      aiHints: count('aiHints'),
      lessonHints: count('lessonHints'),
      activeMs: count('activeMs'),
      startedAt: date('startedAt'),
      solvedAt: date('solvedAt'),
    );
  }

  static Map<String, ModuleActivity> mapFrom(Object? raw) => {
    if (raw is Map)
      for (final entry in raw.entries)
        '${entry.key}': ModuleActivity.fromMap(entry.value),
  };
}
