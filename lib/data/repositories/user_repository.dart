import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/curriculum/curriculum_module.dart';
import '../../core/curriculum/language_track.dart';
import '../../core/curriculum/module_type.dart';
import '../../core/cybersecurity/cyber_room.dart';
import '../../core/session/leaderboard_entry.dart';
import '../../core/session/module_activity.dart';
import '../../core/session/user_session.dart';
import '../../core/social/achievement.dart';
import '../../core/social/code_golf.dart';
import '../../core/social/friend.dart';
import '../../core/social/referral_reconciliation.dart';
import '../../core/streaming/switch_latest.dart';
import '../models/module_certificate.dart';

typedef _Doc = DocumentSnapshot<Map<String, dynamic>>;
typedef _Collection = CollectionReference<Map<String, dynamic>>;

/// Thrown when a referral code cannot be redeemed safely.
class ReferralException implements Exception {
  final String message;

  const ReferralException(this.message);

  @override
  String toString() => message;
}

/// Thrown when a certificate is requested for a module that is not verified
/// as completed in Firestore.
class CertificateException implements Exception {
  final String message;

  const CertificateException(this.message);

  @override
  String toString() => message;
}

/// Reads and writes learner data in Firestore.
///
/// firestore.rules accepts one kind of change per write and checks that the
/// numbers add up. So every method here sends only the fields it is about, and
/// works out progress from the stored profile instead of the one on screen.
///
/// Transactions return what went wrong instead of throwing it: on the web, an
/// exception thrown inside one arrives as a plain JavaScript error.
class UserRepository {
  /// The XP price of one Streak Freeze. firestore.rules checks the same price.
  static const int streakFreezeCost = 200;

  static const int _leaderboardSize = 50;

  final FirebaseFirestore? _firestore;

  UserRepository({FirebaseFirestore? firestore}) : _firestore = firestore;

  // Resolved on first use, so that building the app does not crash when
  // Firebase.initializeApp has failed.
  FirebaseFirestore get _database => _firestore ?? FirebaseFirestore.instance;

  _Collection get _users => _database.collection('users');
  _Collection get _publicProfiles => _database.collection('publicProfiles');
  _Collection get _referralCodes => _database.collection('referralCodes');
  _Collection get _redemptions => _database.collection('referralRedemptions');
  _Collection get _certificates => _database.collection('certificates');
  _Collection get _golfEntries => _database.collection('codeGolfEntries');
  _Collection get _golfSources => _database.collection('codeGolfSources');

  // ---------------------------------------------------------------- profile

  Future<UserSession?> fetchUserFromFirestore(String uid) async {
    final doc = await _users.doc(uid).get();
    return doc.exists ? _sessionFrom(doc) : null;
  }

