import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/data/calendar_math.dart';
import 'package:asu_planner/data/content.dart';
import 'package:asu_planner/pages/day_page.dart';
import 'package:asu_planner/pages/week_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// Regression nets for the week-word staleness and the PagedView sync.
///
/// The word must follow the page the user is looking at (not a selection
/// that a dropped swipe left behind), and programmatic date jumps must
/// settle on the last date without a stale sync fighting the pager.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  Future<AppState> pumpWeek(WidgetTester tester,
      {DateTime? date, int? page}) async {
    final store = await Store.open();
    final app = AppState();
    if (date != null) app.setDate(date);
    // PagedView wraps every page in a scroll view; standalone WeekPage
    // needs the same wrapper or its Column overflows the bare Scaffold.
    final body = page != null
        ? SingleChildScrollView(child: WeekPage(index: page))
        : const WeekView();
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

  testWidgets('the week word follows the page, not a stale selection',
      (tester) async {
    // Selection left in the 18–24 Jan week (Fri 22 Jan = Lemon) while the
    // page shows 11–17 Jan — the exact state a dropped swipe produced.
    await pumpWeek(tester, date: DateTime(2027, 1, 22), page: 6);

    expect(find.text(wordAt(DateTime(2027, 1, 11))!.ar), findsOneWidget,
        reason: 'the 11–17 Jan page shows Monday 11 Jan — Sugar, not the stale Lemon');
    expect(find.text(wordAt(DateTime(2027, 1, 22))!.ar), findsNothing);
  });

  testWidgets('fling forward and back keeps word, date and page in step',
      (tester) async {
    // Fri 15 Jan sits in the 11–17 Jan week under Sugar; the next is Lemon.
    final app = await pumpWeek(tester, date: DateTime(2027, 1, 15));
    expect(find.text(wordAt(DateTime(2027, 1, 15))!.ar), findsOneWidget,
        reason: 'Sugar on the 11–17 Jan week');

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 800);
    await tester.pumpAndSettle();
    expect(app.date, DateTime(2027, 1, 22), reason: 'weekday preserved');
    expect(find.text(wordAt(DateTime(2027, 1, 22))!.ar), findsOneWidget,
        reason: 'Lemon on the 18–24 Jan week');

    await tester.fling(find.byType(PageView), const Offset(400, 0), 800);
    await tester.pumpAndSettle();
    expect(app.date, DateTime(2027, 1, 15), reason: 'selection restored');
    expect(find.text(wordAt(DateTime(2027, 1, 15))!.ar), findsOneWidget,
        reason: 'back to Sugar — the reported regression');
  });

  testWidgets('rapid date jumps settle on the last date', (tester) async {
    final app = await pumpWeek(tester);
    app.setDate(DateTime(2027, 3, 15));
    app.setDate(DateTime(2027, 6, 15));
    await tester.pumpAndSettle();

    final n = weekNumber(weekIndex(DateTime(2027, 6, 15)));
    expect(find.text('Week $n'), findsOneWidget,
        reason: 'the pager settled on the final date — no stale sync '
            'fought it and no reconcile loop hung');
    expect(app.date, DateTime(2027, 6, 15));
  });

  testWidgets('swiping back from Week 1 reaches the December weeks',
      (tester) async {
    // The reported bug: swiping left from the 28 Dec – 3 Jan week (Week 1)
    // used to dead-end — the December weeks had no pages at all.
    final app = await pumpWeek(tester, date: DateTime(2027, 1, 1));
    expect(find.text('Week 1'), findsOneWidget, reason: 'the New Year week');

    for (final label in ['Week 52', 'Week 51', 'Week 50', 'Week 49']) {
      await tester.fling(find.byType(PageView), const Offset(400, 0), 800);
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget,
          reason: 'each December 2026 week page is reachable');
    }
    expect(find.textContaining('1 DEC - 6 DEC 2026'), findsOneWidget,
        reason: 'week 0 header clips to the planner span');
    expect(inPlannerSpan(app.date), isTrue,
        reason: 'paging into December no longer snaps back to 2027');
    expect(app.date, DateTime(2026, 12, 4), reason: 'weekday (Friday) preserved');
  });

  testWidgets('day pages reach December 2026 and say so in the header',
      (tester) async {
    final store = await Store.open();
    final app = AppState()..setDate(DateTime(2026, 12, 25));
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: app,
        child: const MaterialApp(home: Scaffold(body: DayView())),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('25 DECEMBER 2026'), findsOneWidget,
        reason: 'the header shows the day page\'s own year');
    expect(app.date, DateTime(2026, 12, 25), reason: 'the page holds December');
  });

  testWidgets('weekWordDate clamps every result into coverage', (tester) async {
    // Week 0 is Mon 30 Nov – Sun 6 Dec 2026; an out-of-week selection clamps
    // into the word range, so the page shows the launch word either way.
    expect(weekWordDate(0, DateTime(2027, 6, 15)), DateTime(2026, 12, 1));
    expect(wordAt(weekWordDate(0, DateTime(2027, 6, 15)))!.en, 'Market');
    expect(weekWordDate(0, DateTime(2026, 12, 2)), DateTime(2026, 12, 2),
        reason: 'Market covers the whole month — an in-week December selection '
            'resolves directly');
    expect(wordAt(weekWordDate(0, DateTime(2026, 12, 2)))!.en, 'Market');
    // Week 1 (28 Dec – 3 Jan, page 4) still shows Market on its 2026 days
    // via the coverage clamp, not January's Sugar.
    expect(weekWordDate(4, DateTime(2027, 6, 15)), DateTime(2026, 12, 28));
    expect(wordAt(weekWordDate(4, DateTime(2027, 6, 15)))!.en, 'Market');
    // An in-week selection wins inside coverage, so mid-week word changes show.
    expect(weekWordDate(6, DateTime(2027, 1, 16)), DateTime(2027, 1, 16));
    expect(wordAt(weekWordDate(6, DateTime(2027, 1, 16)))!.en, 'Lemon');
  });
}
