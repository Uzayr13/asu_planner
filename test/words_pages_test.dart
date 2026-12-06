import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/words_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// The vocabulary table grew from one page of 13 rows to three (39 rows).
///
/// Pagination is a view concern: rows stay global `word:<row>:<col>`, so
/// page 0 is rows 0–12, page 1 is 13–25, page 2 is 26–38 — every pre-existing
/// key and backup keeps working.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  // Column 0 cells are keyed InkWells (Arabic keyboard targets); the rest
  // are EditableBoxes carrying their store key.
  Finder cell(String key) => find.byWidgetPredicate((w) =>
      (w is EditableBox && w.storeKey == key) ||
      (w.key == ValueKey(key)));

  testWidgets('three pages of thirteen rows, global keys', (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(),
        child: const MaterialApp(home: Scaffold(body: WordsView())),
      ),
    ));
    await tester.pumpAndSettle();

    expect(cell('word:0:0'), findsOneWidget, reason: 'page 1 opens at row 0');
    expect(cell('word:12:3'), findsOneWidget, reason: 'and ends at row 12');
    expect(cell('word:13:0'), findsNothing, reason: 'row 13 lives on page 2');

    // Drags start over the header: a drag beginning on a cell's text field
    // is claimed by the field in widget tests and never pages the view.
    Future<void> swipe() async {
      await tester.timedDragFrom(const Offset(400, 100), const Offset(-400, 0),
          const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }

    await swipe();
    expect(cell('word:13:0'), findsOneWidget, reason: 'page 2 starts at 13');
    expect(cell('word:25:3'), findsOneWidget, reason: 'and ends at 25');
    expect(cell('word:0:0'), findsNothing);

    await swipe();
    expect(cell('word:26:0'), findsOneWidget, reason: 'page 3 starts at 26');
    expect(cell('word:38:3'), findsOneWidget, reason: 'and ends at 38');
    expect(cell('word:25:0'), findsNothing);
  });

  testWidgets('each page is labelled', (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(),
        child: const MaterialApp(home: Scaffold(body: WordsView())),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('PAGE 1'), findsOneWidget);
    await tester.timedDragFrom(const Offset(400, 100), const Offset(-400, 0),
        const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('PAGE 2'), findsOneWidget);
    await tester.timedDragFrom(const Offset(400, 100), const Offset(400, 0),
        const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('PAGE 1'), findsOneWidget, reason: 'back to 1');
  });

  testWidgets('typed words survive a page swipe', (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(),
        child: const MaterialApp(home: Scaffold(body: WordsView())),
      ),
    ));
    await tester.pumpAndSettle();

    await store.setText('word:0:0', 'سوق');
    await tester.pumpAndSettle();
    await tester.timedDragFrom(const Offset(400, 100), const Offset(-400, 0),
        const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.timedDragFrom(const Offset(400, 100), const Offset(400, 0),
        const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(store.text('word:0:0'), 'سوق', reason: 'keys are global — paging '
        'around never moves or loses a word');
    expect(tester.takeException(), isNull);
  });
}
