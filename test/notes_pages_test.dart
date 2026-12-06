import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/notes_page.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// Notes grew from two ruled pages to four. Keys stay `note:<page>:<line>`
/// 1-based — pages 3 and 4 are new keys, so every old backup keeps working.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  testWidgets('four pages are reachable and old keys are untouched',
      (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: AppScope(
        app: AppState(),
        child: const MaterialApp(home: Scaffold(body: NotesView())),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('PAGE 1'), findsOneWidget);
    await store.setText('note:1:0', 'first page note');
    await store.setText('note:3:5', 'page three note');

    for (var i = 0; i < 3; i++) {
      // Drags must start outside the text fields: in widget tests a drag
      // that begins on a TextField is claimed by the field and never
      // reaches the PageView. Devices are not affected — there, swiping
      // over note fields pages fine (as the week views show).
      await tester.timedDragFrom(const Offset(400, 100), const Offset(-400, 0),
          const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }
    expect(find.text('PAGE 4'), findsOneWidget, reason: 'four pages swipe');
    expect(
      find.byWidgetPredicate(
          (w) => w is EditableBox && w.storeKey == 'note:4:19'),
      findsOneWidget,
      reason: 'page 4 lines carry the 1-based key shape',
    );
    expect(store.text('note:3:5'), 'page three note');
    expect(store.text('note:1:0'), 'first page note',
        reason: 'paging never moves or loses a note');
    expect(tester.takeException(), isNull);
  });
}
