import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/curriculum/curriculum_module.dart';
import 'package:ngecode_juh/core/curriculum/language_track.dart';
import 'package:ngecode_juh/core/cybersecurity/cyber_room.dart';
import 'package:ngecode_juh/core/session/module_activity.dart';
import 'package:ngecode_juh/core/session/user_session.dart';
import 'package:ngecode_juh/core/social/code_golf.dart';
import 'package:ngecode_juh/data/repositories/user_repository.dart';

const amira = 'amira-0000-0000-0000-000000a';
const badrul = 'badrul-000-0000-0000-000000b';

final m1 = Curriculum.byId('m1');
final m4 = Curriculum.byId('m4');

/// What firestore.rules does with these writes is covered in test/rules. The
/// tests here are about what the app sends and gets back.
void main() {
  late FakeFirebaseFirestore firestore;
  late UserRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = UserRepository(firestore: firestore);
  });

  Future<Map<String, dynamic>?> read(String path) async =>
      (await firestore.doc(path).get()).data();

  Future<void> save(String uid, UserSession user) =>
      firestore.doc('users/$uid').set(user.toJson());

  Future<UserSession> clear(
    String uid,
    CurriculumModule module, {
    required int score,
    int executionMs = 30000,
    ModuleActivity? activity,
  }) => repository.recordModuleCompletion(
    uid: uid,
    module: module,
    score: score,
    linesUsed: 6,
    executionMs: executionMs,
    activity: activity,
  );

  group('signing in', () {
    test('creates a new profile without any progress', () async {
      final session = await repository.syncUserSession(
        amira,
        const UserSession(
          email: 'amira@example.com',
          name: 'Amira',
          xp: 5000,
          streakFreezes: 9,
        ),
      );

      expect(session.name, 'Amira');
      expect(session.xp, 0);
      final stored = await read('users/$amira');
      expect(stored!['xp'], 0);
      expect(stored['streakFreezes'], 0);
      expect(stored['email'], 'amira@example.com');
      expect(stored['referralCode'], 'NGAMIRA000');
    });

    test('saves levels that were cleared without a connection', () async {
      await save(amira, const UserSession(email: 'amira@example.com'));
      final offline = const UserSession(email: 'amira@example.com')
          .withCompletion(m1, score: 80, linesUsed: 6, executionMs: 1000)
          .withCompletion(m4, score: 90, linesUsed: 9, executionMs: 1000);

      final session = await repository.syncUserSession(amira, offline);

      expect(session.xp, 170);
      expect(session.completedModuleIds, ['m1', 'm4']);
      final stored = await read('users/$amira');
      expect(stored!['xp'], 170);
      expect(stored['moduleScores'], {'m1': 80, 'm4': 90});
    });

    test('keeps the better of two scores, and never pays twice', () async {
      await save(
        amira,
        const UserSession(
          email: 'amira@example.com',
        ).withCompletion(m1, score: 95, linesUsed: 6, executionMs: 1000),
      );
      final otherDevice = const UserSession(
        email: 'amira@example.com',
      ).withCompletion(m1, score: 40, linesUsed: 6, executionMs: 1000);

      final session = await repository.syncUserSession(amira, otherDevice);

      expect(session.xp, 95);
      expect(session.moduleScores, {'m1': 95});
    });

    test('keeps room progress, and replaces an old referral code', () async {
      await save(amira, const UserSession(email: 'amira@example.com'));
      await firestore.doc('referralCodes/NGAMIRA000').set({
        'ownerUid': amira,
        'ownerEmail': 'amira@example.com',
        'ownerName': 'Amira',
      });

      await repository.syncUserSession(
        amira,
        const UserSession(email: 'amira@example.com').withCyberRoomProgress(
          'cyber-warmup',
          const CyberRoomProgress(completedTasks: [0], elapsedSeconds: 30),
        ),
      );
      await pumpEventQueue();

      final stored = await read('users/$amira');
      expect(stored!['cyberRoomProgress']['cyber-warmup']['completedTasks'], [
        0,
      ]);
      final code = await read('referralCodes/NGAMIRA000');
      expect(code!.keys, unorderedEquals(['ownerUid', 'updatedAt']));
    });
  });

  group('completing a module', () {
    setUp(() => save(amira, const UserSession(email: 'amira@example.com')));

    test('adds XP, the score and what it took', () async {
      final session = await clear(
        amira,
        m1,
        score: 70,
        activity: const ModuleActivity(sessions: 2, failedRuns: 3, aiHints: 1),
      );

      expect(session.xp, 70);
      expect(session.moduleActivity['m1']!.failedRuns, 3);
      final stored = await read('users/$amira');
      expect(stored!['completedModuleIds'], ['m1']);
      expect(stored['lastModuleId'], 'm1');
      expect(stored['modulePerformance']['m1']['score'], 70);
      expect(stored['moduleActivity']['m1']['sessions'], 2);
      expect(stored['achievementIds'], isNotEmpty);
    });

    test('pays a replay only for the improvement', () async {
      await clear(amira, m1, score: 70);
      expect((await clear(amira, m1, score: 50)).xp, 70);
      final session = await clear(amira, m1, score: 90);

      expect(session.xp, 90);
      expect(session.completedModuleIds, ['m1']);
      expect(session.modulePerformance['m1']!.attempts, 3);
    });

    test('works on the stored profile, not on an old copy', () async {
      await clear(amira, m1, score: 70);
      // The other tab has not heard about m1 yet.
      final session = await clear(amira, m4, score: 100);
      expect(session.xp, 170);
      expect(session.completedModuleIds, ['m1', 'm4']);
    });
  });

  test('a second visit on the same day does not count', () async {
    await save(amira, const UserSession(email: 'amira@example.com'));
    final first = await repository.recordActivity(amira);
    final second = await repository.recordActivity(amira);

    expect(first.streak, 1);
    expect(first.lastActivityDate, isNotNull);
    expect(second.streak, 1);
    expect(second.lastActivityDate, first.lastActivityDate);
  });

  test('a streak freeze costs XP for good', () async {
    await save(
      amira,
      UserSession(
        email: 'amira@example.com',
        xp: UserRepository.streakFreezeCost + 30,
      ),
    );

    final session = await repository.purchaseStreakFreeze(amira);
    expect(session!.xp, 30);
    expect(session.streakFreezes, 1);
    expect(await repository.purchaseStreakFreeze(amira), isNull);
    final stored = await read('users/$amira');
    expect(stored!['xp'], 30);
    expect(stored['streakFreezes'], 1);
  });

  group('public profiles', () {
    test('never contain the email address', () async {
      const user = UserSession(
        email: 'amira@example.com',
        photoUrl: 'http://example.com/photo.png',
        xp: 120,
        completedModuleIds: ['m1'],
      );
      await repository.publishProfile(amira, user);

      final public = await read('publicProfiles/$amira');
      expect('$public', isNot(contains('amira@example.com')));
      expect(public!['displayName'], 'Coder');
      expect(public['photoUrl'], isNull);
      expect(public['xp'], 120);
      expect(public['completedCount'], 1);
    });

    test('rank the leaderboard, with the learner always on it', () async {
      for (var i = 1; i <= 51; i++) {
        await repository.publishProfile(
          'learner-$i',
          UserSession(email: 'l$i@example.com', name: 'Learner $i', xp: i * 10),
        );
      }
      final entries = await repository
          .streamGlobalLeaderboard(
            currentUid: 'learner-1',
            currentUser: const UserSession(
              email: 'l1@example.com',
              name: 'Learner 1',
              xp: 10,
            ),
          )
          .first;

      expect(entries, hasLength(51));
      expect(entries.first.name, 'Learner 51');
      expect(entries.first.rank, 1);
      expect(entries.last.name, 'Learner 1');
      expect(entries.last.rank, isNull);
      expect(entries.last.isCurrentUser, isTrue);
    });

    test('show friends from both sides', () async {
      await save(
        amira,
        const UserSession(email: 'amira@example.com', friendIds: [badrul]),
      );
      await repository.publishProfile(
        badrul,
        const UserSession(email: 'b@example.com', name: 'Badrul', xp: 60),
      );
      final friends = await repository.streamFriendsForUser(amira).first;
      expect(friends.single.displayName, 'Badrul');
      expect(friends.single.xp, 60);
    });
  });

  group('referrals', () {
    setUp(() async {
      await save(amira, const UserSession(email: 'a@example.com', xp: 100));
      await save(badrul, const UserSession(email: 'b@example.com'));
      await firestore.doc('referralCodes/NGAMIRA000').set({'ownerUid': amira});
    });

    test('reward and connect both learners', () async {
      final session = await repository.redeemReferralCode(
        badrul,
        ' ngamira000 ',
      );

      expect(session.xp, 50);
      expect(session.friendIds, [amira]);
      final referrer = await read('users/$amira');
      expect(referrer!['xp'], 150);
      expect(referrer['friendIds'], [badrul]);
      expect((await read('referralRedemptions/$badrul'))!['rewardXp'], 50);
    });

    test('work once, and explain what is wrong', () async {
      Future<void> refuses(String uid, String code, String message) =>
          expectLater(
            repository.redeemReferralCode(uid, code),
            throwsA(
              isA<ReferralException>().having(
                (error) => error.message,
                'message',
                contains(message),
              ),
            ),
          );
      await refuses(badrul, '', 'Enter a referral code');
      await refuses(badrul, 'NGNOBODY', 'not found');
      await refuses(badrul, '../users/x', 'not found');
      await refuses(amira, 'NGAMIRA000', 'your own');
      await repository.redeemReferralCode(badrul, 'NGAMIRA000');
      await refuses(badrul, 'NGAMIRA000', 'already used');
      expect((await read('users/$amira'))!['xp'], 150);
    });

    test('are restored once when an older version lost them', () async {
      await repository.redeemReferralCode(badrul, 'NGAMIRA000');
      await save(badrul, const UserSession(email: 'b@example.com'));

      await repository.reconcileReferralFriendLink(badrul);
      await repository.reconcileReferralFriendLink(badrul);

      final stored = await read('users/$badrul');
      expect(stored!['xp'], 50);
      expect(stored['friendIds'], [amira]);
    });
  });

  group('certificates', () {
    test('need a module that is cleared in the stored profile', () async {
      await save(amira, const UserSession(email: 'a@example.com'));
      await expectLater(
        repository.ensureModuleCertificate(
          uid: amira,
          // Changed on the device only.
          user: const UserSession(
            email: 'a@example.com',
            completedModuleIds: ['m1'],
          ),
          module: m1,
        ),
        throwsA(isA<CertificateException>()),
      );
    });

    test('are issued once, with the stored score', () async {
      await save(amira, const UserSession(email: 'a@example.com'));
      final user = await clear(amira, m1, score: 80);
      final issued = await repository.ensureModuleCertificate(
        uid: amira,
        user: user.copyWith(name: 'Amira'),
        module: m1,
      );
      await clear(amira, m1, score: 100);
      final again = await repository.ensureModuleCertificate(
        uid: amira,
        user: user.copyWith(name: 'Somebody Else'),
        module: m1,
      );

      expect(issued.score, 80);
      expect(issued.moduleTitle, m1.title);
      expect(again.score, 80);
      expect(again.learnerName, 'Amira');
      expect(again.issuedAt, issued.issuedAt);
      final public = await repository.fetchPublicCertificate('${amira}_m1');
      expect(public!.learnerName, 'Amira');
      expect(await repository.fetchPublicCertificate('a/b'), isNull);
      final mine = await repository.fetchCertificatesForUser(
        uid: amira,
        moduleIds: ['m1', 'm4'],
      );
      expect(mine.keys, ['${amira}_m1']);
    });
  });

  group('code golf', () {
    const user = UserSession(email: 'amira@example.com', name: 'Amira');

    Future<void> submit(String source, {int executionMs = 5000}) =>
        repository.submitCodeGolfEntry(
          uid: amira,
          user: user,
          module: m1,
          source: source,
          score: 80,
          executionMs: executionMs,
        );
    Future<CodeGolfEntry> entry() async =>
        (await repository
                .streamCodeGolfEntries(
                  track: LanguageTrack.python,
                  friendIds: [amira],
                )
                .first)
            .single;

    test('lists entries without their solution', () async {
      await submit('move.right()\n# \u{1F680}\n');

      final listed = await entry();
      expect(listed.player, 'Amira');
      expect(listed.isFriend, isTrue);
      // Counted in UTF-8 bytes, without the trailing line break.
      expect(listed.bytes, 19);
      final stored = await read('codeGolfEntries/m1_$amira');
      expect(stored!.containsKey('source'), isFalse);
      expect(
        await repository.fetchCodeGolfSource(listed),
        'move.right()\n# \u{1F680}',
      );
    });

    test('keeps the best solution of each learner', () async {
      await submit('move.right()');
      await submit('move.right()  # longer');
      expect((await entry()).bytes, 12);

      await submit('move.right()', executionMs: 4000);
      expect((await entry()).executionMs, 4000);

      await submit('a()');
      expect((await entry()).bytes, 3);
      expect(await repository.fetchCodeGolfSource(await entry()), 'a()');
    });

    test('is for levels that are solved with code', () async {
      for (final id in ['cyber-warmup', 'arduino-wokwi-starter']) {
        await repository.submitCodeGolfEntry(
          uid: amira,
          user: user,
          module: Curriculum.byId(id),
          source: 'x',
          score: 100,
          executionMs: 1000,
        );
      }
      await submit('   ');
      final all = await firestore.collection('codeGolfEntries').get();
      expect(all.docs, isEmpty);
    });
  });
}
