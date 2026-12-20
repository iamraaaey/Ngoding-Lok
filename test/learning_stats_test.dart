import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/session/learning_stats.dart';
import 'package:ngecode_juh/core/session/module_activity.dart';
import 'package:ngecode_juh/core/session/user_session.dart';

void main() {
  final day = DateTime(2026, 12, 1);

  UserSession learner(
    Map<String, ModuleActivity> activity, {
    List<String> completed = const [],
  }) => UserSession(
    email: 'aina@example.com',
    completedModuleIds: completed,
    moduleActivity: activity,
  );

  final stats = LearningStats.of(
    learner(
      {
        // Alone, on the first run.
        'm1': ModuleActivity(sessions: 1, activeMs: 60000, solvedAt: day),
        // Alone, after two failed runs.
        'm4': ModuleActivity(
          sessions: 2,
          failedRuns: 2,
          activeMs: 120000,
          solvedAt: day,
        ),
        // With help.
        'm5': ModuleActivity(
          sessions: 1,
          failedRuns: 4,
          aiHints: 2,
          lessonHints: 1,
          activeMs: 600000,
          solvedAt: day,
        ),
        // Tried, but not solved.
        'm7': const ModuleActivity(
          sessions: 1,
          failedRuns: 3,
          aiHints: 1,
          activeMs: 90000,
        ),
        // Only looked at.
        'm8': const ModuleActivity(sessions: 1, activeMs: 5000),
      },
      completed: ['m1', 'm3', 'm4', 'm5'],
    ),
  );

  test('counts levels that were tried, not the ones only looked at', () {
    expect(stats.started, hasLength(4));
    expect(stats.solvedCount, 3);
    expect(stats.completionRate, 0.75);
  });

  test('retries and time come from solved levels', () {
    expect(stats.averageRetries, 2);
    expect(stats.medianSolveMs, 120000);
  });

  test('compares levels with and without hints', () {
    expect(stats.aiHints, 3);
    expect(stats.lessonHints, 1);
    expect(stats.independentRate, closeTo(2 / 3, 0.001));

    expect(stats.withHints.started, hasLength(2));
    expect(stats.withHints.solvedCount, 1);
    expect(stats.withHints.averageRetries, 4);

    expect(stats.withoutHints.started, hasLength(2));
    expect(stats.withoutHints.averageRetries, 1);
    // The middle between two levels.
    expect(stats.withoutHints.medianSolveMs, 90000);
  });

  test('tells how many clears it does not know about', () {
    expect(stats.untracked, 1);
  });

  test('has no averages before the first level', () {
    final empty = LearningStats.of(learner(const {}));
    expect(empty.completionRate, isNull);
    expect(empty.averageRetries, isNull);
    expect(empty.medianSolveMs, isNull);
    expect(empty.independentRate, isNull);
  });

  test('formats times and shares', () {
    expect(formatDuration(null), '--');
    expect(formatDuration(850), '850ms');
    expect(formatDuration(42500), '42.5s');
    expect(formatDuration(185000), '3m 05s');
    expect(formatPercent(null), '--');
    expect(formatPercent(2 / 3), '67%');
  });
}
