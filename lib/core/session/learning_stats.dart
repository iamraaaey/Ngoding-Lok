import 'module_activity.dart';
import 'user_session.dart';

/// Completion, retries, time and hints over a set of levels. The performance
/// report and its PDF show these for everything a learner started, and compare
/// the levels with hints to the ones without.
class LearningStats {
  /// Levels with at least one run or hint.
  final List<ModuleActivity> started;

  /// Levels that were cleared before the app kept these numbers. They are not
  /// part of anything below.
  final int untracked;

  const LearningStats(this.started, {this.untracked = 0});

  factory LearningStats.of(UserSession user) {
    bool isTracked(String id) => user.moduleActivity[id]?.isSolved ?? false;
    return LearningStats([
      for (final activity in user.moduleActivity.values)
        if (activity.isAttempted) activity,
    ], untracked: user.completedModuleIds.where((id) => !isTracked(id)).length);
  }

  Iterable<ModuleActivity> get _solved =>
      started.where((each) => each.isSolved);

  int get solvedCount => _solved.length;

  /// The share of started levels that was solved. Like the other averages,
  /// this is null as long as there is nothing to average.
  double? get completionRate =>
      started.isEmpty ? null : solvedCount / started.length;

  /// Failed runs per solved level.
  double? get averageRetries => _solved.isEmpty
      ? null
      : _solved.fold(0, (sum, each) => sum + each.failedRuns) / solvedCount;

  /// A median, because one level that was left open for an hour would spoil an
  /// average.
  int? get medianSolveMs {
    final times = [for (final each in _solved) each.activeMs]..sort();
    if (times.isEmpty) return null;
    final middle = times.length ~/ 2;
    return times.length.isOdd
        ? times[middle]
        : (times[middle - 1] + times[middle]) ~/ 2;
  }

  /// The share of solved levels that took no hint.
  double? get independentRate =>
      _solved.isEmpty ? null : withoutHints.solvedCount / solvedCount;

  int get aiHints => started.fold(0, (sum, each) => sum + each.aiHints);

  int get lessonHints => started.fold(0, (sum, each) => sum + each.lessonHints);

  LearningStats get withHints =>
      LearningStats([...started.where((each) => each.hints > 0)]);

  LearningStats get withoutHints =>
      LearningStats([...started.where((each) => each.hints == 0)]);
}

/// '67%', or '--' when there is nothing to show.
String formatPercent(double? ratio) =>
    ratio == null ? '--' : '${(ratio * 100).round()}%';

/// '850ms', '42.5s' or '3m 05s', or '--' when there is nothing to show.
String formatDuration(int? milliseconds) {
  if (milliseconds == null || milliseconds <= 0) return '--';
  if (milliseconds < 1000) return '${milliseconds}ms';
  if (milliseconds < 60000) {
    return '${(milliseconds / 1000).toStringAsFixed(1)}s';
  }
  final seconds = milliseconds ~/ 1000;
  return '${seconds ~/ 60}m ${(seconds % 60).toString().padLeft(2, '0')}s';
}
