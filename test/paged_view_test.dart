import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/data/calendar_math.dart';
import 'package:asu_planner/data/content.dart';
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
    SharedPreferences.setMockInitialValues({'ui:noticeSeen': true});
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
    // Selection left in week 3 (Fri 22 Jan = Lemon) while the page shows
    // week 2 (11–17 Jan) — the exact state a dropped swipe produced.
    await pumpWeek(tester, date: DateTime(2027, 1, 22), page: 2);

    expect(find.text(wordAt(DateTime(2027, 1, 11))!.ar), findsOneWidget,
        reason: 'week 2 shows Monday 11 Jan — Sugar, not the stale Lemon');
    expect(find.text(wordAt(DateTime(2027, 1, 22))!.ar), findsNothing);
  });

  testWidgets('fling forward and back keeps word, date and page in step',
      (tester) async {
    // Fri 15 Jan sits in week 2 under Sugar; the next week is Lemon.
    final app = await pumpWeek(tester, date: DateTime(2027, 1, 15));
    expect(find.text(wordAt(DateTime(2027, 1, 15))!.ar), findsOneWidget,
        reason: 'Sugar on week 2');

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 800);
    await tester.pumpAndSettle();
    expect(app.date, DateTime(2027, 1, 22), reason: 'weekday preserved');
    expect(find.text(wordAt(DateTime(2027, 1, 22))!.ar), findsOneWidget,
        reason: 'Lemon on week 3');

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

    final n = weekIndex(DateTime(2027, 6, 15)) + 1;
    expect(find.text('Week $n'), findsOneWidget,
        reason: 'the pager settled on the final date — no stale sync '
            'fought it and no reconcile loop hung');
    expect(app.date, DateTime(2027, 6, 15));
  });

  testWidgets('weekWordDate clamps out-of-week selections into coverage',
      (tester) async {
    // Week 0 is Mon 28 Dec 2026 – Sun 3 Jan 2027: its 2026 days must show
    // the launch word, not January's — coverage clamp, not plan year.
    expect(weekWordDate(0, DateTime(2027, 6, 15)), DateTime(2026, 12, 28));
    expect(wordAt(weekWordDate(0, DateTime(2027, 6, 15)))!.en, 'Market');
    // An in-week selection wins, so mid-week word changes still show.
    expect(weekWordDate(2, DateTime(2027, 1, 16)), DateTime(2027, 1, 16));
    expect(wordAt(weekWordDate(2, DateTime(2027, 1, 16)))!.en, 'Lemon');
  });
}
