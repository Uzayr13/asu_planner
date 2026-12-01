import 'package:flutter/material.dart';

import '../data/calendar_math.dart';
import '../data/content.dart';
import '../data/holidays.dart';
import '../layout/layout.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/holiday_widgets.dart';
import '../widgets/month_words_band.dart';

/// MONTH VIEW: swipe between the 12 months.
class MonthView extends StatelessWidget {
  const MonthView({super.key});

  @override
  Widget build(BuildContext context) => PagedView(
        // 13 pages: December 2026 (the launch month) plus January..December
        // 2027. Without it the launch month of Dec 2026 is unreachable.
        count: 13,
        indexOf: monthPageIndexOf,
        onPage: (app, i) {
          final first = monthPageDate(i);
          app.setDate(DateTime(first.year, first.month,
              app.date.day.clamp(1, daysInMonth(first.year, first.month))));
        },
        builder: (i) => MonthPage(date: monthPageDate(i)),
      );
}

class MonthPage extends StatefulWidget {
  const MonthPage({super.key, required this.date});

  /// First day of the month this page shows — 1 Dec 2026 through 1 Dec 2027.
  final DateTime date;

  @override
  State<MonthPage> createState() => _MonthPageState();
}

class _MonthPageState extends State<MonthPage> {
  /// The words band sits above the grid and is not part of the base chrome
  /// estimate in `layout.dart`, so its height is measured and fed in. Anything
  /// added above the grid later must do the same — hand-tuning the constants
  /// is exactly how the grid ends up overflowing.
  final _bandKey = GlobalKey();
  double _bandHeight = 0;

