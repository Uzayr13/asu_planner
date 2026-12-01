import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:asu_planner/pages/cover_page.dart';

/// The cover paints as a Stack sibling of the Scaffold — outside every
/// Material. MaterialApp's fallback text style marks such text with a bright
/// yellow double underline (`decorationColor: 0xFFFFFF00`,
/// `TextDecorationStyle.double`) to warn developers, and text styles that
/// leave `decoration` unset inherit it. The cover's words must opt out —
/// the T helpers set `decoration: none` and the page sits under a transparent
/// Material. Without the fix every word on the splash page wore those yellow
/// "underlines" on web.
void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('cover words inherit no decoration outside Material',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(
      home: Stack(fit: StackFit.expand, children: [
        Scaffold(body: SizedBox.shrink()),
        Positioned.fill(child: CoverPage()),
      ]),
    ));
    await tester.pump();

    for (final label in [
      'DIGITAL PLANNER 2027',
      'ARABIC SPEAKING UNION - MAURITIUS',
    ]) {
      final para = tester.renderObject<RenderParagraph>(find.text(label));
      expect(para.text.style!.decoration, TextDecoration.none,
          reason: '$label must not inherit the yellow double underline');
    }
    expect(tester.takeException(), isNull);
  });
}
