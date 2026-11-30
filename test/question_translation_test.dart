import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khelkadam/features/quiz/question_bank.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'both offline translation assets cover every bundled quiz question',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final overlays = <String, String>{};
      for (final locale in ['hi', 'mr']) {
        final path = 'assets/translations/quiz_$locale.json';
        expect(manifest.listAssets(), contains(path));
        overlays[locale] = await rootBundle.loadString(path);
      }
      final bank = QuestionBank.parse(
        await rootBundle.loadString(QuestionBank.assetPath),
        overlays: overlays,
      );
      final devanagari = RegExp(r'[\u0900-\u097f]');
      for (final group in AgeGroup.values) {
        final originals = bank.questionsFor(group);
        expect(originals, hasLength(500));
        for (final original in originals) {
          for (final locale in overlays.keys) {
            final localized = bank.forLocale(original, locale);
            expect(
              localized.prompt,
              matches(devanagari),
              reason: '$locale question ${original.id}',
            );
            expect(localized.correctIndex, original.correctIndex);
            expect(localized.options, hasLength(original.options.length));
          }
        }
      }
    },
  );

  final source = jsonEncode([
    for (final group in AgeGroup.values)
      {
        'id': group.index + 1,
        'age_group': group.assetValue,
        'question': 'What color is grass?',
        'options': ['Red', 'Green'],
        'correct_index': 1,
        'hint': 'Look at a leaf.',
      },
  ]);

  test('switching language preserves question identity and scoring', () {
    final bank = QuestionBank.parse(
      source,
      overlays: {
        'mr': jsonEncode({
          '1': {
            'question': 'गवताचा रंग कोणता?',
            'options': ['लाल', 'हिरवा'],
            'hint': 'पानाकडे पाहा.',
          },
        }),
      },
    );
    final original = bank.questionsFor(AgeGroup.early).single;
    final translated = bank.forLocale(original, 'mr');
    expect(translated.id, original.id);
    expect(translated.correctIndex, original.correctIndex);
    expect(translated.options[translated.correctIndex], 'हिरवा');
    expect(bank.forLocale(original, 'hi'), same(original));
  });
}
