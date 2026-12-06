import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/day_page.dart';
import 'package:asu_planner/pages/month_page.dart';
import 'package:asu_planner/pages/week_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// December 2026 is the launch month: its pages must carry their own year's
/// marks — Christmas Day as a public holiday (red), World Arabic Language Day
/// as an ASU event (gold) — never 2027's entries leaking across.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  Future<AppState> pumpAt(WidgetTester tester, Widget body, DateTime date) async {
    final store = await Store.open();
    final app = AppState()..setDate(date);
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: app,
        child: MaterialApp(home: Scaffold(body: body)),
      ),
    ));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('the Dec 2026 month page lists its own Christmas and event',
      (tester) async {
    // Phone width: the grid cells carry dots, so the list under the grid is
    // the only place the names render — one row each.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAt(tester, const MonthView(), DateTime(2026, 12, 18));

    expect(find.textContaining('World Arabic Language Day'), findsOneWidget);
    expect(find.textContaining('Christmas Day'), findsOneWidget);
    expect(find.textContaining('Fri 18 Dec'), findsOneWidget,
        reason: 'the event is dated 2026 (Friday)');
    expect(find.textContaining('Fri 25 Dec'), findsOneWidget,
        reason: 'Christmas is dated 2026 (Friday)');
    expect(find.textContaining('Sat 25 Dec'), findsNothing,
        reason: 'the 2027 Christmas must not leak onto the 2026 page');
  });

  testWidgets('week rows carry the December 2026 marks', (tester) async {
    // 21–27 Dec 2026 is week page 3; its Friday is Christmas Day.
    await pumpAt(tester, const WeekView(), DateTime(2026, 12, 25));
    expect(find.text('Christmas Day'), findsOneWidget,
        reason: 'DayMark on the Friday row');
  });

  testWidgets('25 Dec 2026 chips as a public holiday', (tester) async {
    await pumpAt(tester, const DayView(), DateTime(2026, 12, 25));
    expect(find.text('25 DECEMBER 2026'), findsOneWidget);
    expect(find.text('Christmas Day'), findsOneWidget);
    expect(find.textContaining('PUBLIC HOLIDAY'), findsOneWidget);
  });

  testWidgets('18 Dec 2026 is an event, not a holiday', (tester) async {
    await pumpAt(tester, const DayView(), DateTime(2026, 12, 18));
    expect(find.text('World Arabic Language Day'), findsOneWidget);
    expect(find.text('EVENT'), findsOneWidget);
    expect(find.textContaining('PUBLIC HOLIDAY'), findsNothing);
  });
}
