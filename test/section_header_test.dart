import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:asu_planner/widgets/common.dart';

/// The Arabic title and its date line sit one above the other with no
/// intrinsic gap: Arabic glyphs fill their line boxes edge to edge, so the
/// date line visually hugged the title (reported on the week header).
void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('the Arabic date line clears the Arabic title', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SectionHeader(
          titleEn: 'Week 49',
          subEn: '1 DEC - 6 DEC 2026',
          titleAr: 'الأسبوع ٤٩',
          subAr: '١ ديسمبر - ٦ ديسمبر ٢٠٢٦',
          titleSize: 36,
        ),
      ),
    ));
    await tester.pump();

    final title = tester.renderObject<RenderParagraph>(find.text('الأسبوع ٤٩'));
    final sub = tester.renderObject<RenderParagraph>(find.text('١ ديسمبر - ٦ ديسمبر ٢٠٢٦'));
    final titleBottom = title.localToGlobal(title.size.bottomLeft(Offset.zero)).dy;
    final gap = sub.localToGlobal(Offset.zero).dy - titleBottom;
    expect(gap, greaterThanOrEqualTo(4),
        reason: 'the date line hugged the title; it needs explicit air '
            '(got $gap)');
    expect(tester.takeException(), isNull);
  });
}
