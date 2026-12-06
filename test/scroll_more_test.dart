import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:asu_planner/widgets/common.dart';

/// The app-wide "there is more below" hint: subtle fade + chevron over the
/// bottom edge of a scrollable, visible only while content extends past the
/// viewport. Short content must look untouched.
void main() {
  Future<void> pumpScrollable(WidgetTester tester, {required double contentHeight}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ScrollMore(
          child: SingleChildScrollView(
            child: SizedBox(height: contentHeight, width: double.infinity),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  double hintOpacity(WidgetTester tester) =>
      tester.widget<AnimatedOpacity>(find.byKey(const ValueKey('scroll-hint'))).opacity;

  testWidgets('content that fits shows no hint', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpScrollable(tester, contentHeight: 200);
    expect(hintOpacity(tester), 0,
        reason: 'a short page must look untouched');
  });

  testWidgets('overflowing content shows the hint without any scrolling',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpScrollable(tester, contentHeight: 2000);
    expect(hintOpacity(tester), 1,
        reason: 'metrics land on first layout — no scroll should be needed');
  });

  testWidgets('the hint is gone at the bottom and returns when scrolling back',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpScrollable(tester, contentHeight: 2000);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(hintOpacity(tester), 0,
        reason: 'the hint disappears once the scroll reaches the bottom');

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(hintOpacity(tester), 1,
        reason: 'and returns when there is more below again');
  });
}
