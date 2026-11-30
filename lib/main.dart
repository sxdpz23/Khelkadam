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

enum _QuizAction { retry, next, levels }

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
  final quizNavigator = GlobalKey<NavigatorState>();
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
        unawaited(showResult(bank, next));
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
    QuestionBank bank,
    QuizQuestion current,
    int option,
  ) async {
    if (resolved) return;
    answer(current, option);
    await showResult(bank, current);
  }

  Future<void> showResult(QuestionBank bank, QuizQuestion current) async {
    final cleared = selected == current.correctIndex;
    final canAdvance = cleared && level < levelCount;
    final navigatorContext = quizNavigator.currentContext!;
    final action = await showDialog<_QuizAction>(
      context: navigatorContext,
      barrierDismissible: false,
      animationStyle: MediaQuery.disableAnimationsOf(navigatorContext)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 240),
              reverseDuration: Duration(milliseconds: 200),
              curve: motionCurve,
              reverseCurve: motionCurve,
            ),
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        scrollable: true,
        titleTextStyle: Theme.of(dialogContext).textTheme.headlineMedium
            ?.copyWith(color: GameTheme.ink, fontWeight: FontWeight.w600),
        title: Text(
          expired
              ? localized('Time’s Up', 'समय समाप्त', 'वेळ संपली')
              : cleared
              ? localized('Correct!', 'सही!', 'बरोबर!')
              : localized('Wrong Answer', 'गलत जवाब', 'चुकीचे उत्तर'),
          textAlign: TextAlign.center,
        ),
        content: Semantics(
          label: localized(
            'Stars earned: $earnedStars',
            'मिले सितारे: $earnedStars',
            'मिळालेले तारे: $earnedStars',
          ),
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var star = 0; star < 3; star++)
                Icon(
                  star < earnedStars
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: const Color(0xff986000),
                  size: 40,
                ),
            ],
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, _QuizAction.levels),
                  child: Text(
                    localized(
                      'Go back to Level Selector',
                      'स्तर चयन पर वापस जाएँ',
                      'पातळी निवडीवर परत जा',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (canAdvance || !cleared) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: canAdvance
                          ? const Color(0xff24663e)
                          : const Color(0xffa33332),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 56),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => Navigator.pop(
                      dialogContext,
                      canAdvance ? _QuizAction.next : _QuizAction.retry,
                    ),
                    child: Text(
                      canAdvance
                          ? localized('Next Level', 'अगला स्तर', 'पुढची पातळी')
                          : localized(
                              'Retry Level',
                              'स्तर फिर खेलें',
                              'पातळी पुन्हा खेळा',
                            ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _QuizAction.next:
        level++;
        draw(bank);
      case _QuizAction.retry:
        draw(bank, retry: true);
      case _QuizAction.levels:
      case null:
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
          final twoColumns = compact && bounds.maxWidth >= 280;
          final rows = twoColumns
              ? (answerOrder.length + 1) ~/ 2
              : answerOrder.length;
          final choiceHeight = ((bounds.maxHeight - 84) / (rows + 2)).clamp(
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
            onPressed: !resolved ? () => selectAnswer(data, current, i) : null,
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
              AnimatedSwitcher(
                duration: motion,
                switchInCurve: motionCurve,
                switchOutCurve: motionCurve,
                transitionBuilder: (child, animation) => SizeTransition(
                  sizeFactor: animation,
                  alignment: Alignment.topCenter,
                  child: child,
                ),
                child: showHint
                    ? Container(
                        key: const ValueKey('quiz-hint'),
                        constraints: BoxConstraints(
                          maxHeight: compact ? 40 : 76,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: compact ? 4 : 8,
                        ),
                        decoration: BoxDecoration(
                          color: GameTheme.honey,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: fitText(
                            current.hint,
                            Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: GameTheme.ink,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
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
                    child: fitText(
                      current.prompt,
                      Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: GameTheme.blue,
                      ),
                      textAlign: TextAlign.center,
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
            ],
          );
        },
      ),
    ),
  );

  Widget fitText(String text, TextStyle? style, {TextAlign? textAlign}) =>
      LayoutBuilder(
        builder: (context, bounds) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: bounds.maxWidth,
            child: Text(text, style: style, textAlign: textAlign),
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

  Widget homeControls(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: GameTheme.card,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                localized(
                  'Hello, ${profile!.name}!',
                  'नमस्ते, ${profile!.name}!',
                  'नमस्कार, ${profile!.name}!',
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: const Color(0xff94401f),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const Spacer(),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: soundLabel,
                onPressed: toggleSound,
                icon: Icon(soundIcon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  onPressed: () {
                    ScaffoldMessenger.of(context).removeCurrentSnackBar();
                    setState(() => pickingLevel = true);
                  },
                  label: Text(
                    localized('Start Game', 'खेल शुरू करें', 'खेळ सुरू करा'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                tooltip: localized('Achievements', 'उपलब्धियाँ', 'कामगिरी'),
                icon: const Icon(Icons.emoji_events_outlined),
                onPressed: () => Navigator.of(context).push(
                  screenRoute(
                    context,
                    (_) =>
                        AchievementsScreen(progress: progression, t: localized),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  void changeLanguage(int value) => setState(() {
    language = value;
    widget.store?.saveSetting('language', locales[value].languageCode);
  });

  Widget languageField(ValueChanged<int> onChanged) =>
      DropdownButtonFormField<int>(
        key: ValueKey(language),
        initialValue: language,
        decoration: InputDecoration(
          labelText: localized('App language', 'ऐप की भाषा', 'ॲपची भाषा'),
        ),
        items: [
          for (var i = 0; i < languages.length; i++)
            DropdownMenuItem(
              value: i,
              child: Text(
                languages[i],
                style: TextStyle(
                  fontFamily: i == 0 ? 'Nunito' : 'NotoSansDevanagari',
                ),
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      );

  Widget settingsScreen(BuildContext context, StateSetter update) {
    Widget shortcut(IconData icon, String label, VoidCallback action) =>
        ListTile(
          leading: Icon(icon, size: 24, color: GameTheme.blue),
          title: Text(label),
          trailing: const Icon(Icons.chevron_right),
          onTap: action,
        );
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: Text(localized('Settings', 'सेटिंग्स', 'सेटिंग्ज')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            languageField((value) {
              changeLanguage(value);
              update(() {});
            }),
            const SizedBox(height: 16),
            Text(
              localized(
                'Choose your age group',
                'अपना आयु समूह चुनें',
                'तुमचा वयोगट निवडा',
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final ageGroup in AgeGroup.values)
                  ChoiceChip(
                    label: Text(ageGroup.assetValue),
                    selected: group == ageGroup,
                    onSelected: (_) {
                      setState(() {
                        group = ageGroup;
                        levelPage = 0;
                        store?.saveSetting('group', ageGroup.assetValue);
                      });
                      update(() {});
                    },
                  ),
              ],
            ),
            if (store != null)
              shortcut(
                Icons.bar_chart,
                localized('Parents Analysis', 'अभिभावक रिपोर्ट', 'पालक अहवाल'),
                () async {
                  await Navigator.of(context).push(
                    screenRoute(
                      context,
                      (_) => ParentsScreen(store: store, translate: localized),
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
          ],
        ),
      ),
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

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: quizNavigator,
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
            if (profile != null && question == null && !pickingLevel)
              Builder(
                builder: (context) => IconButton(
                  tooltip: localized('Settings', 'सेटिंग्स', 'सेटिंग्ज'),
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(
                    screenRoute(
                      context,
                      (_) => ScaffoldMessenger(
                        child: StatefulBuilder(builder: settingsScreen),
                      ),
                    ),
                  ),
                ),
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
                          : profile != null
                          ? homeControls(context)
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
                                  languageField(changeLanguage),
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
