import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/day_page.dart';
import 'package:asu_planner/pages/week_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/theme.dart';
import 'package:asu_planner/widgets/common.dart';

/// The ✓ beside the day word box and the week strip's M/T/W… dots are one
/// tracker: both read and write the same per-day flag `habit:<monday>:<dow>`.
/// Checking on the Day page therefore ticks the matching week dot.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  testWidgets('the day checkbox draws a real tick, not a missing glyph',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(),
        child: const MaterialApp(home: Scaffold(body: DayView())),
      ),
    ));
    await tester.pumpAndSettle();

    // The '✓' character is in none of the bundled fonts — the canvas paints
    // the missing glyph as a little box (reported as a question mark). The
    // tick must be a real icon.
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the day ✓ ticks the same flag the week strip shows',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final wednesday = DateTime(2027, 6, 16);
    final store = await Store.open();
    final app = AppState()..setDate(wednesday);

    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: app,
        child: const MaterialApp(home: Scaffold(body: DayView())),
      ),
    ));
    await tester.pumpAndSettle();

    final dayDot = find.byType(HabitDot);
    expect(dayDot, findsOneWidget, reason: 'the ✓ beside the word box');
    await tester.ensureVisible(dayDot);
    await tester.pumpAndSettle();
    await tester.tap(dayDot);
    await tester.pumpAndSettle();
    expect(store.flag(habitKey(wednesday)), isTrue,
        reason: 'checking the day box sets the shared per-day flag');

    // Same store, week view: the strip dot for that day reads the same flag.
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: app,
        child: const MaterialApp(home: Scaffold(body: WeekView())),
      ),
    ));
    await tester.pumpAndSettle();

    final weekDot = find.byWidgetPredicate(
        (w) => w is HabitDot && w.storeKey == habitKey(wednesday));
    expect(weekDot, findsOneWidget, reason: 'the week strip has that day\'s box');
    final filled = find.descendant(
        of: weekDot,
        matching: find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == C.gold));
    expect(filled, findsOneWidget,
        reason: 'and it renders checked — the day box already ticked it');
  });
}
