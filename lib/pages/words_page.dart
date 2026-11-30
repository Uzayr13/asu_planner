import 'package:flutter/material.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// "Words I learned" vocabulary log — one of three pages of a 4-column
/// table ([WordsView] swipes between them). Rows are global: page 0 holds
/// rows 0–12, page 1 holds 13–25, page 2 holds 26–38, keyed `word:<row>:<col>`
/// exactly as before — pagination is a view concern, so every existing key
/// and backup keeps working and the growth is purely additive.
class WordsPage extends StatelessWidget {
  const WordsPage({super.key, required this.page});

  static const rows = 13;
  static const headers = ['الكلمة', 'Meaning', 'Where I heard it', 'Date'];

  /// 0-based page within the three.
  final int page;

  @override
  Widget build(BuildContext context) {
    return PlannerPage(
      activeMonthIndex: null,
      tabsOpenMonthView: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          titleEn: 'Words',
          subEn: 'I LEARNED IN 2027 · PAGE ${page + 1}',
          titleAr: 'كلماتي',
          subAr: 'كلمات تعلّمتها · الصفحة ${toArabicDigits(page + 1)}',
        ),
        const SizedBox(height: 16),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            decoration: BoxDecoration(border: Border.all(color: C.line)),
            child: Column(children: [
              Container(
                color: C.navy,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                child: Row(children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      // Every label gets the same alignment and inset. The
                      // first column used to be right-aligned RTL while the
                      // rest were left-aligned LTR, so 'الكلمة' and 'Meaning'
                      // each sat hard against their shared boundary and read
                      // as one fused blob at every width.
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(headers[i],
                            textAlign: TextAlign.center,
                            textDirection: i == 0 ? TextDirection.rtl : TextDirection.ltr,
                            style: i == 0
                                ? T.ar(13, color: Colors.white70, w: FontWeight.w700)
                                : T.sans(12, color: Colors.white70, w: FontWeight.w700, spacing: .5)),
                      ),
                    ),
                ]),
              ),
              for (var r = 0; r < rows; r++)
                // Min-height plus IntrinsicHeight: a vocab row must grow with
                // system text scale rather than clip the cell.
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var c = 0; c < 4; c++)
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(border: Border.all(color: C.line, width: .5)),
                            child: EditableBox(
                              storeKey: 'word:${page * rows + r}:$c',
                              maxLines: 2,
                              textDirection: c == 0 ? TextDirection.rtl : null,
                              style: c == 0 ? T.ar(15) : T.sans(11),
                              padding: const EdgeInsets.all(8),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Swipeable pages over the vocabulary table — NotesView's plain PageView
/// pattern (no date dimension, so not PagedView).
class WordsView extends StatelessWidget {
  const WordsView({super.key});

  static const pages = 3;

  @override
  Widget build(BuildContext context) => PageView.builder(
        itemCount: pages,
        itemBuilder: (_, i) => ColoredBox(
          color: C.paper,
          child: SingleChildScrollView(child: WordsPage(page: i)),
        ),
      );
}
