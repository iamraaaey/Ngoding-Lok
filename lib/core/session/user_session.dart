import 'dart:math' as math;

import '../curriculum/curriculum.dart';
import '../curriculum/curriculum_module.dart';
import '../cybersecurity/cyber_room.dart';
import 'module_activity.dart';
import 'module_performance.dart';

/// Immutable snapshot of the logged-in student: their identity, XP total,
/// and which curriculum modules they've cleared.
class UserSession {
  final String email;

  /// Full display name from the Google profile, when signed in via OAuth.
  /// Null for the simulated email login.
  final String? name;

  /// Google profile picture URL, when available.
  final String? photoUrl;

  final int xp;
  final List<String> completedModuleIds;

  /// Consecutive-day play streak, updated from [lastActivityDate].
  final int streak;

  /// Highest streak reached by this account.
  final int bestStreak;

  /// Local calendar day on which the account last opened the learning loop.
  /// It is stored as `yyyy-MM-dd` so all clients compare calendar days rather
  /// than milliseconds and time zones.
  final String? lastActivityDate;

  /// Best "efficiency score" achieved per module id. The League Map reads
  /// this to show how well each cleared level was solved (stars + points).
  final Map<String, int> moduleScores;

  /// Detailed, durable performance for each cleared module.
  final Map<String, ModulePerformance> modulePerformance;

  /// What it took to clear each module for the first time, and how far the
  /// player got in the ones that are still open.
  final Map<String, ModuleActivity> moduleActivity;

  /// Number of "Streak Freeze" tokens the player owns, bought with XP on the
  /// Profile screen. A freeze spares one missed day from breaking a streak.
  final int streakFreezes;
  final Map<String, CyberRoomProgress> cyberRoomProgress;
  final List<String> badges;

  /// Achievement IDs already acknowledged by the account. Achievement state
  /// is also derived from progress, so a stale cache can never hide a badge.
  final List<String> achievementIds;

  /// Stable invite code used to connect this account with another coder.
  final String? referralCode;

  /// UID of the account that referred this user, when the one-time referral
  /// reward has been claimed.
  final String? referredBy;

  /// Server-backed guard that prevents a referral reward from being claimed
  /// more than once for this account.
  final bool referralRewardClaimed;

  /// Firebase UIDs of accepted friends.
  final List<String> friendIds;

  const UserSession({
    required this.email,
    this.name,
    this.photoUrl,
    this.xp = 0,
    this.completedModuleIds = const [],
    this.streak = 1,
    this.bestStreak = 1,
    this.lastActivityDate,
    this.moduleScores = const {},
    this.modulePerformance = const {},
    this.moduleActivity = const {},
    this.streakFreezes = 0,
    this.cyberRoomProgress = const {},
    this.badges = const [],
    this.achievementIds = const [],
    this.referralCode,
    this.referredBy,
    this.referralRewardClaimed = false,
    this.friendIds = const [],
  });

  String get displayName => _trimmedName ?? email.split('@').first;

  /// The name other learners see. Never part of the email address.
  String get publicName {
    final name = _trimmedName ?? 'Coder';
    return String.fromCharCodes(name.runes.take(maxNameLength)).trim();
  }

  /// The longest name that firestore.rules accepts.
  static const int maxNameLength = 80;

