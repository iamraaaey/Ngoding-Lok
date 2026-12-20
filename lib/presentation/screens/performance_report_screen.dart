import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/curriculum/curriculum.dart';
import '../../core/curriculum/curriculum_module.dart';
import '../../core/curriculum/language_track.dart';
import '../../core/session/learning_stats.dart';
import '../../core/session/module_performance.dart';
import '../../core/session/progression.dart';
import '../../core/session/user_session.dart';
import '../../core/social/achievement.dart';
import '../../core/social/performance_report_pdf.dart';
import '../../data/repositories/user_repository.dart';
import '../theme/landing_tokens.dart';
import '../theme/noir_skin.dart';
import '../widgets/landing/landing_surface.dart';

/// Account-owned learning analytics. The view keeps its displayed snapshot in
/// step with account activity from another tab or device while it is open.
class PerformanceReportScreen extends StatefulWidget {
  final UserSession user;
  final String? uid;
  final UserRepository? repository;
  final VoidCallback onBack;

  const PerformanceReportScreen({
    super.key,
    required this.user,
    required this.uid,
    required this.repository,
    required this.onBack,
  });

  @override
  State<PerformanceReportScreen> createState() =>
      _PerformanceReportScreenState();
}

class _PerformanceReportScreenState extends State<PerformanceReportScreen> {
  late UserSession _reportUser;
  StreamSubscription<UserSession?>? _accountSubscription;
  bool _refreshing = false;
  bool _remoteLoaded = false;
  bool _exportingPdf = false;
  String? _syncError;

  @override
  void initState() {
    super.initState();
    _reportUser = widget.user;
    _subscribeToAccountUpdates();
    _refreshReportData();
  }

