/// One row of the global XP leaderboard.
class LeaderboardEntry {
  /// Null for a learner who is not among the listed top.
  final int? rank;
  final String name;
  final int xp;
  final String avatar;
  final bool isCurrentUser;

  const LeaderboardEntry({
    required this.rank,
    required this.name,
    required this.xp,
    required this.avatar,
    this.isCurrentUser = false,
  });
}
