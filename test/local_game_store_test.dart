import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:khelkadam/core/local_game_store.dart';
import 'package:khelkadam/features/quiz/question_bank.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('all 500 cleared levels can use distinct questions', () {
    final store = LocalGameStore(sqlite3.openInMemory());
    addTearDown(store.close);
    final bank = QuestionBank.parse(
      File(QuestionBank.assetPath).readAsStringSync(),
    );
    const group = AgeGroup.older;
    final ids = bank.questionsFor(group).map((question) => question.id).toSet();
    final now = DateTime.utc(2026, 11, 30);
    final session = store.startSession(now);
    final used = <int>{};
    final random = Random(88);
    for (var level = 1; level <= 500; level++) {
      final history = store.questionHistory(group, level, ids);
      final question = bank.drawForLevel(group, level, history, random);
      expect(
        used.add(question.id),
        isTrue,
        reason: 'Level $level repeated a question',
      );
      final attempt = store.startAttempt(
        session,
        group,
        level,
        question.id,
        now,
      );
      store.finishAttempt(attempt, AttemptOutcome.correct, now, stars: 1);
    }
    expect(used, ids);
    expect(store.readProgress().totalStars, 500);
  });

  test(
    'reopen rotates an interrupted question and clears reserve it for its level',
    () {
      final db = sqlite3.openInMemory();
      final store = LocalGameStore(db);
      addTearDown(store.close);
      final bank = QuestionBank.parse(
        File(QuestionBank.assetPath).readAsStringSync(),
      );
      const group = AgeGroup.early;
      final ids = bank
          .questionsFor(group)
          .map((question) => question.id)
          .toSet();
      final random = Random(42);
      final now = DateTime.utc(2026, 11, 30);
      final session = store.startSession(now);
      final first = bank.drawForLevel(
        group,
        1,
        store.questionHistory(group, 1, ids),
        random,
      );
      store.startAttempt(session, group, 1, first.id, now);

      final reopened = LocalGameStore(db);
      final newSession = reopened.startSession(now);
      final replacement = bank.drawForLevel(
        group,
        1,
        reopened.questionHistory(group, 1, ids),
        random,
      );
      expect(replacement.id, isNot(first.id));
      final attempt = reopened.startAttempt(
        newSession,
        group,
        1,
        replacement.id,
        now,
      );
      reopened.finishAttempt(attempt, AttemptOutcome.correct, now, stars: 2);
      expect(
        bank
            .drawForLevel(
              group,
              1,
              reopened.questionHistory(group, 1, ids),
              random,
            )
            .id,
        replacement.id,
      );
      final levelTwo = bank.drawForLevel(
        group,
        2,
        reopened.questionHistory(group, 2, ids),
        random,
      );
      expect(levelTwo.id, isNot(replacement.id));
    },
  );
  test(
    'recovery preserves checkpointed time without marking a level clear',
    () {
      final database = sqlite3.openInMemory();
      final store = LocalGameStore(database);
      addTearDown(store.close);
      final start = DateTime.utc(2026, 11, 29, 12);
      final session = store.startSession(start);
      final attempt = store.startAttempt(
        session,
        AgeGroup.older,
        1,
        1001,
        start,
      );
      store.recordSegment(attempt, start, const Duration(seconds: 5));

      final recovered = LocalGameStore(database);
      final rows = database.select(
        'SELECT outcome, ended_at_ms FROM level_attempts WHERE id = ?',
        [attempt],
      );
      expect(rows.single['outcome'], 'abandoned');
      expect(rows.single['ended_at_ms'], start.millisecondsSinceEpoch + 5000);
      final report = recovered.report(start.add(const Duration(minutes: 1)));
      expect(report.activeTime, const Duration(seconds: 5));
      expect(report.answered, 0);
      expect(report.firstClears, 0);
      expect(recovered.readProgress().isUnlocked(AgeGroup.older, 2), isFalse);
    },
  );

  test('clips active time at the cutoff and records only new stars', () {
    final store = LocalGameStore(sqlite3.openInMemory());
    addTearDown(store.close);
    final now = DateTime.utc(2026, 11, 29, 12);
    final cutoff = now.subtract(const Duration(hours: 24));
    final before = cutoff.subtract(const Duration(seconds: 4));
    final after = cutoff.add(const Duration(seconds: 4));
    final session = store.startSession(before);
    final first = store.startAttempt(session, AgeGroup.early, 1, 1, before);
    store.recordSegment(first, before, const Duration(seconds: 8));
    store.finishAttempt(first, AttemptOutcome.correct, after, stars: 2);
    store.finishAttempt(first, AttemptOutcome.correct, after, stars: 3);
    final replay = store.startAttempt(session, AgeGroup.early, 1, 2, after);
    store.recordSegment(replay, after, const Duration(seconds: 3));
    store.finishAttempt(
      replay,
      AttemptOutcome.correct,
      after.add(const Duration(seconds: 3)),
      stars: 3,
    );
    final timeout = store.startAttempt(session, AgeGroup.early, 2, 3, after);
    store.finishAttempt(timeout, AttemptOutcome.timeout, after);
    final report = store.report(now, window: const Duration(hours: 24));
    expect(report.levels, 2);
    expect(report.sessions, 1);
    expect(report.stars, 3);
    expect(report.firstClears, 1);
    expect(report.answered, 2);
    expect(report.activeTime, const Duration(seconds: 7));
    expect(store.readProgress().stars(AgeGroup.early, 1), 3);
  });
}
