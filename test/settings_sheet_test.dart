import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/pages/settings_sheet.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// The settings sheet header mirrors the bilingual title pattern, and needs
/// the same fix the section headers did: a Flexible Arabic Text without an
/// Align floats in the middle of its flex slot instead of hugging the right
/// edge (reported on a phone: "الإعدادات" sat in the middle of the row).
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'ui:gettingStartedSeen': true});
  });

  testWidgets('الإعدادات hugs the right edge of the sheet', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: const MaterialApp(home: Scaffold(body: SettingsSheet())),
    ));
    await tester.pumpAndSettle();

    // The first Divider (under the header) spans the sheet's full content
    // width — the right edge the title must sit on. (The sheet has several.)
    final content = tester.getRect(find.byType(Divider).first);
    final ar = tester.getRect(find.text('الإعدادات'));
    expect(ar.right, greaterThanOrEqualTo(content.right - 4),
        reason: 'the Arabic title must sit on the right edge; it floats '
            'mid-row without an Align (got ${ar.right}, want ≥ ${content.right - 4})');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Getting started row forces the guide open', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: const MaterialApp(home: Scaffold(body: SettingsSheet())),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Getting started'));
    await tester.pumpAndSettle();

    // The flag is already set (setUp) — the row must show the guide anyway.
    expect(find.text('Get Yawmi on your device'), findsOneWidget);
  });

  testWidgets('the sheet can be closed', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await Store.open();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => SettingsSheet.open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    // The sheet is tall enough to hide the barrier — the close button is
    // the only reliable way out (reported: "we can't exit the page").
    await tester.tap(find.byTooltip('Close · إغلاق'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);
  });
}
