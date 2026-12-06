import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/day_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/arabic_keyboard.dart';
import 'package:asu_planner/widgets/common.dart';

/// The day view's "one Arabic word today" box types through the in-app
/// [ArabicKeyboard] — never the system keyboard.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  Future<Store> pumpDay(WidgetTester tester, DateTime date,
      {double scale = 1.0}) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final store = await Store.open();
    final app = AppState()..setDate(date);
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: app,
        child: const MaterialApp(home: Scaffold(body: DayView())),
      ),
    ));
    await tester.pumpAndSettle();
    return store;
  }

  final wordBox = find.byKey(const ValueKey('dv:2026-12-05:word'));

  testWidgets('the word box opens the in-app keyboard and types Arabic',
      (tester) async {
    final store = await pumpDay(tester, DateTime(2026, 12, 5));
    expect(find.byType(ArabicKeyboard), findsNothing);
    expect(
      find.byWidgetPredicate(
          (w) => w is EditableBox && w.storeKey == 'dv:2026-12-05:word'),
      findsNothing,
      reason: 'never a TextField — the system keyboard cannot appear there',
    );

    await tester.ensureVisible(wordBox);
    await tester.pumpAndSettle();
    await tester.tap(wordBox);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget,
        reason: 'tapping the box opens the in-app keyboard');

    await tester.tap(find.descendant(
        of: find.byType(ArabicKeyboard), matching: find.text('س')));
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(ArabicKeyboard), matching: find.text('و')));
    await tester.pumpAndSettle();
    expect(store.text('dv:2026-12-05:word'), 'سو', reason: 'keys append in order');

    await tester.tap(find.text('تم · Done'));
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsNothing, reason: 'Done closes');
    expect(find.text('سو'), findsOneWidget, reason: 'and the box shows the word');
  });

  testWidgets('a schedule field keeps the system path and closes the panel',
      (tester) async {
    await pumpDay(tester, DateTime(2026, 12, 5));
    await tester.ensureVisible(wordBox);
    await tester.pumpAndSettle();
    await tester.tap(wordBox);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget);

    final schedule = find.byWidgetPredicate(
        (w) => w is EditableBox && w.storeKey == 'dv:2026-12-05:h6');
    await tester.ensureVisible(schedule);
    await tester.pumpAndSettle();
    await tester.tap(schedule);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsNothing,
        reason: 'any pointer on the page closes the panel');
    expect(schedule, findsOneWidget, reason: 'and the schedule row is still editable');
  });

  testWidgets('swiping to another day closes the panel', (tester) async {
    await pumpDay(tester, DateTime(2026, 12, 5));
    await tester.ensureVisible(wordBox);
    await tester.pumpAndSettle();
    await tester.tap(wordBox);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget);

    // Over the header: a drag starting on a field is claimed by the field.
    await tester.timedDragFrom(const Offset(160, 100), const Offset(-160, 0),
        const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsNothing);
  });

  testWidgets('panel and page fit at 320x568 @ 2.0x', (tester) async {
    await pumpDay(tester, DateTime(2026, 12, 5), scale: 2.0);
    await tester.ensureVisible(wordBox);
    await tester.pumpAndSettle();
    await tester.tap(wordBox);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicKeyboard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening the panel scrolls the box into view', (tester) async {
    await pumpDay(tester, DateTime(2026, 12, 5));
    await tester.ensureVisible(wordBox);
    await tester.pumpAndSettle();
    await tester.tap(wordBox);
    await tester.pumpAndSettle();

    // The ensureVisible must target the box itself — aligning the page top
    // leaves the box under the panel, invisible to the typist.
    final screen = Offset.zero &
        tester.view.physicalSize / tester.view.devicePixelRatio;
    final box = tester.getRect(wordBox);
    expect(box.top >= 0 && box.bottom <= screen.bottom, isTrue,
        reason: 'the box is fully on screen beside the open keyboard, '
            'got $box vs $screen');
  });
}
