import 'package:flutter/material.dart';

import '../data/calendar_math.dart';
import '../data/content.dart';
import '../data/holidays.dart';
import '../layout/layout.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/holiday_widgets.dart';

/// WEEK VIEW: swipe between the 57 week pages (Dec 2026 – Dec 2027).
class WeekView extends StatelessWidget {
  const WeekView({super.key});

  @override
  Widget build(BuildContext context) => PagedView(
        count: weekCount,
        indexOf: weekIndex,
        onPage: (app, i) {
          final monday = weekMonday(i);
          // keep same weekday if possible, never leave the planner span
          var d = DateTime(monday.year, monday.month, monday.day + (app.date.weekday - 1));
          if (!inPlannerSpan(d)) d = d.isBefore(plannerStart) ? plannerStart : plannerEnd;
          app.setDate(d);
        },
        builder: (i) => WeekPage(index: i),
      );
}

/// The date whose word this page shows.
///
/// The selected day when it falls in [index]'s week — words change mid-week,
/// so the selection decides. Otherwise the week's Monday. Either way the
/// result is clamped into **coverage**, not the planner span: the December
/// 2026 weeks predate the word schedule and show the launch word Market
/// (never "Coming soon", whichever day is selected), and week 1 spans
/// 28 Dec 2026 – 3 Jan 2027, whose 2026 days must show Market, not
/// January's Sugar.
/// Self-heals even when a page change was dropped — the word always follows
/// the page on screen.
DateTime weekWordDate(int index, DateTime selected) {
  final monday = weekMonday(index);
  final sunday = DateTime(monday.year, monday.month, monday.day + 6);
  final d = (!selected.isBefore(monday) && !selected.isAfter(sunday)) ? selected : monday;
  return inCoverage(d) ? d : (d.isBefore(coverageStart) ? coverageStart : coverageEnd);
}

class WeekPage extends StatelessWidget {
  const WeekPage({super.key, required this.index});
  final int index; // 0..56

  @override
  Widget build(BuildContext context) {
    final monday = weekMonday(index);
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    // Clip the header range to the planner span
    final first = monday.isBefore(plannerStart) ? plannerStart : monday;
    final last = sunday.isAfter(plannerEnd) ? plannerEnd : sunday;
    final key = dateKey(monday);
    final n = weekNumber(index);

    String one(DateTime d) =>
        '${d.day} ${monthsEn[d.month - 1].substring(0, 3).toUpperCase()}';
    String rangeEn(DateTime a, DateTime b) => a.year == b.year
        ? '${one(a)} - ${one(b)} ${a.year}'
        : '${one(a)} ${a.year} - ${one(b)} ${b.year}';
    String rangeAr(DateTime a, DateTime b) {
      String oneAr(DateTime d) => '${toArabicDigits(d.day)} ${monthsAr[d.month - 1]}';
      return a.year == b.year
          ? '${oneAr(a)} - ${oneAr(b)} ${toArabicDigits(a.year)}'
          : '${oneAr(a)} ${toArabicDigits(a.year)} - ${oneAr(b)} ${toArabicDigits(b.year)}';
    }

    return PlannerPage(
      activeMonthIndex: monthPageIndexOf(first),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          titleEn: 'Week $n',
          subEn: rangeEn(first, last),
          titleAr: 'الأسبوع ${toArabicDigits(n)}',
          subAr: rangeAr(first, last),
          titleSize: 36,
        ),
        const SizedBox(height: 14),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _Priorities(weekKey: key)),
            const SizedBox(width: 12),
            Expanded(child: WordCard(date: weekWordDate(index, AppScope.of(context).date), compact: true)),
          ]),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < 7; i++)
          _DayRow(date: DateTime(monday.year, monday.month, monday.day + i), index: i),
        const SizedBox(height: 12),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: C.input,
              border: Border.all(color: C.line, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            // LayoutBuilder is safe for WIDTH here; only its height is
            // unbounded inside the scroll view (see L docs).
            child: LayoutBuilder(builder: (context, c) {
              final l = L.of(context);
              final dot = l.habitDotSize(c.maxWidth * .55);
              final label = Text('ONE ARABIC WORD A DAY',
                  style: T.sans(11, color: C.gold, w: FontWeight.w700, spacing: 1.5));
              final dots = [
                for (var i = 0; i < 7; i++)
                  Padding(
                    padding: EdgeInsets.only(left: l.gapS),
                    child: HabitDot(
                      storeKey: habitKey(DateTime(monday.year, monday.month, monday.day + i)),
                      label: 'MTWTFSS'[i],
                      size: dot,
                    ),
                  ),
              ];
              // Below 420pt of content the label wraps to three lines beside
              // the dots — stack them instead.
              return l.compactHabitStrip
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [label, SizedBox(height: l.gapS), Row(children: dots)])
                  : Row(children: [Expanded(child: label), ...dots]);
            }),
          ),
        ),
        const SizedBox(height: 6),
        Text('Tap a day name to open that day. Tap a box to type in it.',
            style: T.sans(10, color: C.navy.withValues(alpha: .6))),
      ]),
    );
  }
}

