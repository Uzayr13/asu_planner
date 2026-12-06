import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/month_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/theme.dart';
import 'package:asu_planner/widgets/common.dart';
import 'package:asu_planner/widgets/month_words_band.dart';

/// The month cell must keep its note field on holiday days.
///
/// The reported bug: on days with a public holiday the writable box was
/// gone. The field was always built — the fixed row height clipped it and
/// the clip rejected its taps — so these tests assert presence *and*
/// hittability at the tightest sizes, plus the clip backstop for filled
/// multi-line notes.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  Future<Store> pumpMay(WidgetTester tester, double scale,
      {Size size = const Size(320, 568)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final store = await Store.open();
    final app = AppState();
    // May 2027: Labour Day (1 May) sits in the six-row grid — the tightest
    // rowH floor on the matrix.
    app.setDate(DateTime(2027, 5, 1));
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: app,
        child: const MaterialApp(home: Scaffold(body: MonthView())),
      ),
    ));
    await tester.pumpAndSettle();
    return store;
  }

  Finder noteFor(String key) => find.byWidgetPredicate(
      (w) => w is EditableBox && w.storeKey == key);

  for (final scale in [1.0, 2.0]) {
    testWidgets('the holiday note is visible and hittable @ ${scale}x',
        (tester) async {
      await pumpMay(tester, scale);

      final note = noteFor('day:2027-05-01');
      expect(note, findsOneWidget, reason: 'Labour Day builds its note box');

      // At 2.0x the doubled header stack pushes the first grid row below
      // the fold — the page scrolls, so bring the note on-screen first.
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();

      // The exact regression: the note existed but sat below the cell's
      // clip, which rejected the hit — invisible and dead. A hit at its
      // centre must reach the editable, not the clip.
      final hit = tester.hitTestOnBinding(tester.getCenter(note));
      expect(
        hit.path
            .any((e) => e.target.runtimeType.toString().contains('Editable')),
        isTrue,
        reason: 'the note must take the tap — the clip used to swallow it',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a filled multi-line holiday note clips, it does not assert',
      (tester) async {
    final store = await pumpMay(tester, 1.0);
    await store.setText(
        'day:2027-05-01', 'one\ntwo\nthree\nfour\nfive\nsix\nseven');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull,
        reason: 'the ClipRect backstop absorbs a note taller than the cell');
  });

  testWidgets('wide cells show the holiday name beside the number',
      (tester) async {
    await pumpMay(tester, 1.0, size: const Size(768, 1024));
    final cellName = find.byWidgetPredicate((w) =>
        w is Text &&
        w.textSpan?.toPlainText().contains('Labour Day') == true);
    expect(cellName, findsOneWidget,
        reason: '≥56pt interior: the name is legible beside the date');
  });

  testWidgets('phone cells keep only the marker — names live in the list',
      (tester) async {
    await pumpMay(tester, 1.0);
    final cellName = find.byWidgetPredicate((w) =>
        w is Text &&
        w.textSpan?.toPlainText().contains('Labour Day') == true);
    expect(cellName, findsNothing,
        reason: 'at ~30pt interior the name would be garbage; the HolidayList '
            'under the month carries it instead');
    expect(find.text('Labour Day'), findsOneWidget,
        reason: 'and the list does show it');
  });

  BoxDecoration todayDecoration(WidgetTester tester) {
    final chip = tester.widget<Container>(find.byKey(const ValueKey('today-chip')));
    return chip.decoration! as BoxDecoration;
  }

  testWidgets('today wears a navy ring — even on a holiday', (tester) async {
    // 1 May 2027 is Labour Day: ring + red digit + holiday tint coexist.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(now: DateTime(2027, 5, 1)),
        child: const MaterialApp(home: Scaffold(body: MonthView())),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('today-chip')), findsOneWidget,
        reason: 'exactly one cell is today — 2 May carries no ring');
    final d = todayDecoration(tester);
    expect((d.border! as Border).top.color, C.navy);
    expect((d.border! as Border).top.width, 1.5);
    expect(d.color, isNull, reason: 'non-event today: ring only, no fill');
  });

  testWidgets('the ring coexists with the event gold fill', (tester) async {
    // 18 Dec 2026 is World Arabic Language Day: gold circle + navy ring.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(now: DateTime(2026, 12, 18)),
        child: const MaterialApp(home: Scaffold(body: MonthView())),
      ),
    ));
    await tester.pumpAndSettle();

    final d = todayDecoration(tester);
    expect(d.color, C.gold, reason: 'the event fill stays');
    expect((d.border! as Border).top.color, C.navy, reason: 'and the ring reads over it');
  });

  testWidgets('the words band clears the header rule', (tester) async {
    await pumpMay(tester, 1.0);
    final gap = tester.getTopLeft(find.byType(MonthWordsBand)).dy -
        tester.getBottomLeft(find.byType(SectionHeader)).dy;
    expect(gap, greaterThanOrEqualTo(8),
        reason: 'the band sat flush against the dotted rule; it must clear it '
            '(got $gap)');
  });
}