  Stream<UserSession?> streamUserFromFirestore(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((doc) => doc.exists ? _sessionFrom(doc) : null);

  /// Brings the account and this device together at sign-in: creates the
  /// profile of a new learner, saves progress that was made while Firestore
  /// could not be reached, and counts today as an active day.
  Future<UserSession> syncUserSession(String uid, UserSession local) async {
    final doc = await _users.doc(uid).get();
    var account = doc.exists
        ? _sessionFrom(doc)
        : await _createProfile(uid, local);

    for (final module in local.completionsMissingFrom(account)) {
      final run = local.modulePerformance[module.id];
      try {
        account = await recordModuleCompletion(
          uid: uid,
          module: module,
          score: local.moduleScores[module.id]!,
          linesUsed: run?.linesUsed ?? 0,
          executionMs: run?.executionMs ?? 0,
          activity: local.moduleActivity[module.id],
          solvedAt: run?.lastCompletedAt,
        );
      } catch (error) {
        debugPrint('Could not save ${module.id} from this device: $error');
      }
    }
    account = await recordActivity(uid);

    final merged = account
        .withUnsyncedProgress(local)
        .copyWith(
          email: local.email,
          name: local.name,
          photoUrl: local.photoUrl,
          referralCode: referralCodeForUid(uid),
        );
    // Nothing on screen depends on these two, so signing in does not wait.
    for (final write in [
      _saveProfileChanges(uid, from: account, to: merged),
      _publishReferralCode(uid),
    ]) {
      unawaited(
        write.catchError((Object error) {
          debugPrint('Profile update failed during sign-in: $error');
        }),
      );
    }
    return merged;
  }

  /// New accounts start from zero. Progress is only ever added step by step.
  Future<UserSession> _createProfile(String uid, UserSession user) async {
    final profile = UserSession(
      email: user.email,
      name: user.name,
      photoUrl: user.photoUrl,
      referralCode: referralCodeForUid(uid),
    );
    await _users.doc(uid).set({
      ...profile.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return profile;
  }

  Future<void> _saveProfileChanges(
    String uid, {
    required UserSession from,
    required UserSession to,
  }) async {
    final newBadges = to.badges.toSet().difference(from.badges.toSet());
    final changes = <String, Object?>{
      if (to.email != from.email) 'email': to.email,
      if (to.name != from.name) 'name': to.name,
      if (to.photoUrl != from.photoUrl) 'photoUrl': to.photoUrl,
      if (to.referralCode != from.referralCode) 'referralCode': to.referralCode,
      if (newBadges.isNotEmpty)
        'badges': FieldValue.arrayUnion(newBadges.toList()),
      for (final MapEntry(:key, :value) in to.cyberRoomProgress.entries)
        if (value.isAheadOf(from.cyberRoomProgress[key]))
          'cyberRoomProgress.$key': value.toJson(),
      for (final MapEntry(:key, :value) in to.moduleActivity.entries)
        if (value.isAheadOf(from.moduleActivity[key]))
          'moduleActivity.$key': value.toMap(),
    };
    if (changes.isNotEmpty) await _updateProfile(uid, changes);
  }

  Future<void> saveCyberRoomProgress(
    String uid,
    String moduleId,
    CyberRoomProgress progress,
  ) => _updateProfile(uid, {'cyberRoomProgress.$moduleId': progress.toJson()});

  Future<void> saveModuleActivity(
    String uid,
    String moduleId,
    ModuleActivity activity,
  ) => _updateProfile(uid, {'moduleActivity.$moduleId': activity.toMap()});

  Future<void> awardBadge(String uid, String badge) => _updateProfile(uid, {
    'badges': FieldValue.arrayUnion([badge]),
  });

  Future<void> _updateProfile(String uid, Map<String, Object?> changes) =>
      _users.doc(uid).update({
        ...changes,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// The public part of a profile. firestore.rules compares the numbers with
  /// the private profile.
  static Map<String, Object?> publicFieldsOf(UserSession user) => {
    'displayName': user.publicName,
    'photoUrl': user.photoUrl?.startsWith('https://') ?? false
        ? user.photoUrl
        : null,
    'xp': user.xp,
    'streak': user.streak,
    'completedCount': user.completedModuleIds.length,
  };

  /// Updates what friends and the leaderboard show of this learner.
  Future<void> publishProfile(String uid, UserSession user) =>
      _publicProfiles.doc(uid).set({
        ...publicFieldsOf(user),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // --------------------------------------------------------------- progress

  /// Counts today as an active day. Repeating it on the same day, for example
  /// from a second tab, changes nothing.
  Future<UserSession> recordActivity(String uid) =>
      _database.runTransaction((transaction) async {
        final before = _sessionFrom(await transaction.get(_users.doc(uid)));
        final after = before.withActivity();
        if (identical(before, after)) return before;
        transaction.update(_users.doc(uid), {
          'streak': after.streak,
          'bestStreak': after.bestStreak,
          'lastActivityDate': after.lastActivityDate,
          'streakFreezes': after.streakFreezes,
          'achievementIds': _achievementIds(after),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return after;
      });

  /// Saves a solved module with its XP. A replay can improve the score, but
  /// never earns the same XP twice.
  Future<UserSession> recordModuleCompletion({
    required String uid,
    required CurriculumModule module,
    required int score,
    required int linesUsed,
    required int executionMs,
    ModuleActivity? activity,
    DateTime? solvedAt,
  }) => _database.runTransaction((transaction) async {
    final id = module.id;
    final before = _sessionFrom(await transaction.get(_users.doc(uid)));
    final after = before.withCompletion(
      module,
      score: score,
      linesUsed: linesUsed,
      executionMs: executionMs,
      activity: activity,
      now: solvedAt,
    );
    transaction.update(_users.doc(uid), {
      'xp': after.xp,
      'completedModuleIds': after.completedModuleIds,
      'lastModuleId': id,
      'moduleScores.$id': after.moduleScores[id],
      'modulePerformance.$id': after.modulePerformance[id]!.toMap(),
      if (activity != null) 'moduleActivity.$id': activity.toMap(),
      'achievementIds': _achievementIds(after),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return after;
  });

  /// Returns null when the learner cannot afford it.
  Future<UserSession?> purchaseStreakFreeze(String uid) =>
      _database.runTransaction((transaction) async {
        final before = _sessionFrom(await transaction.get(_users.doc(uid)));
        if (before.xp < streakFreezeCost) return null;
        final after = before.copyWith(
          xp: before.xp - streakFreezeCost,
          streakFreezes: before.streakFreezes + 1,
        );
        transaction.update(_users.doc(uid), {
          'xp': after.xp,
          'streakFreezes': after.streakFreezes,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return after;
      });

  static List<String> _achievementIds(UserSession user) =>
      {...user.achievementIds, ...Achievements.unlockedIds(user)}.toList();

  // --------------------------------------------------- friends, leaderboard

  Stream<List<FriendSummary>> _streamFriends(List<String> friendIds) {
    final uniqueIds = friendIds.toSet().toList();
    if (uniqueIds.isEmpty) return Stream.value(const <FriendSummary>[]);

    final controller = StreamController<List<FriendSummary>>();
    final latestByUid = <String, FriendSummary>{};
    final subscriptions = [
      for (final chunk in _chunked(uniqueIds, 10))
        _publicProfiles
            .where(FieldPath.documentId, whereIn: chunk)
            .limit(chunk.length)
            .snapshots()
            .listen((snapshot) {
              for (final doc in snapshot.docs) {
                latestByUid[doc.id] = FriendSummary.fromMap(doc.id, doc.data());
              }
              controller.add([for (final id in uniqueIds) ?latestByUid[id]]);
            }, onError: controller.addError),
    ];
    controller.onCancel = () =>
        Future.wait([for (final each in subscriptions) each.cancel()]);
    return controller.stream;
  }

  /// Live friend list driven by the signed-in user's Firestore document.
  /// This is intentionally based on the remote relationship list rather than
  /// a widget's cached session so both sides of a referral update immediately.
  Stream<List<FriendSummary>> streamFriendsForUser(String uid) => switchLatest(
    streamUserFromFirestore(
      uid,
    ).map((user) => _streamFriends(user?.friendIds ?? const [])),
  );

  /// Global XP leaderboard. [currentUser] is always on it, without a rank when
  /// they are not among the listed top.
  Stream<List<LeaderboardEntry>> streamGlobalLeaderboard({
    required String currentUid,
    required UserSession currentUser,
  }) => _publicProfiles
      .orderBy('xp', descending: true)
      .limit(_leaderboardSize)
      .snapshots()
      .map((snapshot) {
        final entries = [
          for (final (index, doc) in snapshot.docs.indexed)
            _leaderboardEntry(
              doc.id,
              FriendSummary.fromMap(doc.id, doc.data()),
              rank: index + 1,
              isCurrentUser: doc.id == currentUid,
            ),
        ];
        if (entries.any((entry) => entry.isCurrentUser)) return entries;
        return [
          ...entries,
          _leaderboardEntry(
            currentUid,
            FriendSummary.fromMap(currentUid, publicFieldsOf(currentUser)),
            rank: null,
            isCurrentUser: true,
          ),
        ];
      });

  static LeaderboardEntry _leaderboardEntry(
    String uid,
    FriendSummary profile, {
    required int? rank,
    required bool isCurrentUser,
  }) => LeaderboardEntry(
    rank: rank,
    name: profile.displayName,
    xp: profile.xp,
    avatar: _avatarForUser(uid, profile.displayName),
    isCurrentUser: isCurrentUser,
  );

  // -------------------------------------------------------------- code golf

  /// Real-time Code Golf standings for one track.
  Stream<List<CodeGolfEntry>> streamCodeGolfEntries({
    required LanguageTrack track,
    required List<String> friendIds,
  }) {
    final friendSet = friendIds.toSet();
    return _golfEntries
        .where('track', isEqualTo: codeGolfTrackKey(track))
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              CodeGolfEntry.fromMap(doc.id, doc.data(), friendIds: friendSet),
          ],
        );
  }

  /// The solution behind an entry. Firestore refuses this to learners who have
  /// not cleared the level themselves.
  Future<String?> fetchCodeGolfSource(CodeGolfEntry entry) async {
    final doc = await _golfSources.doc(entry.id).get();
    return doc.data()?['source'] as String?;
  }

  /// Enters a solution on the Code Golf board if it beats the learner's
  /// earlier one for that level: fewer bytes, then faster, then more accurate.
  Future<void> submitCodeGolfEntry({
    required String uid,
    required UserSession user,
    required CurriculumModule module,
    required String source,
    required int score,
    required int executionMs,
  }) async {
    final solution = source.trim();
    final bytes = utf8.encode(solution).length;
    if (bytes == 0 || !_isCodeLevel(module)) return;

    final id = '${module.id}_$uid';
    final accuracy = (score / module.xpReward).clamp(0.0, 1.0);
    await _database.runTransaction((transaction) async {
      final best = (await transaction.get(_golfEntries.doc(id))).data();
      if (best != null) {
        final order = [
          bytes.compareTo(_intValue(best['bytes'])),
          executionMs.compareTo(_intValue(best['executionMs'])),
          (best['accuracy'] as num? ?? 0).compareTo(accuracy),
        ].firstWhere((result) => result != 0, orElse: () => 0);
        if (order >= 0) return;
      }

      transaction.set(_golfEntries.doc(id), {
        'uid': uid,
        'track': codeGolfTrackKey(module.track),
        'moduleId': module.id,
        'moduleTitle': module.title,
        'bytes': bytes,
        'executionMs': executionMs,
        'completionScore': score,
        'accuracy': accuracy,
        'playerName': user.publicName,
        'avatar': _avatarForUser(uid, user.publicName),
        'completedAt': best?['completedAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(_golfSources.doc(id), {
        'uid': uid,
        'moduleId': module.id,
        'source': solution,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static bool _isCodeLevel(CurriculumModule module) => switch (module.type) {
    ModuleType.logicGrid ||
    ModuleType.sqlTerminal ||
    ModuleType.rocketFlight => true,
    ModuleType.cybersecurityRoom || ModuleType.arduinoSimulator => false,
  };

  // ----------------------------------------------------------- certificates

  /// Stable ID used by both the private issue flow and the public certificate
  /// page. Issuing the same module twice returns the same certificate.
  String certificateIdFor(String uid, String moduleId) => '${uid}_$moduleId';

  /// Returns the certificate for [module], issuing it first if needed. The
  /// score comes from the stored profile, and firestore.rules checks it again.
  Future<ModuleCertificate> ensureModuleCertificate({
    required String uid,
    required UserSession user,
    required CurriculumModule module,
  }) async {
    final ref = _certificates.doc(certificateIdFor(uid, module.id));
    var doc = await ref.get();
    if (!doc.exists) {
      final account = await fetchUserFromFirestore(uid);
      if (account == null) {
        throw const CertificateException('Your profile was not found.');
      }
      if (!account.completedModuleIds.contains(module.id)) {
        throw CertificateException(
          'Complete ${module.title} before issuing its certificate.',
        );
      }
      final name = user.displayName.runes.take(UserSession.maxNameLength);
      await ref.set({
        'uid': uid,
        'moduleId': module.id,
        'learnerName': String.fromCharCodes(name),
        // Modules cleared before scores were kept count as the minimum.
        'score': account.moduleScores[module.id] ?? 10,
        'issuedAt': FieldValue.serverTimestamp(),
        'verifiedBy': 'Ngoding Lok',
      });
      doc = await ref.get();
    }
    return ModuleCertificate.fromFirestore(doc);
  }

  /// Public read used by the certificate page linked from LinkedIn.
  Future<ModuleCertificate?> fetchPublicCertificate(
    String certificateId,
  ) async {
    if (certificateId.trim().isEmpty || certificateId.contains('/')) {
      return null;
    }
    final doc = await _certificates.doc(certificateId).get();
    return doc.exists ? ModuleCertificate.fromFirestore(doc) : null;
  }

  /// Reads the user's existing credentials by their deterministic IDs. This
  /// keeps the certificates page fast and lets it show "View" immediately
  /// after a credential was already issued on another device.
  Future<Map<String, ModuleCertificate>> fetchCertificatesForUser({
    required String uid,
    required Iterable<String> moduleIds,
  }) async {
    final docs = await Future.wait([
      for (final moduleId in moduleIds.toSet())
        _certificates.doc(certificateIdFor(uid, moduleId)).get(),
    ]);
    return {
      for (final doc in docs)
        if (doc.exists) doc.id: ModuleCertificate.fromFirestore(doc),
    };
  }

  // -------------------------------------------------------------- referrals

  /// Every account has one referral code, which follows from its UID. The
  /// rules depend on that: nobody can register somebody else's code.
  String referralCodeForUid(String uid) {
    final normalized = uid
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    return 'NG${normalized.padRight(8, 'X').substring(0, 8)}';
  }

  /// Lets others find this account by its code. Codes saved by older versions
  /// also held the owner's name and email address; those are replaced.
  Future<void> _publishReferralCode(String uid) async {
    final ref = _referralCodes.doc(referralCodeForUid(uid));
    final stored = (await ref.get()).data();
    if (stored != null &&
        stored.keys.every(const {'ownerUid', 'updatedAt'}.contains)) {
      return;
    }
    await ref.set({'ownerUid': uid, 'updatedAt': FieldValue.serverTimestamp()});
  }

  /// Accepts an invite code, connects both accounts, and awards
  /// [ReferralReconciliationPlan.rewardXp] to each. All three documents are
  /// written together, and an account can do this once.
  Future<UserSession> redeemReferralCode(String uid, String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) {
      throw const ReferralException('Enter a referral code first.');
    }
    final codeDoc = RegExp(r'^[A-Z0-9]+$').hasMatch(code)
        ? await _referralCodes.doc(code).get()
        : null;
    final referrerUid = codeDoc?.data()?['ownerUid'] as String?;
    if (referrerUid == null || referrerUid.isEmpty) {
      throw const ReferralException('That referral code was not found.');
    }
    if (referrerUid == uid) {
      throw const ReferralException('You cannot use your own referral code.');
    }

    const reward = ReferralReconciliationPlan.rewardXp;
    final UserSession? updated;
    try {
      updated = await _database.runTransaction((transaction) async {
        final before = _sessionFrom(await transaction.get(_users.doc(uid)));
        final redemption = await transaction.get(_redemptions.doc(uid));
        if (redemption.exists ||
            before.referralRewardClaimed ||
            before.referredBy != null) {
          return null;
        }
        final after = before.copyWith(
          xp: before.xp + reward,
          friendIds: {...before.friendIds, referrerUid}.toList(),
          referredBy: referrerUid,
          referralRewardClaimed: true,
        );
        transaction
          ..update(_users.doc(uid), {
            'xp': after.xp,
            'friendIds': after.friendIds,
            'referredBy': referrerUid,
            'referralRewardClaimed': true,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          // The referrer's profile is private, so this has to work unseen.
          ..update(_users.doc(referrerUid), {
            'xp': FieldValue.increment(reward),
            'friendIds': FieldValue.arrayUnion([uid]),
            'updatedAt': FieldValue.serverTimestamp(),
          })
          ..set(_redemptions.doc(uid), {
            'inviteeUid': uid,
            'referrerUid': referrerUid,
            'code': code,
            'rewardXp': reward,
            'createdAt': FieldValue.serverTimestamp(),
          });
        return after;
      });
    } on FirebaseException catch (error) {
      if (error.code != 'not-found') rethrow;
      throw const ReferralException('The inviting account could not be found.');
    }
    if (updated == null) {
      throw const ReferralException(
        'This account has already used a referral reward.',
      );
    }
    return updated;
  }

  /// Repairs the invited learner's side of a referral that an older version
  /// of the app overwrote. The redemption record is the authority, so this is
  /// safe to repeat and never links arbitrary accounts.
  Future<void> reconcileReferralFriendLink(String uid) async {
    final redemption = (await _redemptions.doc(uid).get()).data();
    if (redemption == null) return;
    await _database.runTransaction((transaction) async {
      final profile = (await transaction.get(_users.doc(uid))).data();
      if (profile == null) return;
      final plan = ReferralReconciliationPlan.fromDocuments(
        inviteeUid: uid,
        redemption: redemption,
        invitee: profile,
      );
      if (plan == null || !plan.needsInviteeUpdate(profile)) return;
      transaction.update(_users.doc(uid), {
        'xp': plan.repairedInviteeXp,
        'friendIds': plan.inviteeFriendIds,
        'referredBy': plan.referrerUid,
        'referralRewardClaimed': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ---------------------------------------------------------------- helpers

  static UserSession _sessionFrom(_Doc doc) {
    final data = doc.data();
    if (data == null) throw StateError('Profile not found.');
    return UserSession.fromJson(data);
  }

  static int _intValue(Object? value) => (value as num?)?.toInt() ?? 0;

  static List<List<String>> _chunked(List<String> values, int size) => [
    for (var start = 0; start < values.length; start += size)
      values.skip(start).take(size).toList(),
  ];

  static String _avatarForUser(String uid, String seed) {
    const avatars = [
      '\u{1F464}',
      '\u{1F6F0}',
      '\u{1F9E0}',
      '\u{1F680}',
      '\u{2699}',
      '\u{1F6E1}',
    ];
    final hash = uid.hashCode ^ seed.hashCode;
    return avatars[hash.abs() % avatars.length];
  }
}
