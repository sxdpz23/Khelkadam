import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khelkadam/core/local_game_store.dart';
import 'package:khelkadam/features/parents/parents_screen.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

void main() {
  testWidgets(
    'backgrounding dismisses PIN entry and keeps the dashboard locked',
    (tester) async {
      final store = LocalGameStore(sqlite3.openInMemory());
      addTearDown(store.close);
      FlutterSecureStorage.setMockInitialValues({
        'khelkadam.parent-pin.v1': '{"version":1}',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: ParentsScreen(store: store, translate: (en, hi, mr) => en),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Last 24 hours'), findsNothing);
      await tester.tap(find.text('Unlock with PIN'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '123');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Last 24 hours'), findsNothing);
      await tester.tap(find.text('Unlock with PIN'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );
    },
  );
}