  String? get _trimmedName {
    final trimmed = name?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  UserSession copyWith({
    String? email,
    String? name,
    String? photoUrl,
    int? xp,
    List<String>? completedModuleIds,
    int? streak,
    int? bestStreak,
    String? lastActivityDate,
    Map<String, int>? moduleScores,
    Map<String, ModulePerformance>? modulePerformance,
    Map<String, ModuleActivity>? moduleActivity,
    int? streakFreezes,
    Map<String, CyberRoomProgress>? cyberRoomProgress,
    List<String>? badges,
    List<String>? achievementIds,
    String? referralCode,
    String? referredBy,
    bool? referralRewardClaimed,
    List<String>? friendIds,
  }) {
    return UserSession(
      email: email ?? this.email,
      name: name ?? this.name,
      photoUrl: photoUrl ?? this.photoUrl,
      xp: xp ?? this.xp,
      completedModuleIds: completedModuleIds ?? this.completedModuleIds,
      streak: streak ?? this.streak,
      bestStreak: bestStreak ?? this.bestStreak,
      lastActivityDate: lastActivityDate ?? this.lastActivityDate,
      moduleScores: moduleScores ?? this.moduleScores,
      modulePerformance: modulePerformance ?? this.modulePerformance,
      moduleActivity: moduleActivity ?? this.moduleActivity,
      streakFreezes: streakFreezes ?? this.streakFreezes,
      cyberRoomProgress: cyberRoomProgress ?? this.cyberRoomProgress,
      badges: badges ?? this.badges,
      achievementIds: achievementIds ?? this.achievementIds,
      referralCode: referralCode ?? this.referralCode,
      referredBy: referredBy ?? this.referredBy,
      referralRewardClaimed:
          referralRewardClaimed ?? this.referralRewardClaimed,
      friendIds: friendIds ?? this.friendIds,
    );
  }

  UserSession withCyberRoomProgress(
    String moduleId,
    CyberRoomProgress progress,
  ) => copyWith(cyberRoomProgress: {...cyberRoomProgress, moduleId: progress});

  UserSession withBadge(String badge) =>
      copyWith(badges: [...badges, if (!badges.contains(badge)) badge]);

  UserSession withModuleActivity(String moduleId, ModuleActivity activity) =>
      copyWith(moduleActivity: {...moduleActivity, moduleId: activity});

  /// Marks today, in the device's time zone, as an active day. The streak
  /// grows after a day in a row, or after one missed day for a Streak Freeze,
  /// and starts over otherwise.
  UserSession withActivity({DateTime? now}) {
    final today = _dayKey(now ?? DateTime.now());
    final lastDay = lastActivityDate;
    // A clock that was set back must not move the streak either.
    if (lastDay != null && lastDay.compareTo(today) >= 0) return this;

    final gap = lastDay == null ? null : _daysBetween(lastDay, today);
    final usesFreeze = gap == 2 && streakFreezes > 0;
    final nextStreak = gap == 1 || usesFreeze ? streak + 1 : 1;
    return copyWith(
      streak: nextStreak,
      bestStreak: math.max(nextStreak, bestStreak),
      lastActivityDate: today,
      streakFreezes: usesFreeze ? streakFreezes - 1 : streakFreezes,
    );
  }

  /// Records a solved [module]. XP only grows by the improvement over the best
  /// earlier score, so replaying a level cannot be farmed.
  UserSession withCompletion(
    CurriculumModule module, {
    required int score,
    required int linesUsed,
    required int executionMs,
    ModuleActivity? activity,
    DateTime? now,
  }) {
    final id = module.id;
    final solvedAt = now ?? DateTime.now();
    final oldScore = moduleScores[id] ?? 0;
    final bestScore = math.max(score, oldScore);
    final earlier = modulePerformance[id];
    final isBestRun =
        earlier == null ||
        score > earlier.score ||
        (score == earlier.score && executionMs < earlier.executionMs);

    return copyWith(
      xp: xp + bestScore - oldScore,
      completedModuleIds: [
        ...completedModuleIds,
        if (!completedModuleIds.contains(id)) id,
      ],
      moduleScores: {...moduleScores, id: bestScore},
      modulePerformance: {
        ...modulePerformance,
        id: isBestRun
            ? ModulePerformance(
                score: bestScore,
                linesUsed: linesUsed,
                executionMs: executionMs,
                accuracy: (score / module.xpReward).clamp(0.0, 1.0),
                attempts: (earlier?.attempts ?? 0) + 1,
                firstCompletedAt: earlier?.firstCompletedAt ?? solvedAt,
                lastCompletedAt: solvedAt,
              )
            : earlier.copyWith(
                score: bestScore,
                attempts: earlier.attempts + 1,
                lastCompletedAt: solvedAt,
              ),
      },
      moduleActivity: activity == null
          ? null
          : {...moduleActivity, id: activity},
    );
  }

  /// Modules with a better score here than in [other]. That happens when a
  /// level is finished while Firestore cannot be reached.
  List<CurriculumModule> completionsMissingFrom(UserSession other) => [
    for (final MapEntry(key: id, value: score) in moduleScores.entries)
      if (score > (other.moduleScores[id] ?? 0)) ?Curriculum.tryById(id),
  ];

  /// Adds what [local] has and this session does not, so that progress made
  /// without a connection stays visible until it is saved.
  UserSession withUnsyncedProgress(UserSession local) {
    var merged = copyWith(
      cyberRoomProgress: {
        ...cyberRoomProgress,
        for (final entry in local.cyberRoomProgress.entries)
          if (entry.value.isAheadOf(cyberRoomProgress[entry.key]))
            entry.key: entry.value,
      },
      badges: {...badges, ...local.badges}.toList(),
      moduleActivity: {
        ...moduleActivity,
        for (final entry in local.moduleActivity.entries)
          if (entry.value.isAheadOf(moduleActivity[entry.key]))
            entry.key: entry.value,
      },
    );
    for (final module in local.completionsMissingFrom(this)) {
      final run = local.modulePerformance[module.id];
      merged = merged.withCompletion(
        module,
        score: local.moduleScores[module.id] ?? 0,
        linesUsed: run?.linesUsed ?? 0,
        executionMs: run?.executionMs ?? 0,
        now: run?.lastCompletedAt,
      );
    }
    return merged;
  }

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'xp': xp,
      'completedModuleIds': completedModuleIds,
      'streak': streak,
      'bestStreak': bestStreak,
      'lastActivityDate': lastActivityDate,
      'moduleScores': moduleScores,
      'modulePerformance': modulePerformance.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'moduleActivity': moduleActivity.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'streakFreezes': streakFreezes,
      'cyberRoomProgress': cyberRoomProgress.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
      'badges': badges,
      'achievementIds': achievementIds,
      'referralCode': referralCode,
      'referredBy': referredBy,
      'referralRewardClaimed': referralRewardClaimed,
      'friendIds': friendIds,
    };
  }

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      email: json['email'] as String? ?? '',
      name: json['name'] as String?,
      photoUrl: json['photoUrl'] as String?,
      xp: _intValue(json['xp']),
      completedModuleIds:
          (json['completedModuleIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      streak: _intValue(json['streak'], fallback: 1),
      bestStreak: _intValue(
        json['bestStreak'],
        fallback: _intValue(json['streak'], fallback: 1),
      ),
      lastActivityDate: json['lastActivityDate'] as String?,
      moduleScores:
          (json['moduleScores'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, _intValue(v)),
          ) ??
          const {},
      modulePerformance:
          (json['modulePerformance'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(key, ModulePerformance.fromMap(value)),
          ) ??
          const {},
      moduleActivity: ModuleActivity.mapFrom(json['moduleActivity']),
      streakFreezes: _intValue(json['streakFreezes']),
      cyberRoomProgress:
          (json['cyberRoomProgress'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(
              key,
              CyberRoomProgress.fromJson(value as Map<String, dynamic>),
            ),
          ) ??
          const {},
      badges: (json['badges'] as List<dynamic>?)?.cast<String>() ?? const [],
      achievementIds:
          (json['achievementIds'] as List<dynamic>?)?.cast<String>() ??
          const [],
      referralCode: json['referralCode'] as String?,
      referredBy: json['referredBy'] as String?,
      referralRewardClaimed: json['referralRewardClaimed'] as bool? ?? false,
      friendIds:
          (json['friendIds'] as List<dynamic>?)?.cast<String>() ?? const [],
    );
  }

  static int _intValue(Object? value, {int fallback = 0}) =>
      value is num ? value.toInt() : fallback;

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Counts calendar days in UTC, where every day has 24 hours.
  static int? _daysBetween(String from, String to) {
    final start = DateTime.tryParse('${from}T00:00:00Z');
    final end = DateTime.tryParse('${to}T00:00:00Z');
    return start == null || end == null ? null : end.difference(start).inDays;
  }
}