  @override
  void didUpdateWidget(covariant PerformanceReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user) {
      _reportUser = widget.user;
    }
    if (oldWidget.uid != widget.uid ||
        oldWidget.repository != widget.repository) {
      _subscribeToAccountUpdates();
      _refreshReportData();
    }
  }

  void _subscribeToAccountUpdates() {
    _accountSubscription?.cancel();
    _accountSubscription = null;

    final uid = widget.uid;
    final repository = widget.repository;
    if (uid == null || repository == null) return;

    _accountSubscription = repository
        .streamUserFromFirestore(uid)
        .listen(
          (account) {
            if (!mounted || widget.uid != uid || account == null) return;
            setState(() {
              _reportUser = account;
              _remoteLoaded = true;
              _syncError = null;
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!mounted || widget.uid != uid) return;
            setState(
              () => _syncError = 'Live updates are temporarily unavailable.',
            );
          },
        );
  }

  Future<void> _refreshReportData() async {
    final uid = widget.uid;
    final repository = widget.repository;
    if (uid == null || repository == null) return;

    if (mounted) {
      setState(() {
        _refreshing = true;
        _syncError = null;
      });
    }

    try {
      final account = await repository.fetchUserFromFirestore(uid);
      if (!mounted || widget.uid != uid || account == null) return;
      setState(() {
        _reportUser = account;
        _remoteLoaded = true;
      });
    } catch (_) {
      if (mounted && widget.uid == uid) {
        setState(() => _syncError = 'Could not refresh the latest activity.');
      }
    } finally {
      if (mounted && widget.uid == uid) {
        setState(() => _refreshing = false);
      }
    }
  }

  Future<void> _exportToPdf() async {
    if (_exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      final shared = await PerformanceReportPdf.download(_reportUser);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            shared
                ? 'Performance report is ready to save.'
                : 'Performance report export was canceled.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not export the performance report. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  @override
  void dispose() {
    _accountSubscription?.cancel();
    super.dispose();
  }

  List<CurriculumModule> get _completedModules {
    final modules = Curriculum.sortedModules
        .where((module) => _reportUser.completedModuleIds.contains(module.id))
        .toList();
    modules.sort((a, b) {
      final aDate = _reportUser.modulePerformance[a.id]?.lastCompletedAt;
      final bDate = _reportUser.modulePerformance[b.id]?.lastCompletedAt;
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
    return modules;
  }

  List<MapEntry<CurriculumModule, ModulePerformance>> get _trackedModules => [
    for (final module in Curriculum.sortedModules)
      if (_reportUser.modulePerformance[module.id] != null)
        MapEntry(module, _reportUser.modulePerformance[module.id]!),
  ];

  double get _averageScoreRatio {
    final ratios = [
      for (final entry in _trackedModules)
        if (entry.key.xpReward > 0)
          (entry.value.score / entry.key.xpReward).clamp(0.0, 1.0),
    ];
    if (ratios.isEmpty) return 0;
    return ratios.reduce((a, b) => a + b) / ratios.length;
  }

  int get _totalClears =>
      _trackedModules.fold(0, (total, entry) => total + entry.value.attempts);

  int? get _fastestMs {
    final times = [
      for (final entry in _trackedModules)
        if (entry.value.executionMs > 0) entry.value.executionMs,
    ];
    if (times.isEmpty) return null;
    times.sort();
    return times.first;
  }

  List<_TrendPoint> get _trendPoints {
    final entries = [..._trackedModules]
      ..sort((a, b) {
        final aDate = a.value.lastCompletedAt ?? a.value.firstCompletedAt;
        final bDate = b.value.lastCompletedAt ?? b.value.firstCompletedAt;
        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return -1;
        if (bDate == null) return 1;
        return aDate.compareTo(bDate);
      });
    final visibleEntries = entries.length > 12
        ? entries.sublist(entries.length - 12)
        : entries;
    return [
      for (final entry in visibleEntries)
        _TrendPoint(
          title: entry.key.title,
          score: entry.key.xpReward == 0
              ? 0.0
              : (entry.value.score / entry.key.xpReward)
                    .clamp(0.0, 1.0)
                    .toDouble(),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final skin = NoirSkin.of(context);
    final progression = Progression(_reportUser.xp);
    final completed = _completedModules.length;
    final total = Curriculum.modules.length;
    final completionRate = total == 0 ? 0.0 : completed / total;
    final tracked = _trackedModules.length;
    final topScores = _trackedModules
        .where((entry) => entry.value.score >= entry.key.xpReward * 0.9)
        .length;

    return Scaffold(
      backgroundColor: skin.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (skin.isDark) const CinematicBackdrop(),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReportHeader(
                    skin: skin,
                    onBack: widget.onBack,
                    onRefresh: _refreshReportData,
                    onExport: _exportToPdf,
                    refreshing: _refreshing,
                    exporting: _exportingPdf,
                    remoteLoaded: _remoteLoaded,
                    syncError: _syncError,
                  ),
                  const SizedBox(height: 1),
                  _ReportIntro(
                    user: _reportUser,
                    progression: progression,
                    completed: completed,
                    total: total,
                    skin: skin,
                  ),
                  const SizedBox(height: 1),
                  _MetricsGrid(
                    skin: skin,
                    metrics: [
                      _MetricData(
                        icon: Icons.track_changes,
                        color: LandingTokens.signal,
                        value: '${(completionRate * 100).round()}%',
                        label: 'CURRICULUM COMPLETE',
                        detail: '$completed / $total modules',
                      ),
                      _MetricData(
                        icon: Icons.gps_fixed,
                        color: LandingTokens.ember,
                        value: formatPercent(_averageScoreRatio),
                        label: 'AVERAGE SCORE',
                        detail: 'Share of the maximum',
                      ),
                      _MetricData(
                        icon: Icons.repeat,
                        color: const Color(0xFF9E9CFF),
                        value: '$_totalClears',
                        label: 'TOTAL CLEARS',
                        detail: '$topScores scored 90% or more',
                      ),
                      _MetricData(
                        icon: Icons.timer_outlined,
                        color: LandingTokens.circuit,
                        value: formatDuration(_fastestMs),
                        label: 'FASTEST CLEAR',
                        detail: 'Best recorded execution',
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  _LearningSection(
                    stats: LearningStats.of(_reportUser),
                    skin: skin,
                  ),
                  const SizedBox(height: 1),
                  _ScoreTrendPanel(points: _trendPoints, skin: skin),
                  const SizedBox(height: 1),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 840;
                      final momentum = _MomentumPanel(
                        skin: skin,
                        user: _reportUser,
                        progression: progression,
                        completionRate: completionRate,
                        averageScoreRatio: _averageScoreRatio,
                      );
                      final signal = _SignalPanel(
                        skin: skin,
                        user: _reportUser,
                        fastestMs: _fastestMs,
                        tracked: tracked,
                      );
                      return wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: momentum),
                                const SizedBox(width: 1),
                                Expanded(child: signal),
                              ],
                            )
                          : Column(
                              children: [
                                momentum,
                                const SizedBox(height: 1),
                                signal,
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 1),
                  _TrackPerformancePanel(user: _reportUser, skin: skin),
                  const SizedBox(height: 1),
                  _ModuleLedger(
                    modules: _completedModules,
                    user: _reportUser,
                    skin: skin,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportHeader extends StatelessWidget {
  final NoirSkin skin;
  final VoidCallback onBack;
  final VoidCallback onRefresh;
  final VoidCallback onExport;
  final bool refreshing;
  final bool exporting;
  final bool remoteLoaded;
  final String? syncError;

  const _ReportHeader({
    required this.skin,
    required this.onBack,
    required this.onRefresh,
    required this.onExport,
    required this.refreshing,
    required this.exporting,
    required this.remoteLoaded,
    required this.syncError,
  });

  @override
  Widget build(BuildContext context) => NoirPanel(
    skin: skin,
    padding: const EdgeInsets.all(16),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 660;
        final identity = Row(
          children: [
            IconButton(
              tooltip: 'Back to home',
              onPressed: onBack,
              color: skin.text,
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '// ACCOUNT ANALYTICS',
                    style: LandingTokens.label(
                      fontSize: 9,
                      color: LandingTokens.ember,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'PERFORMANCE REPORT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LandingTokens.display(
                      fontSize: 22,
                      color: skin.text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
        final actions = Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _ReportActionButton(
              icon: Icons.refresh,
              label: 'SYNC LATEST',
              tooltip: 'Sync latest activity',
              busy: refreshing,
              onPressed: refreshing ? null : onRefresh,
              skin: skin,
            ),
            _ReportActionButton(
              icon: Icons.picture_as_pdf_outlined,
              label: 'SAVE PDF',
              tooltip: 'Save performance report as PDF',
              busy: exporting,
              onPressed: exporting ? null : onExport,
              skin: skin,
            ),
            _SyncStatus(
              loading: refreshing,
              live: remoteLoaded,
              error: syncError,
              skin: skin,
            ),
          ],
        );
        return compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [identity, const SizedBox(height: 12), actions],
              )
            : Row(
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 16),
                  actions,
                ],
              );
      },
    ),
  );
}

class _ReportActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final bool busy;
  final VoidCallback? onPressed;
  final NoirSkin skin;

  const _ReportActionButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.busy,
    required this.onPressed,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: OutlinedButton.icon(
      onPressed: onPressed,
      icon: busy
          ? SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: skin.text,
              ),
            )
          : Icon(icon, size: 17),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: skin.text,
        side: BorderSide(color: skin.borderStrong),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        textStyle: LandingTokens.label(fontSize: 8.5, color: skin.text),
      ),
    ),
  );
}

class _SyncStatus extends StatelessWidget {
  final bool loading;
  final bool live;
  final String? error;
  final NoirSkin skin;

  const _SyncStatus({
    required this.loading,
    required this.live,
    required this.error,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    final label = loading
        ? 'UPDATING'
        : hasError
        ? 'CHECK CONNECTION'
        : live
        ? 'LIVE DATA'
        : 'SAVED DATA';
    final color = hasError
        ? LandingTokens.ember
        : live
        ? LandingTokens.signal
        : skin.faint;
    return Semantics(
      liveRegion: true,
      label: error ?? label,
      child: Tooltip(
        message: error ?? 'Your report updates as activity is saved.',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: LandingTokens.smallRadius,
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Text(
            label,
            style: LandingTokens.label(fontSize: 8, color: color),
          ),
        ),
      ),
    );
  }
}

class _ReportIntro extends StatelessWidget {
  final UserSession user;
  final Progression progression;
  final int completed;
  final int total;
  final NoirSkin skin;

  const _ReportIntro({
    required this.user,
    required this.progression,
    required this.completed,
    required this.total,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => NoirPanel(
    skin: skin,
    padding: const EdgeInsets.all(20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: LandingTokens.ember.withValues(alpha: 0.12),
            borderRadius: LandingTokens.smallRadius,
            border: Border.all(
              color: LandingTokens.ember.withValues(alpha: 0.5),
            ),
          ),
          child: const Icon(
            Icons.analytics_outlined,
            color: LandingTokens.ember,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${user.displayName.toUpperCase()} // FIELD REPORT',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LandingTokens.label(
                  fontSize: 10,
                  color: LandingTokens.ember,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Your learning loop, measured.',
                style: LandingTokens.display(fontSize: 24, color: skin.text),
              ),
              const SizedBox(height: 6),
              Text(
                '$completed of $total missions complete • level ${progression.level} • ${user.xp} XP banked',
                style: LandingTokens.body(fontSize: 13, color: skin.sub),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _MetricsGrid extends StatelessWidget {
  final NoirSkin skin;
  final List<_MetricData> metrics;

  const _MetricsGrid({required this.skin, required this.metrics});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth > 980
          ? 4
          : constraints.maxWidth > 540
          ? 2
          : 1;
      const gap = 1.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final metric in metrics)
            SizedBox(
              width: width,
              child: _MetricCard(data: metric, skin: skin),
            ),
        ],
      );
    },
  );
}

class _MetricData {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String detail;

  const _MetricData({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.detail,
  });
}

class _MetricCard extends StatelessWidget {
  final _MetricData data;
  final NoirSkin skin;

  const _MetricCard({required this.data, required this.skin});

  @override
  Widget build(BuildContext context) => NoirPanel(
    skin: skin,
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: data.color.withValues(alpha: 0.1),
            borderRadius: LandingTokens.smallRadius,
            border: Border.all(color: data.color.withValues(alpha: 0.45)),
          ),
          child: Icon(data.icon, color: data.color, size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  data.value,
                  style: LandingTokens.mono(
                    fontSize: 22,
                    color: skin.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                data.label,
                style: LandingTokens.label(fontSize: 8.5, color: skin.sub),
              ),
              const SizedBox(height: 3),
              Text(
                data.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LandingTokens.body(fontSize: 11, color: skin.faint),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// What it took to clear levels for the first time, and how levels with hints
/// compare to the ones without.
class _LearningSection extends StatelessWidget {
  final LearningStats stats;
  final NoirSkin skin;

  const _LearningSection({required this.stats, required this.skin});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _MetricsGrid(
        skin: skin,
        metrics: [
          _MetricData(
            icon: Icons.task_alt,
            color: LandingTokens.signal,
            value: formatPercent(stats.completionRate),
            label: 'COMPLETION RATE',
            detail: '${stats.solvedCount} of ${stats.started.length} started',
          ),
          _MetricData(
            icon: Icons.replay,
            color: const Color(0xFF9E9CFF),
            value: stats.averageRetries?.toStringAsFixed(1) ?? '--',
            label: 'AVERAGE RETRIES',
            detail: 'Failed runs per solved level',
          ),
          _MetricData(
            icon: Icons.hourglass_bottom,
            color: LandingTokens.circuit,
            value: formatDuration(stats.medianSolveMs),
            label: 'MEDIAN TIME TO SOLVE',
            detail: 'Active time over all visits',
          ),
          _MetricData(
            icon: Icons.psychology_outlined,
            color: LandingTokens.ember,
            value: formatPercent(stats.independentRate),
            label: 'SOLVED WITHOUT HINTS',
            detail:
                '${stats.withoutHints.solvedCount} of '
                '${stats.solvedCount} solved',
          ),
        ],
      ),
      const SizedBox(height: 1),
      NoirPanel(
        skin: skin,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PanelTitle(
              icon: Icons.lightbulb_outline,
              title: 'HINTS COMPARED',
              skin: skin,
            ),
            const SizedBox(height: 7),
            Text(
              'What it took to clear each level for the first time. Hints are '
              'mostly used on levels that feel hard, so more time and retries '
              'there are normal.',
              style: LandingTokens.body(fontSize: 12, color: skin.sub),
            ),
            const SizedBox(height: 14),
            _hintRow(
              'With hints',
              '${stats.aiHints} FROM THE AI TUTOR  //  '
                  '${stats.lessonHints} FROM LESSONS',
              stats.withHints,
            ),
            Divider(height: 18, color: skin.border),
            _hintRow('Without hints', 'SOLVED ALONE', stats.withoutHints),
            if (stats.untracked > 0) ...[
              const SizedBox(height: 14),
              Text(
                'Not included: levels cleared before the app recorded these '
                'numbers (${stats.untracked}).',
                style: LandingTokens.body(fontSize: 12, color: skin.faint),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _hintRow(String title, String subtitle, LearningStats group) =>
      _LedgerRow(
        title: title,
        subtitle: subtitle,
        skin: skin,
        stats: {
          'SOLVED': '${group.solvedCount}/${group.started.length}',
          'RETRIES': group.averageRetries?.toStringAsFixed(1) ?? '--',
          'TIME': formatDuration(group.medianSolveMs),
        },
      );
}

class _TrendPoint {
  final String title;

  /// Share of the level's maximum.
  final double score;

  const _TrendPoint({required this.title, required this.score});

  @override
  String toString() => '$title, ${formatPercent(score)}';
}

class _ScoreTrendPanel extends StatelessWidget {
  final List<_TrendPoint> points;
  final NoirSkin skin;

  const _ScoreTrendPanel({required this.points, required this.skin});

  @override
  Widget build(BuildContext context) => NoirPanel(
    skin: skin,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PanelTitle(icon: Icons.bar_chart, title: 'SCORE TREND', skin: skin),
        const SizedBox(height: 6),
        Text(
          points.isEmpty
              ? 'Complete a mission to start your trend.'
              : 'Best score of the levels you cleared last, as a share of the '
                    'maximum.',
          style: LandingTokens.body(fontSize: 12, color: skin.sub),
        ),
        const SizedBox(height: 16),
        if (points.isEmpty)
          _EmptyTrendState(skin: skin)
        else ...[
          _ScoreChart(points: points, skin: skin),
          const SizedBox(height: 10),
          _TrendEndpoints(
            first: '${points.first}',
            last: '${points.last}',
            skin: skin,
          ),
        ],
      ],
    ),
  );
}

/// One column per level, on a scale from 0 to 100%.
class _ScoreChart extends StatelessWidget {
  static const double _tickHeight = 12;
  static const double _axisWidth = 40;

  final List<_TrendPoint> points;
  final NoirSkin skin;

  const _ScoreChart({required this.points, required this.skin});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Scores: ${points.join('. ')}',
    excludeSemantics: true,
    child: SizedBox(
      height: 200,
      child: Stack(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final tick in const [1.0, 0.75, 0.5, 0.25, 0.0])
                SizedBox(
                  height: _tickHeight,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _axisWidth,
                        child: Text(
                          formatPercent(tick),
                          style: LandingTokens.label(
                            fontSize: 8,
                            color: skin.faint,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(height: 1, color: skin.border)),
                    ],
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _axisWidth,
              _tickHeight / 2,
              0,
              _tickHeight / 2,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final point in points)
                  Expanded(
                    child: Tooltip(
                      message: '$point',
                      child: FractionallySizedBox(
                        alignment: Alignment.bottomCenter,
                        widthFactor: 0.6,
                        heightFactor: point.score,
                        child: Center(
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 24,
                              maxWidth: 24,
                            ),
                            decoration: const BoxDecoration(
                              color: LandingTokens.ember,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyTrendState extends StatelessWidget {
  final NoirSkin skin;

  const _EmptyTrendState({required this.skin});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: 160,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: skin.panelRaised,
      border: Border.all(color: skin.border),
      borderRadius: LandingTokens.smallRadius,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.insights_outlined, color: skin.faint, size: 28),
        const SizedBox(height: 8),
        Text(
          'NO TREND DATA YET',
          style: LandingTokens.label(fontSize: 9, color: skin.faint),
        ),
      ],
    ),
  );
}

class _TrendEndpoints extends StatelessWidget {
  final String first;
  final String last;
  final NoirSkin skin;

  const _TrendEndpoints({
    required this.first,
    required this.last,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 28,
    runSpacing: 6,
    children: [
      _EndpointText(label: 'FIRST', value: first, skin: skin),
      _EndpointText(label: 'LATEST', value: last, skin: skin),
    ],
  );
}

class _EndpointText extends StatelessWidget {
  final String label;
  final String value;
  final NoirSkin skin;

  const _EndpointText({
    required this.label,
    required this.value,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Text.rich(
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    TextSpan(
      children: [
        TextSpan(
          text: '$label  ',
          style: LandingTokens.label(fontSize: 7.5, color: skin.faint),
        ),
        TextSpan(
          text: value,
          style: LandingTokens.body(fontSize: 11, color: skin.sub),
        ),
      ],
    ),
  );
}

class _MomentumPanel extends StatelessWidget {
  final NoirSkin skin;
  final UserSession user;
  final Progression progression;
  final double completionRate;
  final double averageScoreRatio;

  const _MomentumPanel({
    required this.skin,
    required this.user,
    required this.progression,
    required this.completionRate,
    required this.averageScoreRatio,
  });

  @override
  Widget build(BuildContext context) {
    final next = progression.nextTier;
    return NoirPanel(
      skin: skin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PanelTitle(icon: Icons.speed, title: 'MOMENTUM', skin: skin),
          const SizedBox(height: 18),
          _ProgressLine(
            label: 'CURRICULUM COVERAGE',
            value: completionRate,
            valueLabel: '${(completionRate * 100).round()}%',
            color: LandingTokens.signal,
            skin: skin,
          ),
          const SizedBox(height: 15),
          _ProgressLine(
            label: 'AVERAGE SCORE',
            value: averageScoreRatio,
            valueLabel: '${(averageScoreRatio * 100).round()}%',
            color: LandingTokens.ember,
            skin: skin,
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 480 ? 1 : 3;
              const gap = 8.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  SizedBox(
                    width: width,
                    child: _MiniStat(
                      label: 'CURRENT STREAK',
                      value: _count(user.streak, 'day'),
                      skin: skin,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _MiniStat(
                      label: 'BEST STREAK',
                      value: _count(user.bestStreak, 'day'),
                      skin: skin,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _MiniStat(
                      label: 'LEVEL',
                      value: 'LV ${progression.level}',
                      skin: skin,
                    ),
                  ),
                ],
              );
            },
          ),
          if (next != null) ...[
            const SizedBox(height: 14),
            Text(
              '${progression.xpToNextTier} XP until ${next.label.toUpperCase()} tier',
              style: LandingTokens.label(fontSize: 9, color: skin.faint),
            ),
          ],
        ],
      ),
    );
  }
}

class _SignalPanel extends StatelessWidget {
  final NoirSkin skin;
  final UserSession user;
  final int? fastestMs;
  final int tracked;

  const _SignalPanel({
    required this.skin,
    required this.user,
    required this.fastestMs,
    required this.tracked,
  });

  @override
  Widget build(BuildContext context) {
    // The same list as on the profile.
    final achievements = Achievements.forUser(user);
    return NoirPanel(
      skin: skin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PanelTitle(icon: Icons.radar, title: 'SIGNAL READOUT', skin: skin),
          const SizedBox(height: 16),
          _ReadoutRow(label: 'XP BANKED', value: '${user.xp} XP', skin: skin),
          _ReadoutRow(
            label: 'RECORDED CLEARS',
            value: _count(tracked, 'module'),
            skin: skin,
          ),
          _ReadoutRow(
            label: 'FASTEST EXECUTION',
            value: formatDuration(fastestMs),
            skin: skin,
          ),
          _ReadoutRow(
            label: 'ACHIEVEMENTS UNLOCKED',
            value:
                '${achievements.where((a) => a.unlocked).length} of '
                '${achievements.length}',
            skin: skin,
          ),
          _ReadoutRow(
            label: 'LAST ACTIVITY',
            value: _formatDate(user.lastActivityDate),
            skin: skin,
          ),
          const SizedBox(height: 14),
          Text(
            tracked == 0
                ? 'Complete your first mission to populate the report.'
                : 'Replay cleared missions to improve your score and pace.',
            style: LandingTokens.body(fontSize: 12, color: skin.sub),
          ),
        ],
      ),
    );
  }
}

class _TrackPerformancePanel extends StatelessWidget {
  final UserSession user;
  final NoirSkin skin;

  const _TrackPerformancePanel({required this.user, required this.skin});

  @override
  Widget build(BuildContext context) => NoirPanel(
    skin: skin,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PanelTitle(
          icon: Icons.account_tree_outlined,
          title: 'TRACK PERFORMANCE',
          skin: skin,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 940
                ? 5
                : constraints.maxWidth > 560
                ? 2
                : 1;
            const gap = 10.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final track in LanguageTrack.values)
                  SizedBox(
                    width: width,
                    child: _TrackTile(track: track, user: user, skin: skin),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _TrackTile extends StatelessWidget {
  final LanguageTrack track;
  final UserSession user;
  final NoirSkin skin;

  const _TrackTile({
    required this.track,
    required this.user,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) {
    final modules = Curriculum.modulesForTrack(track);
    final done = modules
        .where((module) => user.completedModuleIds.contains(module.id))
        .length;
    final ratio = modules.isEmpty ? 0.0 : done / modules.length;
    final scores = [
      for (final module in modules)
        if (user.moduleScores[module.id] != null)
          (user.moduleScores[module.id]! / module.xpReward).clamp(0.0, 1.0),
    ];
    final averageScore = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a + b) / scores.length;
    final color = _trackColor(track);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: skin.panelRaised,
        borderRadius: LandingTokens.smallRadius,
        border: Border.all(color: skin.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_trackIcon(track), size: 16, color: color),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  track.shortLabel.toUpperCase(),
                  style: LandingTokens.label(fontSize: 9, color: skin.text),
                ),
              ),
              Text(
                '$done/${modules.length}',
                style: LandingTokens.mono(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              backgroundColor: skin.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'SCORE ${formatPercent(averageScore)}  //  ${modules.length} MISSIONS',
            style: LandingTokens.label(fontSize: 8, color: skin.faint),
          ),
        ],
      ),
    );
  }
}

class _ModuleLedger extends StatelessWidget {
  final List<CurriculumModule> modules;
  final UserSession user;
  final NoirSkin skin;

  const _ModuleLedger({
    required this.modules,
    required this.user,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => NoirPanel(
    skin: skin,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PanelTitle(
          icon: Icons.receipt_long_outlined,
          title: 'MODULE LEDGER',
          skin: skin,
        ),
        const SizedBox(height: 7),
        Text(
          'Most recent clears first, with the best score and time.',
          style: LandingTokens.body(fontSize: 12, color: skin.sub),
        ),
        const SizedBox(height: 14),
        if (modules.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: skin.panelRaised,
              borderRadius: LandingTokens.smallRadius,
              border: Border.all(color: skin.border),
            ),
            child: Row(
              children: [
                Icon(Icons.lock_clock_outlined, color: skin.faint),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No completed missions yet. Your first clear will appear here.',
                    style: LandingTokens.body(fontSize: 12, color: skin.sub),
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < modules.length; i++) ...[
            _ModuleRow(module: modules[i], user: user, skin: skin),
            if (i < modules.length - 1) Divider(height: 18, color: skin.border),
          ],
      ],
    ),
  );
}

class _ModuleRow extends StatelessWidget {
  final CurriculumModule module;
  final UserSession user;
  final NoirSkin skin;

  const _ModuleRow({
    required this.module,
    required this.user,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) {
    final performance = user.modulePerformance[module.id];
    final score = user.moduleScores[module.id] ?? performance?.score ?? 0;
    final activity = user.moduleActivity[module.id];
    return _LedgerRow(
      title: module.title,
      subtitle:
          '${module.track.shortLabel.toUpperCase()}  //  '
          '${_formatDate(performance?.lastCompletedAt)}',
      skin: skin,
      stats: {
        'SCORE': '$score/${module.xpReward}',
        'RETRIES': '${activity?.failedRuns ?? '--'}',
        'HINTS': '${activity?.hints ?? '--'}',
        'TIME': formatDuration(performance?.executionMs),
      },
    );
  }
}

/// A name with its numbers beside it, or below it on a narrow screen.
class _LedgerRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final Map<String, String> stats;
  final NoirSkin skin;

  const _LedgerRow({
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final identity = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: skin.text,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: LandingTokens.label(fontSize: 8, color: skin.faint),
          ),
        ],
      );
      final numbers = Wrap(
        spacing: 20,
        runSpacing: 8,
        children: [
          for (final MapEntry(:key, :value) in stats.entries)
            _LedgerStat(label: key, value: value, skin: skin),
        ],
      );
      return constraints.maxWidth < 560
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [identity, const SizedBox(height: 10), numbers],
            )
          : Row(
              children: [
                Expanded(child: identity),
                numbers,
              ],
            );
    },
  );
}

class _PanelTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final NoirSkin skin;

  const _PanelTitle({
    required this.icon,
    required this.title,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: LandingTokens.ember, size: 18),
      const SizedBox(width: 8),
      Text(
        '// $title',
        style: LandingTokens.label(fontSize: 10, color: LandingTokens.ember),
      ),
    ],
  );
}

class _ProgressLine extends StatelessWidget {
  final String label;
  final double value;
  final String valueLabel;
  final Color color;
  final NoirSkin skin;

  const _ProgressLine({
    required this.label,
    required this.value,
    required this.valueLabel,
    required this.color,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: LandingTokens.label(fontSize: 8.5, color: skin.faint),
            ),
          ),
          Text(
            valueLabel,
            style: LandingTokens.mono(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      const SizedBox(height: 7),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 6,
          backgroundColor: skin.panelRaised,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    ],
  );
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final NoirSkin skin;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: LandingTokens.mono(
          fontSize: 14,
          color: skin.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 3),
      Text(label, style: LandingTokens.label(fontSize: 7.5, color: skin.faint)),
    ],
  );
}

