import 'dart:io';
import 'dart:math';

import 'package:khelkadam/features/quiz/question_bank.dart';

void main(List<String> args) {
  final requireTranslations = args.contains('--require-translations');
  final overlays = <String, String>{};
  for (final locale in ['hi', 'mr']) {
    final file = File('assets/translations/quiz_$locale.json');
    if (file.existsSync()) {
      overlays[locale] = file.readAsStringSync();
    } else if (requireTranslations) {
      stderr.writeln('Missing translation file: ${file.path}');
      exitCode = 1;
    }
  }
  final bank = QuestionBank.parse(
    File(QuestionBank.assetPath).readAsStringSync(),
    overlays: overlays,
  );
  final random = Random(42);
  for (final group in AgeGroup.values) {
    if (bank.questionsFor(group).length != 500) {
      throw StateError('Expected 500 questions for ${group.assetValue}');
    }
    int? previousId;
    for (var draw = 0; draw < 500; draw++) {
      final question = bank.draw(group, random, previousId: previousId);
      if (question.id == previousId) throw StateError('Repeated question');
      previousId = question.id;
    }
  }
  stdout.writeln('Verified 1,500 bundled questions across three age groups.');
  final quizSymbols = RegExp(r'[★☆●○■□▲△◆◇→+−×÷=]');
  String symbols(String prompt) =>
      quizSymbols.allMatches(prompt).map((match) => match[0]).join();
  for (final locale in overlays.keys) {
    final questions = AgeGroup.values.expand(bank.questionsFor);
    var covered = 0;
    var unchangedPrompts = 0;
    for (final question in questions) {
      final localized = bank.forLocale(question, locale);
      if (identical(question, localized)) continue;
      covered++;
      if (question.prompt == localized.prompt) unchangedPrompts++;
      final sourceSymbols = symbols(question.prompt);
      if (sourceSymbols.isNotEmpty &&
          sourceSymbols != symbols(localized.prompt)) {
        stderr.writeln(
          '$locale question ${question.id} changed its quiz symbols',
        );
        exitCode = 1;
      }
    }
    stdout.writeln(
      '$locale overlay records: $covered/1500 ($unchangedPrompts English prompts retained)',
    );
    if (requireTranslations && (covered != 1500 || unchangedPrompts != 0)) {
      exitCode = 1;
    }
  }
}
