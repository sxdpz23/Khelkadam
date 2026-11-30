import 'question_bank.dart';

const levelCount = 500;

Duration levelTimeLimit(AgeGroup group, int level) {
  RangeError.checkValueInInterval(level, 1, levelCount, 'level');
  final start = [45000, 35000, 30000][group.index];
  return Duration(
    milliseconds: start - (start - 12000) * (level - 1) ~/ (levelCount - 1),
  );
}

int starsForCorrectAnswer({
  required bool hintUsed,
  required Duration? remaining,
  required Duration? limit,
}) =>
    1 +
    (hintUsed ? 0 : 1) +
    (limit == null ||
            remaining != null &&
                remaining.inMilliseconds * 2 >= limit.inMilliseconds
        ? 1
        : 0);

class Progression {
  final _best = <(AgeGroup, int), int>{};

  int stars(AgeGroup group, int level) => _best[(group, level)] ?? 0;

  int get totalStars => _best.values.fold(0, (sum, stars) => sum + stars);

  bool isUnlocked(AgeGroup group, int level) =>
      level >= 1 &&
      level <= levelCount &&
      (level == 1 || stars(group, level - 1) > 0);

  void recordClear(AgeGroup group, int level, int earned) {
    if (!isUnlocked(group, level)) throw StateError('Level is locked');
    RangeError.checkValueInInterval(earned, 1, 3, 'earned');
    if (earned > stars(group, level)) _best[(group, level)] = earned;
  }
}
