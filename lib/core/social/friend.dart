/// What a learner sees of a friend, from their public profile.
class FriendSummary {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int xp;
  final int streak;
  final int completedCount;

  const FriendSummary({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.xp = 0,
    this.streak = 0,
    this.completedCount = 0,
  });

  factory FriendSummary.fromMap(String uid, Map<String, dynamic> data) =>
      FriendSummary(
        uid: uid,
        displayName: data['displayName'] as String? ?? 'Coder',
        photoUrl: data['photoUrl'] as String?,
        xp: (data['xp'] as num?)?.toInt() ?? 0,
        streak: (data['streak'] as num?)?.toInt() ?? 0,
        completedCount: (data['completedCount'] as num?)?.toInt() ?? 0,
      );
}
