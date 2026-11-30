import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khelkadam/core/local_game_store.dart';
import 'package:khelkadam/features/home/home_video.dart';
import 'package:khelkadam/features/quiz/question_bank.dart';
import 'package:khelkadam/main.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

void main() {
  testWidgets(
    'countdown pauses in the background and retry resets the deadline',
    (tester) async {
      final store = LocalGameStore(sqlite3.openInMemory());
      addTearDown(store.close);
      store.saveProfile('Mira', 4);
      final timer = _TestStopwatch();
      await tester.runAsync(() async {
        await tester.pumpWidget(
          Khelkadam(store: store, createStopwatch: () => timer),
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '1'));
      await tester.pumpAndSettle();
      final prompt = find.byWidgetPredicate(
        (widget) => widget is Container && widget.key is ValueKey<int>,
      );
      final original = tester.widget(prompt).key;
      final hintPanel = find.byKey(const ValueKey('quiz-hint'));
      final timerBar = find.byType(LinearProgressIndicator);
      await tester.tap(find.byTooltip('Hint'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(hintPanel).dy,
        greaterThan(tester.getBottomLeft(timerBar).dy),
      );
      expect(
        tester.getBottomLeft(hintPanel).dy,
        lessThanOrEqualTo(tester.getTopLeft(prompt).dy),
      );
      await tester.tap(find.byTooltip('Hint'));
      await tester.pumpAndSettle();
      expect(hintPanel, findsNothing);
      timer.advance(const Duration(seconds: 20));
      await tester.pump(const Duration(milliseconds: 100));
      final countdown = find.byType(LinearProgressIndicator);
      final remaining = tester.widget<LinearProgressIndicator>(countdown).value;
      expect(remaining, closeTo(25 / 45, 0.001));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      timer.advance(const Duration(seconds: 30));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<LinearProgressIndicator>(countdown).value,
        remaining,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      timer.advance(const Duration(seconds: 25));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Time’s Up'), findsOneWidget);
      expect(find.text('Next Level'), findsNothing);
      expect(store.report(DateTime.now()).answered, 0);
      await tester.tap(find.text('Retry Level'));
      await tester.pumpAndSettle();
      expect(tester.widget(prompt).key, original);
      expect(tester.widget<LinearProgressIndicator>(countdown).value, 1);
    },
  );
  testWidgets(
    'Home shortcuts, clipboard, sound and parent timer work offline',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final store = LocalGameStore(sqlite3.openInMemory());
      addTearDown(store.close);
      store.saveProfile('Mira', 6);
      FlutterSecureStorage.setMockInitialValues({});
      final clipboard = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(Khelkadam(store: store));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pumpAndSettle();
      expect(find.byType(HomeVideo), findsNothing);

      Future<void> tapLabel(String label) async {
        final text = find.text(label);
        final item = text.evaluate().isEmpty ? find.byTooltip(label) : text;
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();
      }

      final play = find.widgetWithText(FilledButton, 'Start Game');
      final sound = find.byTooltip('Sound on');
      final achievements = find.byTooltip('Achievements');
      expect(tester.getCenter(play).dx, closeTo(215, 1));
      expect(tester.getCenter(sound).dx, lessThan(tester.getCenter(play).dx));
      expect(
        tester.getCenter(achievements).dx,
        greaterThan(tester.getCenter(play).dx),
      );
      expect(tester.getSize(play).height, greaterThanOrEqualTo(60));
      expect(tester.getSize(sound).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(achievements).height, greaterThanOrEqualTo(48));
      await tapLabel('Sound on');
      expect(store.setting('sound'), 'off');
      await tapLabel('Achievements');
      expect(find.text('Total stars'), findsOneWidget);
      final achievementRoute =
          ModalRoute.of(tester.element(find.text('Total stars')))
              as PageRoute<void>;
      expect(achievementRoute.transitionDuration, Duration.zero);
      expect(achievementRoute.reverseTransitionDuration, Duration.zero);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapLabel('Settings');
      await tapLabel('Privacy Policy');
      expect(find.textContaining('Khelkadam works offline'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapLabel('Share App');
      await tapLabel('Copy Invite');
      expect(clipboard.single, startsWith('Come play Khelkadam with me!'));
      await tapLabel('Parents Analysis');
      expect(find.text('Last 24 hours'), findsOneWidget);
      await tapLabel('Level timer');
      expect(store.setting('timer'), 'off');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapLabel('Start Game');
      expect(find.byType(HomeVideo), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '2'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Next levels'));
      await tester.pumpAndSettle();
      expect(find.text('26–50 / 500'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous levels'));
      await tester.pumpAndSettle();
      await tapLabel('1');
      expect(
        tester
            .widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher))
            .every((switcher) => switcher.duration == Duration.zero),
        isTrue,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.tap(find.byTooltip('Hint'));
      await tester.pump();
      expect(find.byType(OutlinedButton), findsWidgets);
    },
  );

  testWidgets('practice saves the profile without recording gameplay', (
    tester,
  ) async {
    final store = LocalGameStore(sqlite3.openInMemory());
    addTearDown(store.close);
    await tester.runAsync(() async {
      await tester.pumpWidget(Khelkadam(store: store));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mira');
    await tester.pump();
    expect(find.text('App language'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('App language')).dy,
      greaterThan(tester.getTopLeft(find.text('Your age')).dy),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '2'));
    await tester.pumpAndSettle();
    expect(find.text('Count each star and try again.'), findsOneWidget);
    expect(store.readProfile(), isNull);
    await tester.tap(find.widgetWithText(FilledButton, '3'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Let’s play'));
    await tester.pumpAndSettle();
    expect(store.readProfile(), (name: 'Mira', age: 3));
    expect(find.text('Hello, Mira!'), findsOneWidget);
    expect(store.report(DateTime.now()).levels, 0);
    expect(store.readProgress().totalStars, 0);
  });

  testWidgets('opens a bundled question after switching the menu language', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await tester.pumpWidget(const Khelkadam());
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('मराठी').last);
    await tester.pumpAndSettle();
    expect(find.text('सेटिंग्ज'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी').last);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      Localizations.localeOf(tester.element(find.text('खेल शुरू करें'))),
      const Locale('hi'),
    );
    expect(tester.widget<HomeVideo>(find.byType(HomeVideo)).faded, isFalse);
    await tester.tap(find.text('खेल शुरू करें'));
    await tester.pumpAndSettle();
    final selectorVideo = tester.widget<HomeVideo>(find.byType(HomeVideo));
    expect(selectorVideo.faded, isTrue);
    expect(selectorVideo.soundEnabled, isFalse);
    expect(find.byType(Scrollable), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '1'));
    await tester.pumpAndSettle();
    expect(find.byType(Scrollable), findsNothing);
    expect(find.byType(HomeVideo), findsNothing);
    expect(find.byType(OutlinedButton), findsWidgets);
    expect(
      tester.getSize(find.byType(OutlinedButton).first).height,
      greaterThanOrEqualTo(64),
    );
    final prompt = find.byWidgetPredicate(
      (widget) => widget is Container && widget.key is ValueKey<int>,
    );
    final questionId = (tester.widget(prompt).key as ValueKey<int>).value;
    final bank = QuestionBank.parse(
      File(QuestionBank.assetPath).readAsStringSync(),
    );
    final question = bank
        .questionsFor(AgeGroup.early)
        .singleWhere((question) => question.id == questionId);
    final buttons = find.byType(OutlinedButton);
    List<String> displayedChoices() => [
      for (var index = 0; index < buttons.evaluate().length; index++)
        tester
            .widgetList<Text>(
              find.descendant(
                of: buttons.at(index),
                matching: find.byType(Text),
              ),
            )
            .last
            .data!,
    ];
    final beforeRetry = displayedChoices();
    expect(tester.getBottomLeft(buttons.last).dy, greaterThan(760));
    await tester.tap(
      buttons.at((question.correctIndex + 1) % question.options.length),
    );
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(find.text('अगला स्तर'), findsNothing);
    await tester.tap(
      find.descendant(of: dialog, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();
    expect((tester.widget(prompt).key as ValueKey<int>).value, questionId);
    expect(displayedChoices(), unorderedEquals(beforeRetry));
    expect(displayedChoices(), isNot(orderedEquals(beforeRetry)));
    final correctSlot = displayedChoices().indexOf(
      beforeRetry[question.correctIndex],
    );
    await tester.tap(buttons.at(correctSlot));
    await tester.pumpAndSettle();
    expect(find.text('सही!'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('मिले सितारे: [1-3]')), findsOneWidget);
    tester.view.physicalSize = const Size(640, 360);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('अगला स्तर').hitTestable(), findsOneWidget);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.text('स्तर फिर खेलें'), findsNothing);
    final next = find.widgetWithText(FilledButton, 'अगला स्तर');
    final selector = find.widgetWithText(TextButton, 'स्तर चयन पर वापस जाएँ');
    expect(tester.getCenter(selector).dx, lessThan(tester.getCenter(next).dx));
    expect(
      tester.getCenter(selector).dy,
      closeTo(tester.getCenter(next).dy, 1),
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(
      (tester.widget(prompt).key as ValueKey<int>).value,
      isNot(questionId),
    );
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);
    tester.view.physicalSize = const Size(640, 360);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(buttons.first).height, greaterThanOrEqualTo(44));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('स्तर चुनें · 500'), findsOneWidget);
  });
}

class _TestStopwatch extends Stopwatch {
  Duration _elapsed = Duration.zero;
  bool _running = false;
  @override
  Duration get elapsed => _elapsed;
  @override
  int get elapsedMilliseconds => _elapsed.inMilliseconds;
  @override
  bool get isRunning => _running;
  @override
  void start() => _running = true;
  @override
  void stop() => _running = false;
  @override
  void reset() => _elapsed = Duration.zero;
  void advance(Duration duration) {
    if (_running) _elapsed += duration;
  }
}
