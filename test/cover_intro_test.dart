import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/main.dart';
import 'package:asu_planner/pages/cover_page.dart';
import 'package:asu_planner/store.dart';

/// The cover opens itself: holds ~2s, fades over the last 400ms, and only
/// then does the first-run getting-started guide fire — it must not pop over
/// the still fading cover. Fresh prefs each test, so the guide is expected.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the cover holds, fades, then the guide fires', (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(PlannerApp(store: store));

    expect(find.byType(CoverPage), findsOneWidget, reason: 'cover at t=0');
    expect(find.text('Get Yawmi on your device'), findsNothing,
        reason: 'the guide waits for the intro');

    await tester.pump(const Duration(milliseconds: 2100)); // mid-fade
    expect(find.byType(CoverPage), findsOneWidget, reason: 'still fading');
    expect(find.text('Get Yawmi on your device'), findsNothing,
        reason: 'the guide still waits');

    await tester.pumpAndSettle();
    expect(find.byType(CoverPage), findsNothing, reason: 'cover gone');
    expect(find.text('Get Yawmi on your device'), findsOneWidget,
        reason: 'the guide fires once the intro completes');
  });

  testWidgets('tapping the cover skips the hold', (tester) async {
    final store = await Store.open();
    await tester.pumpWidget(PlannerApp(store: store));
    await tester.pump(const Duration(seconds: 1)); // mid-hold

    await tester.tap(find.byType(CoverPage));
    await tester.pumpAndSettle();

    expect(find.byType(CoverPage), findsNothing, reason: 'skip ran the fade');
    expect(find.text('Get Yawmi on your device'), findsOneWidget,
        reason: 'the guide still follows the intro');
  });
}
