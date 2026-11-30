import 'dart:convert';
import 'dart:math';

enum AgeGroup {
  early('3-5'),
  middle('6-7'),
  older('8-9');

  const AgeGroup(this.assetValue);
  final String assetValue;
}

List<int> shuffledAnswerOrder(List<int> previous, Random random) {
  final next = [...previous]..shuffle(random);
  if (next.length > 1 &&
      Iterable<int>.generate(
        next.length,
      ).every((i) => next[i] == previous[i])) {
    final first = random.nextInt(next.length);
    final second = (first + 1 + random.nextInt(next.length - 1)) % next.length;
    final option = next[first];
    next[first] = next[second];
    next[second] = option;
  }
  return next;
}

class QuizQuestion {
  QuizQuestion._(
    this.id,
    this.prompt,
    this.options,
    this.correctIndex,
    this.hint,
  );

  final int id;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String hint;
}

class QuestionHistory {
  const QuestionHistory({
    this.completed = const {},
    this.seenOnOtherLevels = const {},
    this.lastOnLevel,
  });

  final Map<int, int> completed;
  final Set<int> seenOnOtherLevels;
  final int? lastOnLevel;
}

class QuestionBank {
  QuestionBank._(this._questions, this._localized);

  static const assetPath = 'assets/quiz_1500.json';
  final Map<AgeGroup, List<QuizQuestion>> _questions;
  final Map<String, Map<int, QuizQuestion>> _localized;

  factory QuestionBank.parse(
    String source, {
    Map<String, String> overlays = const {},
  }) {
    final rows = jsonDecode(source);
    if (rows is! List) throw const FormatException('Expected a question list');
    final groups = {
      for (final group in AgeGroup.values) group: <QuizQuestion>[],
    };
    final groupByValue = {
      for (final group in AgeGroup.values) group.assetValue: group,
    };
    final ids = <int>{};
    for (final row in rows) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Expected a question object');
      }
      final id = row['id'];
      final group = groupByValue[row['age_group']];
      final prompt = row['question'];
      final options = row['options'];
      final index = row['correct_index'];
      final hint = row['hint'];
      if (id is! int ||
          !ids.add(id) ||
          group == null ||
          prompt is! String ||
          prompt.trim().isEmpty ||
          options is! List ||
          options.length < 2 ||
          options.length > 4 ||
          options.any((option) => option is! String || option.trim().isEmpty) ||
          index is! int ||
          index < 0 ||
          index >= options.length ||
          hint is! String) {
        throw FormatException('Invalid question record: $id');
      }
      groups[group]!.add(
        QuizQuestion._(
          id,
          prompt,
          List<String>.unmodifiable(options),
          index,
          hint,
        ),
      );
    }
    if (groups.values.any((questions) => questions.isEmpty)) {
      throw const FormatException('Each age group needs a question pool');
    }
    final originals = {
      for (final pool in groups.values)
        for (final question in pool) question.id: question,
    };
    final localized = <String, Map<int, QuizQuestion>>{};
    for (final entry in overlays.entries) {
      final decoded = jsonDecode(entry.value);
      if (decoded is! Map<String, dynamic>) {
        throw FormatException('Expected an overlay object for ${entry.key}');
      }
      final translations = <int, QuizQuestion>{};
      for (final item in decoded.entries) {
        final id = int.tryParse(item.key);
        final original = originals[id];
        final row = item.value;
        if (original == null ||
            row is! Map<String, dynamic> ||
            translations.containsKey(id)) {
          throw FormatException(
            'Invalid ${entry.key} question ID: ${item.key}',
          );
        }
        final prompt = row['question'];
        final hint = row['hint'];
        final options = row['options'];
        if (prompt is! String ||
            prompt.trim().isEmpty ||
            hint is! String ||
            (original.hint.isNotEmpty && hint.trim().isEmpty) ||
            options is! List ||
            options.length != original.options.length ||
            options.any((label) => label is! String || label.trim().isEmpty) ||
            options.map((label) => (label as String).trim()).toSet().length !=
                options.length) {
          throw FormatException(
            'Invalid ${entry.key} translation for question $id',
          );
        }
        translations[original.id] = QuizQuestion._(
          original.id,
          prompt,
          List<String>.unmodifiable(options),
          original.correctIndex,
          hint,
        );
      }
      localized[entry.key] = translations;
    }
    return QuestionBank._(
      groups.map(
        (group, questions) =>
            MapEntry(group, List<QuizQuestion>.unmodifiable(questions)),
      ),
      localized,
    );
  }

  QuizQuestion forLocale(QuizQuestion original, String locale) =>
      _localized[locale]?[original.id] ?? original;

  List<QuizQuestion> questionsFor(AgeGroup group) => _questions[group]!;

  QuizQuestion draw(AgeGroup group, Random random, {int? previousId}) {
    final pool = questionsFor(group);
    final previous = pool.indexWhere((question) => question.id == previousId);
    if (previous < 0 || pool.length == 1) {
      return pool[random.nextInt(pool.length)];
    }
    final index = random.nextInt(pool.length - 1);
    return pool[index < previous ? index : index + 1];
  }

  QuizQuestion drawForLevel(
    AgeGroup group,
    int level,
    QuestionHistory history,
    Random random,
  ) {
    final pool = questionsFor(group);
    final assigned = history.completed[level];
    if (assigned != null) {
      for (final question in pool) {
        if (question.id == assigned) return question;
      }
    }
    final reserved = history.completed.values.toSet();
    final available = pool
        .where((question) => !reserved.contains(question.id))
        .toList();
    if (available.isEmpty) {
      throw StateError(
        'No unused questions for ${group.assetValue} level $level',
      );
    }
    final fresh = available
        .where((question) => question.id != history.lastOnLevel)
        .toList();
    final candidates = fresh.isEmpty ? available : fresh;
    final unseen = candidates
        .where((question) => !history.seenOnOtherLevels.contains(question.id))
        .toList();
    final choices = unseen.isEmpty ? candidates : unseen;
    return choices[random.nextInt(choices.length)];
  }
}
