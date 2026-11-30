import 'package:sqlite3/sqlite3.dart';

import '../features/quiz/progression.dart';
import '../features/quiz/question_bank.dart';

enum AttemptOutcome { correct, wrong, timeout, abandoned }

typedef PlayReport = ({
  int levels,
  int stars,
  int correct,
  int answered,
  int sessions,
  int firstClears,
  Duration activeTime,
});

/// Owns the device-local database. The caller owns its lifecycle.
class LocalGameStore {
  LocalGameStore(this._database) {
    _database.execute('''
      PRAGMA foreign_keys = ON;
      CREATE TABLE IF NOT EXISTS child_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        display_name TEXT NOT NULL,
        age_years INTEGER NOT NULL CHECK (age_years BETWEEN 3 AND 9)
      );
      CREATE TABLE IF NOT EXISTS settings (
        name TEXT PRIMARY KEY,
        value TEXT NOT NULL
      );
      CREATE TABLE IF NOT EXISTS level_progress (
        age_group TEXT NOT NULL,
        level_number INTEGER NOT NULL CHECK (level_number BETWEEN 1 AND $levelCount),
        best_stars INTEGER NOT NULL CHECK (best_stars BETWEEN 1 AND 3),
        first_completed_at_ms INTEGER NOT NULL,
        last_completed_at_ms INTEGER NOT NULL,
        PRIMARY KEY (age_group, level_number)
      );
      CREATE TABLE IF NOT EXISTS play_sessions (
        id INTEGER PRIMARY KEY,
        started_at_ms INTEGER NOT NULL
      );
      CREATE TABLE IF NOT EXISTS level_attempts (
        id INTEGER PRIMARY KEY,
        session_id INTEGER NOT NULL REFERENCES play_sessions(id),
        age_group TEXT NOT NULL,
        level_number INTEGER NOT NULL,
        question_id INTEGER NOT NULL,
        started_at_ms INTEGER NOT NULL,
        ended_at_ms INTEGER,
        outcome TEXT,
        stars_gained INTEGER NOT NULL DEFAULT 0,
        first_clear INTEGER NOT NULL DEFAULT 0
      );
      CREATE TABLE IF NOT EXISTS activity_segments (
        id INTEGER PRIMARY KEY,
        attempt_id INTEGER NOT NULL REFERENCES level_attempts(id),
        started_at_ms INTEGER NOT NULL,
        ended_at_ms INTEGER NOT NULL
      );
      CREATE INDEX IF NOT EXISTS attempt_start ON level_attempts(started_at_ms);
      CREATE INDEX IF NOT EXISTS attempt_end ON level_attempts(ended_at_ms);
      CREATE INDEX IF NOT EXISTS attempt_group ON level_attempts(age_group, id);
      CREATE INDEX IF NOT EXISTS segment_end ON activity_segments(ended_at_ms);
      UPDATE level_attempts SET outcome = 'abandoned', ended_at_ms = COALESCE(
        (SELECT MAX(ended_at_ms) FROM activity_segments WHERE attempt_id = level_attempts.id), started_at_ms
      ) WHERE outcome IS NULL;
    ''');
    final sql =
        _database
                .select(
                  "SELECT sql FROM sqlite_master WHERE name = 'level_progress'",
                )
                .single['sql']
            as String;
    if (sql.contains('BETWEEN 1 AND 10)')) {
      _database.execute('''
        BEGIN IMMEDIATE;
        ALTER TABLE level_progress RENAME TO old_level_progress;
        ${sql.replaceFirst('BETWEEN 1 AND 10)', 'BETWEEN 1 AND $levelCount)')};
        INSERT INTO level_progress SELECT * FROM old_level_progress;
        DROP TABLE old_level_progress;
        COMMIT;
      ''');
    }
  }

  final Database _database;

