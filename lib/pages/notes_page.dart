import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

/// Ruled free-writing pages — four of them ([NotesView] swipes between);
/// each line is its own saved field, keyed `note:<page>:<line>` 1-based.
class NotesPage extends StatelessWidget {
  const NotesPage({super.key, required this.index});
  final int index; // 1-based

  static const lines = 20;

  @override
  Widget build(BuildContext context) {
    return PlannerPage(
      activeMonthIndex: null,
      tabsOpenMonthView: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          titleEn: 'Notes',
          subEn: 'PAGE $index',
          titleAr: 'ملاحظات',
          subAr:
              '$index'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join(),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < lines; i++)
          // Min-height, not a fixed 40: ruled lines grow with system text scale.
          Container(
            constraints: const BoxConstraints(minHeight: 40),
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: C.line, width: .8))),
            child: EditableBox(
              storeKey: 'note:$index:$i',
              style: T.sans(14),
              padding: const EdgeInsets.only(top: 10),
            ),
          ),
      ]),
    );
  }
}

/// NOTES VIEW: swipe between the note pages.
class NotesView extends StatelessWidget {
  const NotesView({super.key});

  static const pages = 4;

  @override
  Widget build(BuildContext context) => PageView.builder(
        itemCount: pages,
        itemBuilder: (_, i) => ColoredBox(
          color: C.paper,
          child: ScrollMore(
            child: SingleChildScrollView(child: NotesPage(index: i + 1)),
          ),
        ),
      );
}
