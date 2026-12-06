import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/words_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/arabic_keyboard.dart';
import 'package:asu_planner/widgets/common.dart';

/// The الكلمة column types through the in-app Arabic keyboard — never the
/// system keyboard — while the other three columns keep their EditableBox.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  Future<Store> pumpWords(WidgetTester tester,
      {Size size = const Size(320, 568), double scale = 1.0}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(),
        child: const MaterialApp(home: Scaffold(body: WordsView())),
      ),
    ));
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('tapping الكلمة opens the panel and types Arabic',
      (tester) async {
    final store = await pumpWords(tester);
    expect(find.byType(ArabicKeyboard), findsNothing);

    await tester.tap(find.byKey(const ValueKey('word:0:0')));
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget,
        reason: 'the الكلمة column opens the in-app keyboard');

    await tester.tap(find.descendant(
        of: find.byType(ArabicKeyboard), matching: find.text('س')));
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(ArabicKeyboard), matching: find.text('و')));
    await tester.pumpAndSettle();
    expect(store.text('word:0:0'), 'سو', reason: 'keys append in order');
  });

  testWidgets('backspace is grapheme-safe and Done closes', (tester) async {
    final store = await pumpWords(tester);
    await store.setText('word:0:0', 'سُكَّر'); // shadda + harakat on ك
    await tester.tap(find.byKey(const ValueKey('word:0:0')));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pumpAndSettle();
    expect(store.text('word:0:0'), 'سُكَّ',
        reason: 'backspace removes the whole ر, not a bare combining mark');

    await tester.tap(find.text('تم · Done'));
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsNothing);
  });

  testWidgets('the Meaning column keeps the system path and closes the panel',
      (tester) async {
    await pumpWords(tester);
    await tester.tap(find.byKey(const ValueKey('word:0:0')));
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget);

    final meaning = find.byWidgetPredicate(
        (w) => w is EditableBox && w.storeKey == 'word:0:1');
    // The panel shrinks the table, so the row can sit below the fold —
    // scroll it into view first, exactly as a user would.
    await tester.ensureVisible(meaning);
    await tester.pumpAndSettle();
    await tester.tap(meaning);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsNothing,
        reason: 'any pointer on the table closes the panel');
    expect(meaning, findsOneWidget, reason: 'and Meaning is still editable');
  });

  testWidgets('swiping pages closes the panel', (tester) async {
    await pumpWords(tester);
    await tester.tap(find.byKey(const ValueKey('word:0:0')));
    await tester.pumpAndSettle();

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 800);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsNothing);
  });

  testWidgets('panel and table fit at 320x568 @ 2.0x', (tester) async {
    await pumpWords(tester, scale: 2.0);
    await tester.tap(find.byKey(const ValueKey('word:0:0')));
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
