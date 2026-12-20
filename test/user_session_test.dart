import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/cybersecurity/cyber_room.dart';
import 'package:ngecode_juh/core/session/module_activity.dart';
import 'package:ngecode_juh/core/session/user_session.dart';

void main() {
  final m1 = Curriculum.byId('m1');

  group('UserSession', () {
    test('displayName derives from the email local part', () {
      const user = UserSession(email: 'student@school.edu');
      expect(user.displayName, 'student');
    });

    test('displayName prefers the Google profile name when present', () {
      const user = UserSession(
        email: 'student@school.edu',
        name: 'Raynold Kabai',
      );
      expect(user.displayName, 'Raynold Kabai');
    });

    test('displayName falls back to email when the profile name is blank', () {
      const user = UserSession(email: 'student@school.edu', name: '  ');
      expect(user.displayName, 'student');
    });

    test('publicName never gives away the email address', () {
      const email = 'student@school.edu';
      expect(const UserSession(email: email).publicName, 'Coder');
      expect(const UserSession(email: email, name: ' Ray ').publicName, 'Ray');
      expect(
        UserSession(email: email, name: '\u{1F680}' * 100).publicName.runes,
        hasLength(UserSession.maxNameLength),
      );
    });

    test('withCompletion adds XP and records the module', () {
      const user = UserSession(
        email: 'a@b.com',
        name: 'Ray',
        photoUrl: 'https://example.com/p.png',
        xp: 10,
      );
      final updated = user.withCompletion(
        m1,
        score: 90,
        linesUsed: 6,
        executionMs: 30000,
        activity: const ModuleActivity(failedRuns: 2),
      );

      expect(updated.name, 'Ray');
      expect(updated.photoUrl, 'https://example.com/p.png');
      expect(updated.xp, 100);
      expect(updated.completedModuleIds, ['m1']);
      expect(updated.moduleScores, {'m1': 90});
      expect(updated.modulePerformance['m1']!.accuracy, 0.9);
      expect(updated.modulePerformance['m1']!.attempts, 1);
      expect(updated.moduleActivity['m1']!.failedRuns, 2);
    });

    test('withCompletion pays a replay only for a better score', () {
      UserSession play(UserSession user, int score, int executionMs) =>
          user.withCompletion(
            m1,
            score: score,
            linesUsed: 6,
            executionMs: executionMs,
          );
      const user = UserSession(email: 'a@b.com');
      final first = play(user, 60, 30000);
      final worse = play(first, 40, 1000);
      final better = play(worse, 75, 20000);

      expect(worse.xp, 60);
      expect(worse.modulePerformance['m1']!.score, 60);
      expect(worse.modulePerformance['m1']!.executionMs, 30000);
      expect(better.xp, 75);
      expect(better.completedModuleIds, ['m1']);
      expect(better.modulePerformance['m1']!.executionMs, 20000);
      expect(better.modulePerformance['m1']!.attempts, 3);
    });

    test('withActivity increments once per consecutive calendar day', () {
      final first = const UserSession(
        email: 'a@b.com',
      ).withActivity(now: DateTime(2026, 7, 18, 9));
      final sameDay = first.withActivity(now: DateTime(2026, 7, 18, 22));
      final nextDay = sameDay.withActivity(now: DateTime(2026, 7, 19, 8));

      expect(first.streak, 1);
      expect(sameDay.streak, 1);
      expect(nextDay.streak, 2);
      expect(nextDay.bestStreak, 2);
    });

    test('withActivity resets after a missed day', () {
      final first = const UserSession(
        email: 'a@b.com',
      ).withActivity(now: DateTime(2026, 7, 18));
      final second = first.withActivity(now: DateTime(2026, 7, 19));
      final afterMiss = second.withActivity(now: DateTime(2026, 7, 21));

      expect(second.streak, 2);
      expect(afterMiss.streak, 1);
      expect(afterMiss.bestStreak, 2);
    });

    test('a Streak Freeze covers one missed day', () {
      const user = UserSession(
        email: 'a@b.com',
        streak: 5,
        bestStreak: 5,
        lastActivityDate: '2026-07-18',
        streakFreezes: 1,
      );
      final missedOne = user.withActivity(now: DateTime(2026, 7, 20));
      expect(missedOne.streak, 6);
      expect(missedOne.streakFreezes, 0);

      final missedTwo = user.withActivity(now: DateTime(2026, 7, 21));
      expect(missedTwo.streak, 1);
      expect(missedTwo.streakFreezes, 1);

      final nextDay = user.withActivity(now: DateTime(2026, 7, 19));
      expect(nextDay.streak, 6);
      expect(nextDay.streakFreezes, 1);
    });

    test('withActivity ignores a clock that was set back', () {
      const user = UserSession(
        email: 'a@b.com',
        streak: 5,
        bestStreak: 5,
        lastActivityDate: '2026-07-18',
      );
      expect(user.withActivity(now: DateTime(2026, 7, 10)), same(user));
    });
  });

  group('progress made without a connection', () {
    final m4 = Curriculum.byId('m4');
    const account = UserSession(email: 'a@b.com', xp: 500);
    final local = account.withCompletion(
      m4,
      score: 120,
      linesUsed: 8,
      executionMs: 40000,
    );

    test('is found and added to the account', () {
      expect(local.completionsMissingFrom(account), [m4]);
      final merged = account.withUnsyncedProgress(local);
      expect(merged.xp, 620);
      expect(merged.completedModuleIds, ['m4']);
      expect(local.completionsMissingFrom(merged), isEmpty);
    });

    test('never takes anything away from the account', () {
      final richer = account
          .withCompletion(m4, score: 150, linesUsed: 5, executionMs: 9000)
          .withBadge('First Flag');
      final merged = richer.withUnsyncedProgress(local);
      expect(merged.xp, richer.xp);
      expect(merged.moduleScores, {'m4': 150});
      expect(merged.badges, ['First Flag']);
    });

    test('keeps whichever room progress is further along', () {
      const early = CyberRoomProgress(completedTasks: [0], elapsedSeconds: 40);
      const late = CyberRoomProgress(
        completedTasks: [0, 1],
        elapsedSeconds: 90,
      );
      UserSession at(CyberRoomProgress progress) =>
          account.withCyberRoomProgress('cyber-warmup', progress);
      for (final (remote, device) in [(early, late), (late, early)]) {
        final merged = at(remote).withUnsyncedProgress(at(device));
        expect(merged.cyberRoomProgress['cyber-warmup']!.completedTasks, [
          0,
          1,
        ]);
      }
    });

    test('survives being stored', () {
      final restored = UserSession.fromJson(local.toJson());
      expect(restored.toJson(), local.toJson());
    });
  });
}
