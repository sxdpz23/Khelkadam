import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import 'core/local_game_store.dart';
import 'features/home/home_extras.dart';
import 'features/home/home_video.dart';
import 'features/parents/parents_screen.dart';
import 'features/quiz/question_bank.dart';
import 'features/quiz/progression.dart';
import 'ui/game_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  final store = LocalGameStore(
    sqlite3.open('${directory.path}/khelkadam.sqlite'),
  );
  runApp(Khelkadam(store: store));
}

class Khelkadam extends StatefulWidget {
  const Khelkadam({
    super.key,
    this.store,
    this.createStopwatch = Stopwatch.new,
  });

  final LocalGameStore? store;
  final Stopwatch Function() createStopwatch;

  @override
  State<Khelkadam> createState() => _KhelkadamState();
}

class _KhelkadamState extends State<Khelkadam> {
  static const motionCurve = Curves.easeInOutCubic;
  static const languages = ['English', 'हिन्दी', 'मराठी'];
  static const locales = [Locale('en'), Locale('hi'), Locale('mr')];
  final random = Random();
  late Future<QuestionBank> bank;
  AgeGroup group = AgeGroup.early;
  QuizQuestion? question;
  List<int> answerOrder = const [];
  int language = 0;
  int? selected;
  bool showHint = false;
  bool hintUsed = false;
  bool pickingLevel = false;
  bool expired = false;
  int earnedStars = 0;
  int level = 1;
  static const levelsPerPage = 25;
  int levelPage = 0;
  late final Progression progression;
  late ({String name, int age})? profile;
  final nameInput = TextEditingController();
  int childAge = 3;
  bool practicing = false;
  int? practiceAnswer;
  bool soundEnabled = true;
  bool timerEnabled = true;
  AudioPlayer? feedback;
  late final clock = widget.createStopwatch();
  Timer? ticker;
  int? sessionId;
  int? attemptId;
  DateTime? segmentStart;
  Duration segmentOffset = Duration.zero;
  late final AppLifecycleListener lifecycle;

  Duration get limit => levelTimeLimit(group, level);
  bool get resolved => expired || selected != null;

  @override
  void initState() {
    super.initState();
    bank = loadBank();
    final store = widget.store;
    progression = store?.readProgress() ?? Progression();
    profile = store == null ? (name: '', age: 3) : store.readProfile();
    language = max(
      0,
      locales.indexWhere(
        (locale) => locale.languageCode == store?.setting('language'),
      ),
    );
    group = AgeGroup.values.firstWhere(
      (group) => group.assetValue == store?.setting('group'),
      orElse: () => AgeGroup.early,
    );
    soundEnabled = store?.setting('sound') != 'off';
    timerEnabled = store?.setting('timer') != 'off';
    lifecycle = AppLifecycleListener(
      onHide: () {
        stopSegment();
        sessionId = null;
      },
      onResume: () {
        if (question != null && !resolved) startSegment(DateTime.now());
      },
    );
  }

  @override
  void dispose() {
    ticker?.cancel();
    nameInput.dispose();
    final player = feedback;
    if (player != null) unawaited(player.dispose());
    lifecycle.dispose();
    super.dispose();
  }