  void _measureBand() {
    if (!mounted) return;
    final box = _bandKey.currentContext?.findRenderObject() as RenderBox?;
    final h = box?.size.height ?? 0;
    if (h > 0 && h != _bandHeight) {
      setState(() => _bandHeight = h);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Re-measure every build, not once: collapsing the band changes its height
    // and the grid has to give that space back.
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBand());
    final l = L.of(context);
    final month = widget.date.month;
    final year = widget.date.year;
    final blanks = leadingBlanks(year, month);
    final total = daysInMonth(year, month);
    final rows = ((blanks + total) / 7).ceil();
    // Row height comes from MediaQuery via L, not from a LayoutBuilder: this
    // page sits inside a SingleChildScrollView where LayoutBuilder reports
    // unbounded height. Deriving from that would produce infinity.
    final rowH = l.monthRowHeight(rows, extraChrome: _bandHeight);
    // Short rows cannot show a 3-6 line note field without overflowing the
    // cell, so scale the note field down with the cell.
    final noteMax = rowH >= 90 ? 6 : (rowH >= 70 ? 3 : 1);

    return PlannerPage(
      activeMonthIndex: monthPageIndexOf(widget.date),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          titleEn: monthsEn[month - 1],
          subEn: '$year',
          titleAr: monthsAr[month - 1],
          subAr: toArabicDigits(year),
        ),
        // Clear the header's dotted rule — without this the words band sat
        // flush against it.
        SizedBox(height: l.gapM),
        // Both words of the month, at the top, side by side. Measured so the
        // grid can give back exactly the height it takes.
        KeyedSubtree(key: _bandKey, child: MonthWordsBand(month: month, year: year)),
        SizedBox(height: l.gapL),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            decoration: BoxDecoration(border: Border.all(color: C.line)),
            child: Column(children: [
              Container(
                color: C.navy,
                padding: EdgeInsets.symmetric(vertical: l.gapS),
                child: Row(children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(children: [
                        Text(daysEn[i],
                            style: T.sans(11, color: Colors.white, w: FontWeight.w700, spacing: 1)),
                        Text(daysAr[i],
                            textDirection: TextDirection.rtl,
                            style: T.ar(10, color: Colors.white60)),
                      ]),
                    ),
                ]),
              ),
              for (var r = 0; r < rows; r++)
                // Tight height rather than IntrinsicHeight: rows then share the
                // viewport evenly and the whole month fits when it can.
                SizedBox(
                  height: rowH,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var c = 0; c < 7; c++)
                      _cell(context, r * 7 + c - blanks + 1, total, c, noteMax),
                  ]),
                ),
            ]),
          ),
        ),
        SizedBox(height: l.gapXs),
        Text('Tap a date number to open that day. Tap a box to type in it.',
            style: T.sans(10, color: C.navy.withValues(alpha: .6))),
        SizedBox(height: l.gapM),
        HolidayList(month: month, year: widget.date.year),
        SizedBox(height: l.gapM),
      ]),
    );
  }

  Widget _cell(BuildContext context, int day, int total, int col, int noteMax) {
    final inMonth = day >= 1 && day <= total;
    final weekend = col >= 5;
    final date = DateTime(widget.date.year, widget.date.month, day);
    final isToday = date == AppScope.of(context).today;
    final hol = inMonth ? holidaysOn(date) : const <Holiday>[];
    final evs = inMonth ? eventsOn(date) : const <PlannerEvent>[];
    final isHol = hol.isNotEmpty;
    final isEv = evs.isNotEmpty;
    final tint = isHol ? C.holiday : (isEv ? C.gold : null);
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: inMonth ? tint?.withValues(alpha: .12) : const Color(0xFFB5ADA0),
          border: Border.all(color: C.line, width: .5),
        ),
        padding: const EdgeInsets.all(5),
        child: inMonth
            // LayoutBuilder sits outside the clip, so it sees the cell's real
            // bounds (the row height is fixed so the whole month fits) and
            // uses them to gate the label and bound the note — the note
            // therefore always lands inside the clip and takes taps, where
            // before a holiday's name pushed it out of view entirely.
            // ClipRect + OverflowBox stay as the backstop: a filled
            // multi-line note at large text scale must clip, not assert.
            ? LayoutBuilder(builder: (context, c) {
                // Labels beside the number need ~56pt of interior to be
                // legible; at phone widths (≈30pt) they ellipsize to
                // nothing, so the tint plus a marker dot carries the signal
                // and the names live in the list under the month and the
                // week rows, where there is room for them.
                final wide = c.maxWidth >= 56;
                const numberH = 24.0;
                const gap = 3.0;
                final noteH =
                    (c.maxHeight - numberH - gap).clamp(14.0, double.infinity);
                return ClipRect(
                  child: OverflowBox(
                    minWidth: 0,
                    maxWidth: c.maxWidth,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    alignment: Alignment.topLeft,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        GestureDetector(
                          onTap: () => AppScope.of(context).openDay(date),
                          child: Container(
                            key: isToday ? const ValueKey('today-chip') : null,
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            // Today wears a navy ring — the only palette
                            // colour never used as a fill in the grid, so it
                            // reads over the event gold fill and the holiday
                            // red digit alike. Fixed 24x24 box: no overflow
                            // at any text scale.
                            decoration: isToday
                                ? BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isEv ? C.gold : null,
                                    border: Border.all(color: C.navy, width: 1.5),
                                  )
                                : isEv
                                    ? const BoxDecoration(
                                        color: C.gold, shape: BoxShape.circle)
                                    : null,
                            // The digit scales down inside the fixed box —
                            // T.sans(14) overflows 24pt at accessibility
                            // text scales.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('$day',
                                  style: T.sans(14,
                                      color: isEv
                                          ? Colors.white
                                          : (isHol ? C.holiday : (weekend ? C.gold : C.navy)),
                                      w: FontWeight.w700)),
                            ),
                          ),
                        ),
                        if (isHol || isEv) ...[
                          const SizedBox(width: 2),
                          Expanded(
                            child: wide ? _marks(hol, evs) : _markerDot(tint!),
                          ),
                        ],
                      ]),
                      const SizedBox(height: gap),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: noteH),
                        child: EditableBox(
                          storeKey: 'day:${dateKey(date)}',
                          minLines: 1,
                          maxLines: noteMax,
                          style: T.sans(10),
                          padding: const EdgeInsets.all(2),
                        ),
                      ),
                    ]),
                  ),
                );
              })
            : null,
      ),
    );
  }

  /// Holiday/event names beside the day number, capped at two ellipsized
  /// lines so several marks can never push the note below the clip.
  Widget _marks(List<Holiday> hol, List<PlannerEvent> evs) {
    final parts = <(String, Color)>[
      for (final h in hol) (h.en, C.holiday),
      for (final e in evs) (e.en, C.gold),
    ];
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const TextSpan(text: ' · '),
          TextSpan(text: parts[i].$1, style: TextStyle(color: parts[i].$2)),
        ],
      ]),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: T.sans(8.5, color: C.navy),
    );
  }

  /// Where names do not fit: a small dot beside the number keeps the cell's
  /// red/gold signal without pretending the text is readable at 30pt wide.
  Widget _markerDot(Color color) => Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      );
}