class _ReadoutRow extends StatelessWidget {
  final String label;
  final String value;
  final NoirSkin skin;

  const _ReadoutRow({
    required this.label,
    required this.value,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: LandingTokens.label(fontSize: 8.5, color: skin.faint),
          ),
        ),
        Text(
          value,
          style: LandingTokens.mono(
            fontSize: 12,
            color: skin.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _LedgerStat extends StatelessWidget {
  final String label;
  final String value;
  final NoirSkin skin;

  const _LedgerStat({
    required this.label,
    required this.value,
    required this.skin,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(
        value,
        style: LandingTokens.mono(
          fontSize: 11,
          color: skin.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 2),
      Text(label, style: LandingTokens.label(fontSize: 7.5, color: skin.faint)),
    ],
  );
}

IconData _trackIcon(LanguageTrack track) => switch (track) {
  LanguageTrack.python => Icons.code,
  LanguageTrack.sql => Icons.storage_outlined,
  LanguageTrack.java => Icons.coffee,
  LanguageTrack.cybersecurity => Icons.shield_outlined,
  LanguageTrack.arduino => Icons.memory,
};

Color _trackColor(LanguageTrack track) => switch (track) {
  LanguageTrack.python => LandingTokens.circuit,
  LanguageTrack.sql => const Color(0xFF9E9CFF),
  LanguageTrack.java => const Color(0xFFFFB300),
  LanguageTrack.cybersecurity => LandingTokens.signal,
  LanguageTrack.arduino => LandingTokens.ember,
};

String _count(int count, String unit) =>
    count == 1 ? '1 $unit' : '$count ${unit}s';

String _formatDate(Object? raw) {
  DateTime? date;
  if (raw is DateTime) date = raw;
  if (raw is String) date = DateTime.tryParse(raw);
  if (date == null) return 'NO DATA';
  const months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
}
