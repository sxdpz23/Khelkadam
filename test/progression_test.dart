import 'package:flutter_test/flutter_test.dart';
import 'package:khelkadam/features/quiz/progression.dart';
import 'package:khelkadam/features/quiz/question_bank.dart';

void main() {
  test('clears unlock only the next level in the same group', () {
    final progress = Progression();
    expect(progress.isUnlocked(AgeGroup.early, 2), isFalse);
    progress.recordClear(AgeGroup.early, 1, 2);
    progress.recordClear(AgeGroup.early, 1, 1);
    expect(progress.isUnlocked(AgeGroup.early, 2), isTrue);
    expect(progress.isUnlocked(AgeGroup.early, 3), isFalse);
    expect(progress.isUnlocked(AgeGroup.middle, 2), isFalse);
    expect(progress.totalStars, 2);
    progress.recordClear(AgeGroup.early, 1, 3);
    expect(progress.totalStars, 3);
  });

  test('star bonus applies at exactly half time and in untimed mode', () {
    const limit = Duration(seconds: 45);
    expect(
      starsForCorrectAnswer(
        hintUsed: false,
        remaining: limit ~/ 2,
        limit: limit,
      ),
      3,
    );
    expect(
      starsForCorrectAnswer(
        hintUsed: true,
        remaining: const Duration(seconds: 22),
        limit: limit,
      ),
      1,
    );
    expect(
      starsForCorrectAnswer(hintUsed: true, remaining: null, limit: null),
      2,
    );
    expect(
      levelTimeLimit(AgeGroup.older, levelCount),
      const Duration(seconds: 12),
    );
  });
}
