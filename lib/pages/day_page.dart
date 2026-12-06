import 'package:flutter/material.dart';

import '../data/calendar_math.dart';
import '../data/content.dart';
import '../data/holidays.dart';
import '../theme.dart';
import '../widgets/arabic_keyboard.dart';
import '../widgets/common.dart';

/// DAY VIEW: swipe between the 396 days of Dec 2026 – Dec 2027.
///
/// Owns the in-app [ArabicKeyboard] for the "one Arabic word today" box —
/// tapping the box opens the panel in its own row below the page (the Words
/// view's pattern), so no field can hide under the keys and the system
/// keyboard never appears there.
class DayView extends StatefulWidget {
  const DayView({super.key});

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  String? _activeKey;
  String _draft = '';

  /// In-flight text per key. Store writes are async; retapping the box before
  /// a write lands must not resurrect the stale value.
  final _drafts = <String, String>{};

  /// Writes are chained so rapid keystrokes can never land out of order.
  Future<void> _writes = Future.value();

  void _close() {
    if (_activeKey == null) return;
    setState(() {
      _activeKey = null;
      _draft = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    // read, not of: this view only writes to the store (its panel's own
    // setState drives the display) — listening would rebuild the whole page
    // on every keystroke anywhere.
    final store = StoreScope.read(context);
    return Column(children: [
      Expanded(
        child: Listener(
          // Any pointer on the page closes the panel — taps on the word box
          // reopen it via their own handler. The panel is a sibling below, so
          // its keys are exempt.
          onPointerDown: (_) => _close(),
          child: PagedView(
            count: dayCount,
            indexOf: dayIndex,
            onPage: (app, i) {
              _close();
              app.setDate(dayAt(i));
            },
            builder: (i) => DayPage(
              date: dayAt(i),
              activeKey: _activeKey,
              activeText: _draft,
              onWordTap: (key, text, cellContext) {
                setState(() {
                  _activeKey = key;
                  _draft = _drafts[key] ?? text;
                });
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (cellContext.mounted) {
                    Scrollable.ensureVisible(cellContext);
                  }
                });
              },
            ),
          ),
        ),
      ),
      // The panel takes its own row, not an overlay: the box can never hide
      // under the keys, and the page simply scrolls in what remains.
      if (_activeKey != null)
        ArabicKeyboard(
          value: _draft,
          onChanged: (v) {
            final key = _activeKey!;
            _drafts[key] = v;
            setState(() => _draft = v);
            // Trailing refresh: setText no longer notifies, so once the write
            // lands a rebuild must re-read the cell — closing the panel with a
            // write in flight would otherwise leave the cell showing the stale
            // store value with nothing to correct it.
            _writes = _writes.then((_) => store.setText(key, v)).whenComplete(() {
              if (mounted) setState(() {});
            });
          },
          onDone: _close,
        ),
    ]);
  }
}

class DayPage extends StatelessWidget {
  const DayPage({
    super.key,
    required this.date,
    this.onWordTap,
    this.activeKey,
    this.activeText,
  });
  final DateTime date;

  /// Tap handler for the word box: receives the store key, the current text
  /// and the box's context (for scrolling it into view). Null makes the box
  /// read-only, which is how the page behaves standalone.
  final void Function(String key, String text, BuildContext context)? onWordTap;

  /// The box being typed into via [ArabicKeyboard], and its in-flight text.
  final String? activeKey;
  final String? activeText;

  static const firstHour = 6;
  static const lastHour = 21;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final k = dateKey(date);
    final di = date.weekday - 1;
    final weekend = di >= 5;
    final hol = holidaysOn(date);
    final evs = eventsOn(date);