  Future<QuestionBank> loadBank() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    final overlays = <String, String>{};
    for (final locale in ['hi', 'mr']) {
      final path = 'assets/translations/quiz_$locale.json';
      if (assets.contains(path)) {
        overlays[locale] = await rootBundle.loadString(path);
      }
    }
    return QuestionBank.parse(
      await rootBundle.loadString(QuestionBank.assetPath),
      overlays: overlays,
    );
  }

  void startSegment(DateTime at) {
    if (clock.isRunning) return;
    segmentStart = at;
    segmentOffset = clock.elapsed;
    clock.start();
  }

  void stopSegment() {
    clock.stop();
    final id = attemptId;
    final start = segmentStart;
    if (id != null && start != null) {
      widget.store?.recordSegment(id, start, clock.elapsed - segmentOffset);
    }
    segmentStart = null;
  }

  void finishAttempt(AttemptOutcome outcome, {int stars = 0}) {
    stopSegment();
    final id = attemptId;
    if (id != null) {
      widget.store?.finishAttempt(id, outcome, DateTime.now(), stars: stars);
    }
    attemptId = null;
  }

  void draw(QuestionBank bank, {bool retry = false}) {
    ticker?.cancel();
    final store = widget.store;
    final next = retry && question != null
        ? question!
        : store == null
        ? bank.draw(group, random, previousId: question?.id)
        : bank.drawForLevel(
            group,
            level,
            store.questionHistory(
              group,
              level,
              bank.questionsFor(group).map((question) => question.id).toSet(),
            ),
            random,
          );
    final now = DateTime.now();
    if (store != null) {
      sessionId ??= store.startSession(now);
      attemptId = store.startAttempt(sessionId!, group, level, next.id, now);
    }
    clock.reset();
    startSegment(now);
    setState(() {
      question = next;
      answerOrder = retry
          ? shuffledAnswerOrder(answerOrder, random)
          : List<int>.generate(next.options.length, (index) => index);
      selected = null;
      showHint = false;
      hintUsed = false;
      expired = false;
      earnedStars = 0;
    });
    ticker = Timer.periodic(Duration(milliseconds: timerEnabled ? 100 : 1000), (
      _,
    ) {
      if (!clock.isRunning) return;
      if (timerEnabled && clock.elapsed >= limit) {
        ticker?.cancel();
        finishAttempt(AttemptOutcome.timeout);
        setState(() => expired = true);
        return;
      }
      if (attemptId != null &&
          clock.elapsed - segmentOffset >= const Duration(seconds: 5)) {
        final next = segmentStart!.add(clock.elapsed - segmentOffset);
        stopSegment();
        startSegment(next);
      }
      if (timerEnabled) setState(() {});
    });
  }

  void leaveQuestion({required bool toLevels}) {
    ticker?.cancel();
    if (question != null && !resolved) finishAttempt(AttemptOutcome.abandoned);
    if (!toLevels) sessionId = null;
    setState(() {
      question = null;
      pickingLevel = toLevels;
      if (toLevels) levelPage = (level - 1) ~/ levelsPerPage;
    });
  }

  Future<void> selectAnswer(
    BuildContext context,
    QuestionBank bank,
    QuizQuestion current,
    int option,
  ) async {
    if (resolved) return;
    answer(current, option);
    if (selected != option || option == current.correctIndex) return;
    final retry = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(localized('Wrong Answer', 'गलत जवाब', 'चुकीचे उत्तर')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              localized(
                'Go back to Level Selector',
                'स्तर चयन पर वापस जाएँ',
                'पातळी निवडीवर परत जा',
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              localized('Retry Level', 'स्तर फिर खेलें', 'पातळी पुन्हा खेळा'),
            ),
          ),
        ],
      ),
    );
    if (!mounted || retry == null) return;
    if (retry) {
      draw(bank, retry: true);
    } else {
      leaveQuestion(toLevels: true);
    }
  }

  void answer(QuizQuestion current, int option) {
    if (resolved) return;
    stopSegment();
    ticker?.cancel();
    setState(() {
      if (timerEnabled && clock.elapsed >= limit) {
        finishAttempt(AttemptOutcome.timeout);
        expired = true;
        return;
      }
      selected = option;
      if (soundEnabled) unawaited(playFeedback(option == current.correctIndex));
      if (option == current.correctIndex) {
        final stars = starsForCorrectAnswer(
          hintUsed: hintUsed,
          remaining: timerEnabled ? limit - clock.elapsed : null,
          limit: timerEnabled ? limit : null,
        );
        finishAttempt(AttemptOutcome.correct, stars: stars);
        progression.recordClear(group, level, stars);
        earnedStars = stars;
      } else {
        finishAttempt(AttemptOutcome.wrong);
      }
    });
  }

  String localized(String en, String hi, String mr) => [en, hi, mr][language];

  Route<void> screenRoute(BuildContext context, WidgetBuilder builder) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return PageRouteBuilder<void>(
      transitionDuration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
      reverseTransitionDuration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (reducedMotion) return child;
        final progress = animation.drive(CurveTween(curve: motionCurve));
        return FadeTransition(
          opacity: progress,
          child: SlideTransition(
            position: progress.drive(
              Tween(begin: const Offset(0.035, 0), end: Offset.zero),
            ),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> playFeedback(bool correct) async {
    try {
      await (feedback ??= AudioPlayer()).play(
        AssetSource(correct ? 'audio/correct.wav' : 'audio/wrong.wav'),
      );
    } catch (error) {
      debugPrint('Quiz sound could not play: $error');
    }
  }

  Widget quizScreen(
    BuildContext context,
    QuestionBank data,
    QuizQuestion current,
    QuizQuestion? original,
    Duration motion,
  ) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final compact = bounds.maxHeight < 400;
          final gap = compact ? 4.0 : 8.0;
          final twoColumns = compact && bounds.maxWidth >= 460;
          final rows = twoColumns
              ? (answerOrder.length + 1) ~/ 2
              : answerOrder.length;
          final choiceHeight =
              ((bounds.maxHeight - (resolved ? 150 : 84)) / (rows + 2)).clamp(
                twoColumns
                    ? 44.0
                    : compact
                    ? 20.0
                    : 32.0,
                68.0,
              );
          Widget answerTile(int slot, int i) => OutlinedButton(
            style: OutlinedButton.styleFrom(
              fixedSize: Size.fromHeight(choiceHeight),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              foregroundColor: GameTheme.ink,
              disabledForegroundColor: GameTheme.ink,
              backgroundColor: GameTheme.tiles[slot],
              disabledBackgroundColor: selected == i
                  ? (i == current.correctIndex
                        ? GameTheme.correct
                        : GameTheme.wrong)
                  : GameTheme.tiles[slot],
              animationDuration: motion,
              side: const BorderSide(color: GameTheme.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: !resolved
                ? () => selectAnswer(context, data, current, i)
                : null,
            child: Row(
              children: [
                Text(
                  String.fromCharCode(65 + slot),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: fitText(
                    current.options[i],
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                  ),
                ),
                if (selected == i)
                  Icon(
                    i == current.correctIndex
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                  ),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => leaveQuestion(toLevels: false),
                    icon: const Icon(Icons.home_outlined),
                    tooltip: localized(
                      'Back to Home',
                      'होम पर जाएँ',
                      'मुख्यपृष्ठावर जा',
                    ),
                  ),
                  const Spacer(),
                  if (!resolved && current.hint.isNotEmpty)
                    IconButton(
                      tooltip: localized('Hint', 'संकेत', 'सूचना'),
                      icon: const Icon(Icons.lightbulb_outline),
                      onPressed: () => setState(() {
                        showHint = !showHint;
                        hintUsed = true;
                      }),
                    ),
                  IconButton(
                    tooltip: soundLabel,
                    onPressed: toggleSound,
                    icon: Icon(soundIcon),
                  ),
                ],
              ),
              if (timerEnabled)
                LinearProgressIndicator(
                  semanticsLabel: localized(
                    'Time remaining',
                    'बाकी समय',
                    'उरलेला वेळ',
                  ),
                  value: (1 - clock.elapsedMilliseconds / limit.inMilliseconds)
                      .clamp(0.0, 1.0),
                ),
              SizedBox(height: gap),
              if (language != 0 && current.prompt == original?.prompt)
                Text(
                  localized(
                    '',
                    'यह प्रश्न अंग्रेज़ी में है।',
                    'हा प्रश्न इंग्रजीत आहे.',
                  ),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: motion,
                  switchInCurve: motionCurve,
                  switchOutCurve: motionCurve,
                  child: Container(
                    key: ValueKey(current.id),
                    constraints: const BoxConstraints.expand(),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: GameTheme.blue,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: fitText(
                            current.prompt,
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: GameTheme.card,
                            ),
                          ),
                        ),
                        if (showHint)
                          Expanded(
                            child: fitText(
                              current.hint,
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: GameTheme.card,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (twoColumns)
                for (var slot = 0; slot < answerOrder.length; slot += 2)
                  Padding(
                    padding: EdgeInsets.only(bottom: gap),
                    child: Row(
                      children: [
                        Expanded(child: answerTile(slot, answerOrder[slot])),
                        SizedBox(width: gap),
                        Expanded(
                          child: slot + 1 < answerOrder.length
                              ? answerTile(slot + 1, answerOrder[slot + 1])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  )
              else
                for (final (slot, i) in answerOrder.indexed)
                  Padding(
                    padding: EdgeInsets.only(bottom: gap),
                    child: answerTile(slot, i),
                  ),
              if (resolved) ...[
                SizedBox(
                  height: compact ? 24 : 32,
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      children: [
                        Expanded(
                          child: fitText(
                            selected == current.correctIndex
                                ? localized('Correct!', 'सही!', 'बरोबर!')
                                : expired
                                ? localized(
                                    'Time’s Up',
                                    'समय समाप्त',
                                    'वेळ संपली',
                                  )
                                : localized(
                                    'Wrong Answer',
                                    'गलत जवाब',
                                    'चुकीचे उत्तर',
                                  ),
                            Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (earnedStars > 0)
                          Semantics(
                            label: localized(
                              'Stars earned: $earnedStars',
                              'मिले सितारे: $earnedStars',
                              'मिळालेले तारे: $earnedStars',
                            ),
                            excludeSemantics: true,
                            child: Row(
                              children: [
                                for (var star = 0; star < 3; star++)
                                  Icon(
                                    star < earnedStars
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    color: const Color(0xff986000),
                                    size: compact ? 20 : 24,
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          fixedSize: Size.fromHeight(compact ? 42 : 52),
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () {
                          final cleared = selected == current.correctIndex;
                          if (cleared && level == levelCount) {
                            leaveQuestion(toLevels: true);
                            return;
                          }
                          if (cleared) level++;
                          draw(data, retry: !cleared);
                        },
                        child: fitText(
                          selected == current.correctIndex
                              ? (level == levelCount
                                    ? localized(
                                        'Level Selector',
                                        'स्तर चुनें',
                                        'पातळी निवडा',
                                      )
                                    : localized(
                                        'Next Level',
                                        'अगला स्तर',
                                        'पुढची पातळी',
                                      ))
                              : localized(
                                  'Retry Level',
                                  'स्तर फिर खेलें',
                                  'पातळी पुन्हा खेळा',
                                ),
                          Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => leaveQuestion(toLevels: true),
                      tooltip: localized(
                        'Go back to Level Selector',
                        'स्तर चयन पर वापस जाएँ',
                        'पातळी निवडीवर परत जा',
                      ),
                      icon: const Icon(Icons.grid_view_rounded),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    ),
  );

  Widget fitText(String text, TextStyle? style) => LayoutBuilder(
    builder: (context, bounds) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: bounds.maxWidth,
        child: Text(text, style: style),
      ),
    ),
  );

  Widget levelSelector(BuildContext context, QuestionBank bank) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final columns = bounds.maxWidth >= 460 && bounds.maxHeight < 430
              ? 9
              : 5;
          final first = levelPage * levelsPerPage + 1;
          final last = min(levelCount, (levelPage + 1) * levelsPerPage);
          return Column(
            children: [
              SizedBox(
                height: 40,
                width: double.infinity,
                child: fitText(
                  localized(
                    'Choose a level · $levelCount',
                    'स्तर चुनें · $levelCount',
                    'पातळी निवडा · $levelCount',
                  ),
                  Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    for (var start = first; start <= last; start += columns)
                      Expanded(
                        child: Row(
                          children: [
                            for (
                              var number = start;
                              number < start + columns;
                              number++
                            )
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: number > last
                                      ? const SizedBox()
                                      : FilledButton.tonal(
                                          style: FilledButton.styleFrom(
                                            minimumSize: Size.zero,
                                            disabledForegroundColor:
                                                GameTheme.ink,
                                            disabledBackgroundColor:
                                                GameTheme.oat,
                                            padding: const EdgeInsets.all(4),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed:
                                              progression.isUnlocked(
                                                group,
                                                number,
                                              )
                                              ? () {
                                                  level = number;
                                                  draw(bank);
                                                }
                                              : null,
                                          child: Center(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text('$number'),
                                                  if (!progression.isUnlocked(
                                                    group,
                                                    number,
                                                  ))
                                                    const Icon(
                                                      Icons.lock_outline,
                                                      size: 16,
                                                    )
                                                  else if (progression.stars(
                                                        group,
                                                        number,
                                                      ) >
                                                      0)
                                                    Text(
                                                      '★' *
                                                          progression.stars(
                                                            group,
                                                            number,
                                                          ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: localized(
                      'Back to Home',
                      'होम पर जाएँ',
                      'मुख्यपृष्ठावर जा',
                    ),
                    onPressed: () => leaveQuestion(toLevels: false),
                    icon: const Icon(Icons.home_outlined),
                  ),
                  IconButton(
                    tooltip: localized(
                      'Previous levels',
                      'पिछले स्तर',
                      'मागील पातळ्या',
                    ),
                    onPressed: levelPage == 0
                        ? null
                        : () => setState(() => levelPage--),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: SizedBox(
                      height: 40,
                      child: fitText(
                        '$first–$last / $levelCount',
                        Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: localized(
                      'Next levels',
                      'अगले स्तर',
                      'पुढील पातळ्या',
                    ),
                    onPressed: last == levelCount
                        ? null
                        : () => setState(() => levelPage++),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget homeControls(BuildContext context) {
    Widget shortcut(IconData icon, String label, VoidCallback action) =>
        ListTile(
          leading: Icon(icon, size: 24, color: GameTheme.blue),
          title: Text(label),
          trailing: const Icon(Icons.chevron_right),
          onTap: action,
        );
    final store = widget.store;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: GameTheme.card.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  localized(
                    'Choose your age group',
                    'अपना आयु समूह चुनें',
                    'तुमचा वयोगट निवडा',
                  ),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ageGroup in AgeGroup.values)
                      ChoiceChip(
                        label: Text(ageGroup.assetValue),
                        labelStyle: const TextStyle(fontSize: 18),
                        selected: group == ageGroup,
                        selectedColor: GameTheme.honey,
                        side: const BorderSide(color: GameTheme.outline),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        onSelected: (_) => setState(() {
                          group = ageGroup;
                          levelPage = 0;
                          store?.saveSetting('group', ageGroup.assetValue);
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  onPressed: () {
                    ScaffoldMessenger.of(context).removeCurrentSnackBar();
                    setState(() => pickingLevel = true);
                  },
                  label: Text(
                    localized('Start Game', 'खेल शुरू करें', 'खेळ सुरू करा'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Column(
            children: [
              shortcut(
                Icons.emoji_events_outlined,
                localized('Achievements', 'उपलब्धियाँ', 'कामगिरी'),
                () {
                  Navigator.of(context).push(
                    screenRoute(
                      context,
                      (_) => AchievementsScreen(
                        progress: progression,
                        t: localized,
                      ),
                    ),
                  );
                },
              ),
              if (store != null)
                shortcut(
                  Icons.bar_chart,
                  localized(
                    'Parents Analysis',
                    'अभिभावक रिपोर्ट',
                    'पालक अहवाल',
                  ),
                  () async {
                    await Navigator.of(context).push(
                      screenRoute(
                        context,
                        (_) =>
                            ParentsScreen(store: store, translate: localized),
                      ),
                    );
                    if (mounted) {
                      setState(
                        () => timerEnabled = store.setting('timer') != 'off',
                      );
                    }
                  },
                ),
              shortcut(
                Icons.privacy_tip_outlined,
                localized('Privacy Policy', 'गोपनीयता नीति', 'गोपनीयता धोरण'),
                () {
                  Navigator.of(context).push(
                    screenRoute(context, (_) => PrivacyScreen(t: localized)),
                  );
                },
              ),
              shortcut(
                Icons.share_outlined,
                localized('Share App', 'ऐप साझा करें', 'ॲप शेअर करा'),
                () => showInvite(context, localized),
              ),
              soundButton(),
            ],
          ),
        ),
      ],
    );
  }

  void toggleSound() => setState(() {
    soundEnabled = !soundEnabled;
    widget.store?.saveSetting('sound', soundEnabled ? 'on' : 'off');
    final player = feedback;
    if (!soundEnabled && player != null) unawaited(player.stop());
  });

  IconData get soundIcon =>
      soundEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined;

  String get soundLabel => soundEnabled
      ? localized('Sound on', 'आवाज़ चालू', 'आवाज सुरू')
      : localized('Sound off', 'आवाज़ बंद', 'आवाज बंद');

  Widget soundButton() => TextButton.icon(
    onPressed: toggleSound,
    icon: Icon(soundIcon),
    label: Text(soundLabel),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: locales[language],
    supportedLocales: locales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: GameTheme.forLanguage(language == 0),
    home: PopScope<void>(
      canPop:
          question == null && !pickingLevel && !(profile == null && practicing),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (question != null || pickingLevel) {
          leaveQuestion(toLevels: question != null);
        } else if (profile == null && practicing) {
          setState(() {
            practicing = false;
            practiceAnswer = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Khelkadam',
            style: TextStyle(
              fontFamily: 'Fredoka',
              fontWeight: FontWeight.w600,
              color: GameTheme.ink,
            ),
          ),
          actions: [
            PopupMenuButton<int>(
              tooltip: localized('Change Language', 'भाषा बदलें', 'भाषा बदला'),
              popUpAnimationStyle: MediaQuery.disableAnimationsOf(context)
                  ? AnimationStyle.noAnimation
                  : const AnimationStyle(
                      curve: motionCurve,
                      reverseCurve: motionCurve,
                      duration: Duration(milliseconds: 180),
                    ),
              icon: const Icon(Icons.language),
              onSelected: (value) => setState(() {
                language = value;
                widget.store?.saveSetting(
                  'language',
                  locales[value].languageCode,
                );
              }),
              itemBuilder: (_) => [
                for (var i = 0; i < languages.length; i++)
                  CheckedPopupMenuItem(
                    value: i,
                    checked: language == i,
                    child: Text(
                      languages[i],
                      style: TextStyle(
                        fontFamily: i == 0 ? 'Nunito' : 'NotoSansDevanagari',
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: FutureBuilder<QuestionBank>(
          future: bank,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: FilledButton(
                  onPressed: () => setState(() => bank = loadBank()),
                  child: Text(
                    localized(
                      'Retry loading questions',
                      'फिर कोशिश करें',
                      'पुन्हा प्रयत्न करा',
                    ),
                  ),
                ),
              );
            }
            final data = snapshot.data;
            if (data == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final original = question;
            final current = original == null
                ? null
                : data.forLocale(original, locales[language].languageCode);
            final motion = MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240);
            final showHomeVideo =
                HomeVideo.supported &&
                motion != Duration.zero &&
                profile != null &&
                current == null &&
                ModalRoute.isCurrentOf(context) == true;
            return Stack(
              fit: StackFit.expand,
              children: [
                AnimatedContainer(
                  duration: motion,
                  curve: motionCurve,
                  color: current != null || pickingLevel
                      ? const Color(0xfffffcf7)
                      : GameTheme.paper,
                ),
                if (showHomeVideo)
                  HomeVideo(
                    soundEnabled: soundEnabled && !pickingLevel,
                    faded: pickingLevel,
                  ),
                AnimatedSwitcher(
                  duration: motion,
                  switchInCurve: motionCurve,
                  switchOutCurve: motionCurve,
                  layoutBuilder: (active, outgoing) => Stack(
                    fit: StackFit.expand,
                    children: [
                      for (final child in outgoing)
                        IgnorePointer(child: ExcludeSemantics(child: child)),
                      ?active,
                    ],
                  ),
                  child: Center(
                    key: ValueKey(
                      profile == null
                          ? (practicing ? 'practice' : 'onboarding')
                          : current != null
                          ? 'quiz'
                          : pickingLevel
                          ? 'levels'
                          : 'home',
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: current != null
                          ? quizScreen(context, data, current, original, motion)
                          : pickingLevel
                          ? levelSelector(context, data)
                          : ListView(
                              padding: const EdgeInsets.all(24),
                              children: [
                                if (profile == null && practicing) ...[
                                  Text(
                                    localized(
                                      'Try a practice question',
                                      'एक अभ्यास सवाल आज़माएँ',
                                      'एक सराव प्रश्न सोडवा',
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    localized(
                                      'How many stars do you see?',
                                      'आपको कितने सितारे दिख रहे हैं?',
                                      'तुम्हाला किती तारे दिसतात?',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Semantics(
                                    label: localized(
                                      'Three stars',
                                      'तीन सितारे',
                                      'तीन तारे',
                                    ),
                                    excludeSemantics: true,
                                    child: Row(
                                      children: [
                                        for (var index = 0; index < 3; index++)
                                          const Icon(
                                            Icons.star_rounded,
                                            color: Color(0xff986000),
                                            size: 42,
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: [
                                      for (final count in [2, 3, 4])
                                        FilledButton.tonal(
                                          onPressed: practiceAnswer == 3
                                              ? null
                                              : () => setState(
                                                  () => practiceAnswer = count,
                                                ),
                                          child: Text('$count'),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  if (practiceAnswer != null)
                                    Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        practiceAnswer == 3
                                            ? localized(
                                                'That’s right!',
                                                'बिल्कुल सही!',
                                                'अगदी बरोबर!',
                                              )
                                            : localized(
                                                'Count each star and try again.',
                                                'हर सितारा गिनें और फिर कोशिश करें।',
                                                'प्रत्येक तारा मोजा आणि पुन्हा प्रयत्न करा.',
                                              ),
                                      ),
                                    ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: practiceAnswer != 3
                                        ? null
                                        : () => setState(() {
                                            final name = nameInput.text.trim();
                                            widget.store?.saveProfile(
                                              name,
                                              childAge,
                                            );
                                            profile = (
                                              name: name,
                                              age: childAge,
                                            );
                                            group = childAge <= 5
                                                ? AgeGroup.early
                                                : childAge <= 7
                                                ? AgeGroup.middle
                                                : AgeGroup.older;
                                          }),
                                    child: Text(
                                      localized(
                                        'Let’s play',
                                        'चलो खेलें',
                                        'चला खेळूया',
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => setState(() {
                                      practicing = false;
                                      practiceAnswer = null;
                                    }),
                                    child: Text(
                                      localized('Back', 'वापस', 'मागे'),
                                    ),
                                  ),
                                ] else if (profile == null) ...[
                                  Text(
                                    localized(
                                      'Let’s get to know you',
                                      'अपना परिचय दें',
                                      'तुमची ओळख करून द्या',
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: nameInput,
                                    maxLength: 32,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: InputDecoration(
                                      labelText: localized(
                                        'Your name',
                                        'आपका नाम',
                                        'तुमचे नाव',
                                      ),
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                  DropdownButtonFormField<int>(
                                    initialValue: childAge,
                                    decoration: InputDecoration(
                                      labelText: localized(
                                        'Your age',
                                        'आपकी उम्र',
                                        'तुमचे वय',
                                      ),
                                    ),
                                    items: [
                                      for (var age = 3; age <= 9; age++)
                                        DropdownMenuItem(
                                          value: age,
                                          child: Text('$age'),
                                        ),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => childAge = value!),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    localized(
                                      'Pick one answer. Tap the light bulb for a hint. Get it right to open the next level!',
                                      'एक उत्तर चुनें। संकेत के लिए बल्ब दबाएँ। सही उत्तर से अगला स्तर खुलेगा!',
                                      'एक उत्तर निवडा. सूचनेसाठी बल्ब दाबा. बरोबर उत्तराने पुढची पातळी उघडेल!',
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: nameInput.text.trim().isEmpty
                                        ? null
                                        : () =>
                                              setState(() => practicing = true),
                                    child: Text(
                                      localized(
                                        'Continue',
                                        'जारी रखें',
                                        'पुढे जा',
                                      ),
                                    ),
                                  ),
                                ] else ...[
                                  homeControls(context),
                                ],
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
