import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/session/hint_service.dart';
import 'package:ngecode_juh/core/session/level_session.dart';
import 'package:ngecode_juh/core/session/module_activity.dart';

/// Answers with [replies] in turn. A null reply is an unreachable tutor.
class _FakeTutor extends HintService {
  final List<String?> replies;
  final List<({String code, int attempts, List<String> previous})> requests =
      [];

  _FakeTutor(this.replies);

  @override
  Future<SocraticHint?> fetchSocraticHint({
    required String moduleId,
    required String currentCode,
    int attemptCount = 0,
    List<String> previousHints = const [],
  }) async {
    requests.add((
      code: currentCode,
      attempts: attemptCount,
      previous: previousHints,
    ));
    final reply = replies[requests.length - 1];
    return reply == null
        ? null
        : SocraticHint(hintTitle: 'Hint', hintMessage: reply);
  }
}

void main() {
  final module = Curriculum.byId('m1');

  void allow({
    required void Function() onGranted,
    required void Function() onCancelled,
  }) => onGranted();

  LevelSession open(
    _FakeTutor tutor, {
    HintGate? gate,
    ModuleActivity? earlier,
    bool isReplay = false,
  }) {
    final session = LevelSession(
      module: module,
      unlockHint: gate ?? allow,
      hintService: tutor,
      earlier: earlier,
      isReplay: isReplay,
    );
    addTearDown(session.dispose);
    return session;
  }

  test('each hint builds on the ones before', () async {
    final tutor = _FakeTutor(['broad', 'narrower', 'focused']);
    final session = open(tutor)..recordFailedRun();

    session.getHint(() => 'first try');
    expect(session.isLoadingHint, isTrue);
    expect(session.canGetHint, isFalse);
    await pumpEventQueue();
    session
      ..recordFailedRun()
      ..getHint(() => 'second try');
    await pumpEventQueue();
    session.getHint(() => 'third try');
    await pumpEventQueue();

    expect(
      [for (final hint in session.hints) hint.message],
      ['broad', 'narrower', 'focused'],
    );
    expect(tutor.requests[0].code, 'first try');
    expect(tutor.requests[0].attempts, 1);
    expect(tutor.requests[0].previous, isEmpty);
    expect(tutor.requests[2].attempts, 2);
    expect(tutor.requests[2].previous, ['broad', 'narrower']);
    expect(session.canGetHint, isFalse);

    session.getHint(() => 'fourth try');
    await pumpEventQueue();
    expect(tutor.requests, hasLength(LevelSession.maxHints));
  });

  test("falls back to the lesson's hint once", () async {
    final session = open(_FakeTutor([null]))..getHint(() => '');
    await pumpEventQueue();

    expect(session.hints.single.message, module.hint);
    expect(session.hints.single.isAi, isFalse);
    expect(session.canGetHint, isFalse);
    expect(session.activity!.lessonHints, 1);
    expect(session.activity!.aiHints, 0);
  });

  test('a cancelled ad gives no hint and lets the learner retry', () {
    final session = open(
      _FakeTutor([]),
      gate: ({required onGranted, required onCancelled}) => onCancelled(),
    )..getHint(() => '');

    expect(session.hints, isEmpty);
    expect(session.canGetHint, isTrue);
    expect(session.activity!.hints, 0);
  });

  testWidgets('the clock stops for ads, in the background and at the end', (
    tester,
  ) async {
    late void Function() finishAd;
    final session = LevelSession(
      module: module,
      unlockHint: ({required onGranted, required onCancelled}) =>
          finishAd = onGranted,
      hintService: _FakeTutor(['hint']),
    );
    Future<void> expectAfterTenSeconds(int seconds) async {
      await tester.pump(const Duration(seconds: 10));
      expect(session.elapsedMs, seconds * 1000);
    }

    await expectAfterTenSeconds(10);
    session.getHint(() => '');
    await expectAfterTenSeconds(10);
    finishAd();
    await expectAfterTenSeconds(20);
    session.inBackground = true;
    await expectAfterTenSeconds(20);
    session.inBackground = false;
    await expectAfterTenSeconds(30);
    session.markSolved();
    await expectAfterTenSeconds(30);
    session.inBackground = false;
    await expectAfterTenSeconds(30);
    session.dispose();
  });

  test('adds up over visits until the level is solved', () {
    const earlier = ModuleActivity(
      sessions: 2,
      failedRuns: 4,
      aiHints: 1,
      activeMs: 60000,
    );
    final session = open(_FakeTutor([]), earlier: earlier)
      ..recordFailedRun()
      ..recordLessonHints(2);

    var activity = session.activity!;
    expect(activity.sessions, 3);
    expect(activity.failedRuns, 5);
    expect(activity.hints, 3);
    expect(activity.activeMs, 60000);
    expect(activity.isSolved, isFalse);
    expect(activity.isAheadOf(earlier), isTrue);

    session.markSolved();
    activity = session.activity!;
    expect(activity.isSolved, isTrue);
    expect(earlier.isAheadOf(activity), isFalse);
  });

  test('replays of a cleared level do not change its numbers', () async {
    final solved = ModuleActivity(
      sessions: 1,
      failedRuns: 2,
      solvedAt: DateTime(2026, 7, 18),
    );
    final tutor = _FakeTutor(['hint']);
    final session = open(tutor, earlier: solved, isReplay: true)
      ..recordFailedRun()
      ..getHint(() => '');
    await pumpEventQueue();
    expect(session.activity, same(solved));
    expect(tutor.requests.single.attempts, 1);

    // Cleared before the app kept these numbers.
    expect(open(_FakeTutor([]), isReplay: true).activity, isNull);
  });

  test('ignores an answer that arrives after the level was left', () async {
    final answer = Completer<SocraticHint?>();
    late void Function() finishAd;
    final session = LevelSession(
      module: module,
      unlockHint: ({required onGranted, required onCancelled}) =>
          finishAd = onGranted,
      hintService: _SlowTutor(answer.future),
    )..getHint(() => '');
    finishAd();
    session.dispose();
    answer.complete(const SocraticHint(hintTitle: 'a', hintMessage: 'b'));
    await pumpEventQueue();

    final left = LevelSession(
      module: module,
      unlockHint: ({required onGranted, required onCancelled}) =>
          finishAd = onGranted,
      hintService: _FakeTutor([]),
    )..getHint(() => '');
    left.dispose();
    finishAd();
    await pumpEventQueue();
  });
}

class _SlowTutor extends HintService {
  final Future<SocraticHint?> answer;

  _SlowTutor(this.answer);

  @override
  Future<SocraticHint?> fetchSocraticHint({
    required String moduleId,
    required String currentCode,
    int attemptCount = 0,
    List<String> previousHints = const [],
  }) => answer;
}