    Widget label(String en, String ar) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(children: [
              Expanded(
                child: Text(en, style: T.sans(11, color: C.gold, w: FontWeight.w700, spacing: 2)),
              ),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(ar,
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.ar(13, color: C.gold)),
                ),
              ),
            ]),
          ),
        );

    return PlannerPage(
      activeMonthIndex: monthPageIndexOf(date),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          titleEn: daysFullEn[di],
          subEn: '${date.day} ${monthsEn[date.month - 1].toUpperCase()} ${date.year}',
          titleAr: daysAr[di],
          subAr: '${toArabicDigits(date.day)} ${monthsAr[date.month - 1]} ${toArabicDigits(date.year)}',
          titleSize: 36,
        ),
        if (hol.isNotEmpty || evs.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (final h in hol)
            _Chip(
                en: h.provisional ? '${h.en} *' : h.en,
                ar: h.ar,
                color: C.holiday,
                label: 'PUBLIC HOLIDAY · عطلة رسمية'),
          for (final e in evs) _Chip(en: e.en, ar: e.ar, color: C.gold, label: 'EVENT'),
          if (hol.any((h) => h.provisional))
            Text('* Date provisional until confirmed by the Government.',
                style: T.sans(9.5, color: C.navy.withValues(alpha: .55))),
        ],
        label('PRIORITIES', 'الأولويات'),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: C.input.withValues(alpha: .35),
              border: Border.all(color: C.line, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: store.flag('dvf:$k:$i'),
                        onChanged: (v) => store.setFlag('dvf:$k:$i', v ?? false),
                        side: const BorderSide(color: C.gold, width: 1.5),
                        activeColor: C.gold,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: EditableBox(storeKey: 'dv:$k:p$i', style: T.sans(12))),
                  ]),
                ),
            ]),
          ),
        ),
        label('SCHEDULE', 'الجدول'),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(children: [
            for (var h = firstHour; h <= lastHour; h++)
              // Min-height, not a fixed 46: rows must grow with system text
              // scale instead of clipping the note field.
              Container(
                constraints: const BoxConstraints(minHeight: 46),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line, width: .8))),
                // crossAxisAlignment.start, not stretch: the container only
                // floors the height (minHeight), so stretching children to it
                // is unbounded and overflows.
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: 54,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${h.toString().padLeft(2, '0')}:00',
                          style: T.sans(11, color: weekend ? C.gold : C.navy, w: FontWeight.w700)),
                    ),
                  ),
                  Expanded(
                    child: EditableBox(
                      storeKey: 'dv:$k:h$h',
                      style: T.sans(12),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        label('NOTES', 'ملاحظات'),
        // Same key as the month-view cell and the week-view row, so all stay in sync.
        EditableBox(
          storeKey: 'day:$k',
          minLines: 5,
          maxLines: 10,
          style: T.sans(13),
          padding: const EdgeInsets.all(10),
        ),
        label('ONE ARABIC WORD TODAY', 'كلمة عربية اليوم'),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: C.input.withValues(alpha: .35),
              border: Border.all(color: C.line, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Expanded(child: _wordCell(context)),
              const SizedBox(width: 12),
              // A real tick icon: no bundled font has '✓' and the canvas
              // renders the missing glyph as a little box.
              HabitDot(storeKey: habitKey(date), icon: Icons.check, size: 34),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        WordCard(date: date, compact: true),
      ]),
    );
  }

  /// The word box: a tap target for the in-app [ArabicKeyboard], never a
  /// TextField — the system keyboard must never appear there. Same store key
  /// as before (`dv:<date>:word`), so anything typed earlier keeps its text.
  Widget _wordCell(BuildContext context) {
    final key = 'dv:${dateKey(date)}:word';
    final store = StoreScope.of(context);
    final text = activeKey == key ? activeText! : store.text(key);
    // Builder gives the box its own context: the panel's ensureVisible must
    // scroll the box into view, not the whole page (the page context would
    // align the page top and leave the box under the panel).
    return Builder(
      builder: (cellContext) => InkWell(
        key: ValueKey(key),
        onTap: onWordTap == null ? null : () => onWordTap!(key, store.text(key), cellContext),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.all(8),
          alignment: Alignment.centerRight,
          child: Text(text,
              textDirection: TextDirection.rtl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.ar(18)),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.en, required this.ar, required this.color, required this.label});
  final String en, ar, label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          border: Border.all(color: color, width: 1.2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.sans(8.5, color: color, w: FontWeight.w700, spacing: 1.5)),
                Text(en,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(13, w: FontWeight.w700)),
              ]),
            ),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(ar,
                    textDirection: TextDirection.rtl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.ar(14, color: color)),
              ),
            ),
          ]),
        ),
      );
}
