import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/main.dart';
import 'package:asu_planner/pages/getting_started.dart';
import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// The first-run guide: two cards (devices, then backups), shown once, and
/// re-openable from Settings. Replaces the old one-shot welcome notice.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  /// Bare shell: a button that opens the guide and keeps the result future.
  Future<void> pumpShell(WidgetTester tester, {required bool viaMaybe}) async {
    await tester.pumpWidget(StoreScope(
      store: await Store.open(),
      child: MaterialApp(
        home: Scaffold(
          body: _Shell(viaMaybe: viaMaybe),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<bool> resultOf(WidgetTester tester) =>
      tester.state<_ShellState>(find.byType(_Shell)).result!;

  testWidgets('first run shows the devices card; Next reaches the backup card',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('Get Yawmi on your device'), findsOneWidget);
    expect(find.text('Apple devices — iPhone, iPad, Mac'), findsOneWidget);
    expect(find.text('Android'), findsOneWidget);
    expect(find.text('Windows'), findsOneWidget);

    await tester.tap(find.text('Next · التالي'));
    await tester.pumpAndSettle();

    expect(find.text('Keep your notes safe'), findsOneWidget);
    expect(find.text('Save a copy'), findsOneWidget);
    expect(find.text('Bring it back'), findsOneWidget);
    expect(find.text('Open Settings · فتح الإعدادات'), findsOneWidget);
  });

  testWidgets('Skip dismisses and records the flag', (tester) async {
    final store = await Store.open();
    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip · تخطي'));
    await tester.pumpAndSettle();

    expect(find.text('Get Yawmi on your device'), findsNothing);
    expect(store.flag(kGettingStartedSeenKey), isTrue);
  });

  testWidgets('Done records the flag', (tester) async {
    final store = await Store.open();
    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next · التالي'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Done · تم'));
    await tester.pumpAndSettle();

    expect(find.text('Keep your notes safe'), findsNothing);
    expect(store.flag(kGettingStartedSeenKey), isTrue);
  });

  testWidgets('a barrier dismiss records nothing — it re-shows next launch',
      (tester) async {
    final store = await Store.open();
    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    // Tap outside the dialog: the deliberate "re-show over silent loss" rule.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(find.text('Get Yawmi on your device'), findsNothing);
    expect(store.flag(kGettingStartedSeenKey), isFalse);
  });

  testWidgets('Back returns to the devices card', (tester) async {
    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next · التالي'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back · رجوع'));
    await tester.pumpAndSettle();

    expect(find.text('Get Yawmi on your device'), findsOneWidget);
    expect(find.text('Keep your notes safe'), findsNothing);
  });

  testWidgets('Open Settings resolves true and records the flag',
      (tester) async {
    final store = await Store.open();
    await pumpShell(tester, viaMaybe: false);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next · التالي'));
    await tester.pumpAndSettle();

    // The pill sits below the card's scroll fold — scroll it into view first.
    await tester.ensureVisible(find.text('Open Settings · فتح الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Settings · فتح الإعدادات'));
    await tester.pumpAndSettle();

    expect(await resultOf(tester), isTrue,
        reason: 'the guide hands the "open Settings" intent to its caller');
    expect(store.flag(kGettingStartedSeenKey), isTrue);
  });

  testWidgets('maybeShow is a no-op once the guide has been seen',
      (tester) async {
    final store = await Store.open();
    await store.setFlag(kGettingStartedSeenKey, true);
    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('Get Yawmi on your device'), findsNothing);
  });

  testWidgets('show() forces the guide open even when already seen',
      (tester) async {
    final store = await Store.open();
    await store.setFlag(kGettingStartedSeenKey, true);
    await pumpShell(tester, viaMaybe: false);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('Get Yawmi on your device'), findsOneWidget,
        reason: 'the Settings row must be able to re-open the guide');
  });

  testWidgets('both cards fit a tiny phone at 2.0x text scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await pumpShell(tester, viaMaybe: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'devices card at 2.0x');

    await tester.tap(find.text('Next · التالي'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'backup card at 2.0x');
  });

  testWidgets('first run: Open Settings lands on the settings sheet',
      (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(PlannerApp(store: store));
    await tester.pumpAndSettle(); // runs the cover intro

    expect(find.text('Get Yawmi on your device'), findsOneWidget,
        reason: 'the gate fires the guide once the cover is gone');
    await tester.tap(find.text('Next · التالي'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Open Settings · فتح الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Settings · فتح الإعدادات'));
    await tester.pumpAndSettle();

    expect(find.text('Export my notes'), findsOneWidget,
        reason: 'the gate acts on the guide\'s intent');
    expect(find.text('Getting started'), findsOneWidget,
        reason: 'the guide is re-openable from the sheet');
  });
}

/// Button shell that opens the guide and keeps the result future around.
class _Shell extends StatefulWidget {
  const _Shell({required this.viaMaybe});
  final bool viaMaybe;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  Future<bool>? result;

  @override
  Widget build(BuildContext context) => Center(
        child: TextButton(
          onPressed: () => result = widget.viaMaybe
              ? GettingStarted.maybeShow(context)
              : GettingStarted.show(context),
          child: const Text('go'),
        ),
      );
}