  QuestionHistory questionHistory(
    AgeGroup group,
    int level,
    Set<int> validIds,
  ) {
    final completed = <int, int>{};
    final assigned = <int>{};
    final seenOnOtherLevels = <int>{};
    int? lastOnLevel;
    for (final row in _database.select(
      'SELECT question_id, level_number, outcome FROM level_attempts WHERE age_group = ? ORDER BY id',
      [group.assetValue],
    )) {
      final question = row['question_id'] as int;
      if (!validIds.contains(question)) continue;
      final playedLevel = row['level_number'] as int;
      if (playedLevel == level) {
        lastOnLevel = question;
      } else if (row['outcome'] == AttemptOutcome.correct.name ||
          row['outcome'] == AttemptOutcome.wrong.name) {
        seenOnOtherLevels.add(question);
      }
      if (playedLevel >= 1 &&
          playedLevel <= levelCount &&
          row['outcome'] == AttemptOutcome.correct.name &&
          !completed.containsKey(playedLevel) &&
          assigned.add(question)) {
        completed[playedLevel] = question;
      }
    }
    return QuestionHistory(
      completed: completed,
      seenOnOtherLevels: seenOnOtherLevels,
      lastOnLevel: lastOnLevel,
    );
  }

  int startSession(DateTime at) {
    _database.execute('INSERT INTO play_sessions (started_at_ms) VALUES (?)', [
      at.millisecondsSinceEpoch,
    ]);
    return _database.lastInsertRowId;
  }

  int startAttempt(
    int session,
    AgeGroup group,
    int level,
    int question,
    DateTime at,
  ) {
    _database.execute(
      'INSERT INTO level_attempts (session_id, age_group, level_number, question_id, started_at_ms) VALUES (?, ?, ?, ?, ?)',
      [session, group.assetValue, level, question, at.millisecondsSinceEpoch],
    );
    return _database.lastInsertRowId;
  }

  void recordSegment(int attempt, DateTime start, Duration elapsed) {
    if (elapsed.inMilliseconds <= 0) return;
    final from = start.millisecondsSinceEpoch;
    _database.execute(
      'INSERT INTO activity_segments (attempt_id, started_at_ms, ended_at_ms) VALUES (?, ?, ?)',
      [attempt, from, from + elapsed.inMilliseconds],
    );
  }

  void finishAttempt(
    int attempt,
    AttemptOutcome outcome,
    DateTime at, {
    int stars = 0,
  }) {
    _database.execute('BEGIN IMMEDIATE');
    try {
      final rows = _database.select(
        'SELECT age_group, level_number FROM level_attempts WHERE id = ? AND outcome IS NULL',
        [attempt],
      );
      if (rows.isNotEmpty) {
        final group = rows.single['age_group'] as String;
        final level = rows.single['level_number'] as int;
        var gained = 0;
        var first = 0;
        if (outcome == AttemptOutcome.correct) {
          final best = _database.select(
            'SELECT best_stars FROM level_progress WHERE age_group = ? AND level_number = ?',
            [group, level],
          );
          final previous = best.isEmpty ? 0 : best.single['best_stars'] as int;
          gained = stars > previous ? stars - previous : 0;
          first = previous == 0 ? 1 : 0;
          recordClear(
            AgeGroup.values.byName(_groupName(group)),
            level,
            stars,
            at,
          );
        }
        _database.execute(
          'UPDATE level_attempts SET outcome = ?, ended_at_ms = ?, stars_gained = ?, first_clear = ? WHERE id = ?',
          [outcome.name, at.millisecondsSinceEpoch, gained, first, attempt],
        );
      }
      _database.execute('COMMIT');
    } catch (_) {
      _database.execute('ROLLBACK');
      rethrow;
    }
  }