class _Priorities extends StatelessWidget {
  const _Priorities({required this.weekKey});
  final String weekKey;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: C.input.withValues(alpha: .35),
        border: Border.all(color: C.line, width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('PRIORITIES', style: T.sans(10, color: C.gold, w: FontWeight.w700, spacing: 2)),
        const SizedBox(height: 6),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: store.flag('prio:$weekKey:$i'),
                  onChanged: (v) => store.setFlag('prio:$weekKey:$i', v ?? false),
                  side: const BorderSide(color: C.gold, width: 1.5),
                  activeColor: C.gold,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: EditableBox(storeKey: 'wk:$weekKey:p$i', style: T.sans(11))),
            ]),
          ),
      ]),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.date, required this.index});
  final DateTime date;
  final int index;

  @override
  Widget build(BuildContext context) {
    final active = inPlannerSpan(date);
    final weekend = index >= 5;
    final hol = active ? holidaysOn(date) : const <Holiday>[];
    final evs = active ? eventsOn(date) : const <PlannerEvent>[];
    final col = !active
        ? C.navy.withValues(alpha: .3)
        : (hol.isNotEmpty ? C.holiday : (weekend ? C.gold : C.navy));
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        padding: const EdgeInsets.symmetric(vertical: 6),
        // Min-height, not a fixed 84: a day carrying holidays and events used
        // to RenderFlex-overflow the row. IntrinsicHeight lets the row grow
        // with its content and with the system text scale.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 84),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: active ? () => AppScope.of(context).openDay(date) : null,
                child: SizedBox(
                  width: 62,
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(daysEn[index][0] + daysEn[index].substring(1).toLowerCase(),
                            style: T.sans(14, color: col, w: FontWeight.w700)),
                        Text('${date.day} ${monthsEn[date.month - 1].substring(0, 3)}',
                            style: T.sans(10.5, color: C.navy.withValues(alpha: .6))),
                      ]),
                ),
              ),
              Expanded(
                child: active
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final h in hol) DayMark(text: h.en, color: C.holiday, size: 10),
                        for (final e in evs) DayMark(text: e.en, color: C.gold, size: 10),
                        EditableBox(
                          storeKey: 'day:${dateKey(date)}',
                          minLines: 2,
                          maxLines: 4,
                          style: T.sans(11),
                        ),
                      ])
                    : Container(color: const Color(0xFFB5ADA0).withValues(alpha: .5)),
              ),
              SizedBox(
                width: 70,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(daysAr[index],
                          textDirection: TextDirection.rtl,
                          style: T.ar(14, color: col, w: FontWeight.w700)),
                      Text(toArabicDigits(date.day),
                          textDirection: TextDirection.rtl,
                          style: T.ar(11, color: C.navy.withValues(alpha: .6))),
                    ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