  PlayReport report(DateTime now, {Duration? window}) {
    final end = now.millisecondsSinceEpoch;
    final start = window == null
        ? -8640000000000000
        : end - window.inMilliseconds;
    final answers = _database
        .select(
          '''
      SELECT COALESCE(SUM(stars_gained), 0) AS stars,
        COALESCE(SUM(first_clear), 0) AS clears,
        COUNT(CASE WHEN outcome = 'correct' THEN 1 END) AS correct,
        COUNT(CASE WHEN outcome IN ('correct', 'wrong') THEN 1 END) AS answered
      FROM level_attempts WHERE ended_at_ms BETWEEN ? AND ?
    ''',
          [start, end],
        )
        .single;
    final levels = _database.select(
      'SELECT COUNT(*) AS total FROM level_attempts WHERE started_at_ms BETWEEN ? AND ?',
      [start, end],
    ).single;
    final sessions = _database
        .select(
          '''
      SELECT COUNT(*) AS total FROM (
        SELECT session_id FROM level_attempts WHERE started_at_ms BETWEEN ? AND ?
        UNION SELECT a.session_id FROM activity_segments s JOIN level_attempts a ON a.id = s.attempt_id
          WHERE s.ended_at_ms > ? AND s.started_at_ms < ?
      )
    ''',
          [start, end, start, end],
        )
        .single;
    final time = _database
        .select(
          '''
      SELECT COALESCE(SUM(MIN(ended_at_ms, ?) - MAX(started_at_ms, ?)), 0) AS total
      FROM activity_segments WHERE ended_at_ms > ? AND started_at_ms < ?
    ''',
          [end, start, start, end],
        )
        .single;
    return (
      levels: levels['total'] as int,
      stars: answers['stars'] as int,
      correct: answers['correct'] as int,
      answered: answers['answered'] as int,
      sessions: sessions['total'] as int,
      firstClears: answers['clears'] as int,
      activeTime: Duration(milliseconds: time['total'] as int),
    );
  }

  ({String name, int age})? readProfile() {
    final rows = _database.select('SELECT * FROM child_profile WHERE id = 1');
    if (rows.isEmpty) return null;
    return (
      name: rows.single['display_name'] as String,
      age: rows.single['age_years'] as int,
    );
  }

  void saveProfile(String name, int age) {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    final group = age <= 5
        ? AgeGroup.early
        : age <= 7
        ? AgeGroup.middle
        : AgeGroup.older;
    _database.execute('BEGIN');
    try {
      _database.execute(
        'INSERT INTO child_profile VALUES (1, ?, ?) ON CONFLICT(id) DO UPDATE SET display_name = excluded.display_name, age_years = excluded.age_years',
        [name.trim(), age],
      );
      saveSetting('group', group.assetValue);
      _database.execute('COMMIT');
    } catch (_) {
      _database.execute('ROLLBACK');
      rethrow;
    }
  }

  String? setting(String name) {
    final rows = _database.select('SELECT value FROM settings WHERE name = ?', [
      name,
    ]);
    return rows.isEmpty ? null : rows.single['value'] as String;
  }

  void saveSetting(String name, String value) => _database.execute(
    'INSERT INTO settings VALUES (?, ?) ON CONFLICT(name) DO UPDATE SET value = excluded.value',
    [name, value],
  );

  Progression readProgress() {
    final progress = Progression();
    for (final row in _database.select(
      'SELECT * FROM level_progress ORDER BY level_number',
    )) {
      final group = AgeGroup.values.byName(
        _groupName(row['age_group'] as String),
      );
      progress.recordClear(
        group,
        row['level_number'] as int,
        row['best_stars'] as int,
      );
    }
    return progress;
  }

  String _groupName(String value) =>
      AgeGroup.values.singleWhere((group) => group.assetValue == value).name;

  void recordClear(AgeGroup group, int level, int stars, DateTime at) =>
      _database.execute(
        '''
    INSERT INTO level_progress VALUES (?, ?, ?, ?, ?)
    ON CONFLICT(age_group, level_number) DO UPDATE SET
      best_stars = MAX(best_stars, excluded.best_stars),
      last_completed_at_ms = excluded.last_completed_at_ms
  ''',
        [
          group.assetValue,
          level,
          stars,
          at.millisecondsSinceEpoch,
          at.millisecondsSinceEpoch,
        ],
      );

  void close() => _database.close();
}
