import 'package:flutter/material.dart';

import '../audio/word_audio.dart';
import '../data/calendar_math.dart';
import '../data/content.dart';
import '../layout/layout.dart';
import '../store.dart';
import '../theme.dart';

enum ViewMode { year, month, week, day, notes, words }

/// App-wide navigation state: which view is showing and which date is selected.
///
/// The app opens on [today] (one-time; tests inject the clock via [now]) and
/// tab switches keep whatever date the user browsed to — `show()` never moves
/// the date.
class AppState extends ChangeNotifier {
  AppState({DateTime? now}) {
    final n = now ?? DateTime.now();
    // Open on today wherever the planner can show it — the December 2026
    // month page reaches back to 1 Dec 2026 and the calendar runs to the end
    // of 2027. Outside that span, land on the nearest edge.
    today = DateTime(n.year, n.month, n.day);
    date = inPlannerSpan(today)
        ? today
        : (today.isBefore(plannerStart) ? plannerStart : plannerEnd);
  }

  ViewMode view = ViewMode.month;

  /// The (normalized) day the app was opened — what the month view highlights.
  late final DateTime today;
  late DateTime date;

  void show(ViewMode v) {
    view = v;
    notifyListeners();
  }

  void setDate(DateTime d) {
    if (d == date) return;
    date = d;
    notifyListeners();
  }

  void openDay(DateTime d) {
    date = d;
    view = ViewMode.day;
    notifyListeners();
  }

  /// Month tab tapped. Keeps the current view unless [switchToMonthView].
  /// [m] is a month *page index*: 0 = December 2026, 1..12 = January..December
  /// 2027. See `monthPageIndexOf` in calendar_math.dart.
  void openMonth(int m, {bool switchToMonthView = false}) {
    final target = monthPageDate(m);
    if (date.year != target.year || date.month != target.month) {
      date = target;
    }
    if (switchToMonthView) view = ViewMode.month;
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState app, required super.child})
      : super(notifier: app);
  static AppState of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
      : super(notifier: store);
  static Store of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Like [of], but does **not** register a dependency. For call sites that
  /// only write to the store (or read it once) — registering those would make
  /// every keystroke rebuild their whole subtree.
  static Store read(BuildContext c) =>
      c.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

/// Subtle "there is more below" affordance for a vertically scrollable child.
///
/// A soft paper fade with a small gold chevron sits over the bottom edge of
/// the viewport while content extends past it — deliberately quiet: nothing
/// that covers the text, and the hint is gone the moment the scroll reaches
/// the bottom (and never shown at all when the content fits, so short pages
/// look untouched). Wrap the scrollable itself — usually a
/// `SingleChildScrollView`.
class ScrollMore extends StatefulWidget {
  const ScrollMore({super.key, required this.child});
  final Widget child;

  @override
  State<ScrollMore> createState() => _ScrollMoreState();
}

class _ScrollMoreState extends State<ScrollMore> {
  bool _more = false;

  // Both notification kinds matter: ScrollMetricsNotification fires on the
  // first layout (so the hint shows without the user having to scroll first),
  // ScrollNotification on every scroll movement.
  void _sync(ScrollMetrics metrics) {
    final more = metrics.extentAfter > 24;
    if (more != _more && mounted) setState(() => _more = more);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<Notification>(
      onNotification: (n) {
        if (n is ScrollMetricsNotification) _sync(n.metrics);
        if (n is ScrollNotification) _sync(n.metrics);
        return false;
      },
      child: Stack(children: [
        widget.child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            // The fade keeps hint and content from meeting at a hard edge;
            // it is invisible whenever the hint is not wanted.
            child: AnimatedOpacity(
              key: const ValueKey('scroll-hint'),
              opacity: _more ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: const _ScrollHint(),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ScrollHint extends StatelessWidget {
  const _ScrollHint();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 26,
        child: Stack(children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00E8E4D6), C.paper],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: Icon(Icons.keyboard_arrow_down,
                  size: 20, color: C.gold.withValues(alpha: .55)),
            ),
          ),
        ]),
      );
}

/// One planner page: month tabs on top, content, footer.
class PlannerPage extends StatelessWidget {
  const PlannerPage({
    super.key,
    required this.child,
    this.activeMonthIndex,
    this.tabsOpenMonthView = false,
  });
  final Widget child;

  /// Month *page index* to highlight in the tabs — 0 = December 2026,
  /// 1..12 = January..December 2027, or null when no tab applies.
  final int? activeMonthIndex;
  final bool tabsOpenMonthView;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: C.paper,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MonthTabs(active: activeMonthIndex, openMonthView: tabsOpenMonthView),
        const SizedBox(height: 20),
        child,
        const SizedBox(height: 16),
        const PageFooter(),
      ]),
    );
  }
}

class MonthTabs extends StatelessWidget {
  const MonthTabs({super.key, this.active, this.openMonthView = false});

  /// Month *page index* to highlight — 0 = December 2026, 1..12 = January..December
  /// 2027. See `monthPageIndexOf` in calendar_math.dart.
  final int? active;
  final bool openMonthView;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final l = L.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        for (var m = 0; m <= 12; m++)
          Expanded(
            child: GestureDetector(
              onTap: () => app.openMonth(m, switchToMonthView: openMonthView),
              child: Container(
                constraints: const BoxConstraints(minHeight: 30),
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                padding: EdgeInsets.symmetric(vertical: l.gapXs),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active == m ? C.navy : C.tab,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(8)),
                ),
                // Thirteen chips share one row: at 320pt or large text scale
                // the label would clip, so shrink it to the chip instead.
                // Index 0 is December 2026 — the launch month — which shares
                // its label with December 2027. The section header shows the
                // year, so there is no ambiguity about which one is showing.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    m == 0
                        ? 'DEC'
                        : monthsEn[m - 1].substring(0, 3).toUpperCase(),
                    style: T.sans(8.5,
                        color: active == m
                            ? Colors.white
                            : C.navy.withValues(alpha: .65),
                        w: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class PageFooter extends StatelessWidget {
  const PageFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.only(top: 10),
        decoration:
            const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
        child: Row(children: [
          Expanded(
            child: Text('Swipe to turn the page',
                style: T.sans(10.5, color: C.gold, w: FontWeight.w700)),
          ),
          // Align is load-bearing. Making this Flexible stopped the text
          // overflowing the row, but it also turned it into a flex child that
          // sits at the LEFT of its share — it used to be pushed flush right by
          // the Expanded beside it. Align puts it back on the right edge.
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('اتحاد متحدثي اللغة العربية - موريشيوس',
                  textDirection: TextDirection.rtl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.ar(11, color: C.navy.withValues(alpha: .75))),
            ),
          ),
        ]),
      ),
    );
  }
}

/// English title (left) + Arabic title (right) + dotted gold rule.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.titleEn,
    required this.subEn,
    required this.titleAr,
    this.subAr,
    this.titleSize = 40,
  });
  final String titleEn, subEn, titleAr;
  final String? subAr;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    // On short viewports (phone landscape) a 40pt title eats most of the
    // visible height — shrink it there rather than crowding out the content.
    final size = L.of(context).titleSizeFor(titleSize);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // FittedBox: at 1.5x+ text scale a long weekday ("Wednesday")
              // at 36pt is wider than the column and overflowed it. Scale the
              // title to fit rather than clip it.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(titleEn, style: T.serif(size)),
              ),
              // Scale rather than ellipsise: at 320pt the wide tracking turned
              // "I LEARNED IN 2027" into "I LEARNED IN 20...".
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(subEn,
                    style: T.sans(12,
                        color: C.gold, w: FontWeight.w700, spacing: 3)),
              ),
            ]),
          ),
          // Align puts the Arabic block back on the right edge; without it the
          // Flexible column sits left of its share and floats in the middle.
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(titleAr,
                          textDirection: TextDirection.rtl,
                          style: T.arDisplay(size * .95)),
                    ),
                    if (subAr != null) ...[
                      // Arabic glyphs fill their line boxes edge to edge, so the
                      // date line hugged the title with no visible air. Explicit
                      // space matches the breathing room the English column gets
                      // from its fonts' internal leading.
                      const SizedBox(height: 6),
                      Text(subAr!,
                          textDirection: TextDirection.rtl,
                          style: T.ar(12, color: C.gold)),
                    ],
                  ]),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        const DottedRule(),
      ]),
    );
  }
}

class DottedRule extends StatelessWidget {
  const DottedRule({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final n = (c.maxWidth / 10).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
              n,
              (_) => Container(
                  width: 5,
                  height: 5,
                  color: C.goldBright.withValues(alpha: .85))),
        );
      });
}

/// Tap-to-type field that autosaves to the Store on every change.
class EditableBox extends StatefulWidget {
  const EditableBox({
    super.key,
    required this.storeKey,
    this.minLines = 1,
    this.maxLines,
    this.style,
    this.textDirection,
    this.padding = const EdgeInsets.all(4),
    this.filled = true,
    this.enabled = true,
  });
  final String storeKey;
  final int minLines;
  final int? maxLines;
  final TextStyle? style;
  final TextDirection? textDirection;
  final EdgeInsets padding;
  final bool filled;
  final bool enabled;

  @override
  State<EditableBox> createState() => _EditableBoxState();
}

class _EditableBoxState extends State<EditableBox> {
  late final TextEditingController _c;
  bool _init = false;

  /// Writes are chained so rapid keystrokes can never reach storage out of
  /// order. The last value that **reached** storage from this field decides
  /// what is external: a store value equal to it is one of ours (the write is
  /// still in flight, or it failed and left the store behind) and must never
  /// roll the controller back — anything else is an import or restore and wins.
  Future<void> _writes = Future.value();
  String _lastSaved = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final text = StoreScope.of(context).text(widget.storeKey);
    if (!_init) {
      _c = TextEditingController(text: text);
      _lastSaved = text;
      _init = true;
    } else if (_c.text != text && text != _lastSaved) {
      // Something other than this field moved the store past what this field
      // last wrote — a backup import or a snapshot restore. Without this the
      // controller keeps showing the pre-import text forever.
      _c.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Container(
      color: widget.filled && widget.enabled ? C.input : null,
      padding: widget.padding,
      child: TextField(
        controller: _c,
        enabled: widget.enabled,
        minLines: widget.minLines,
        maxLines: widget.maxLines,
        textDirection: widget.textDirection,
        style: widget.style ?? T.sans(12),
        decoration: const InputDecoration(
            isDense: true,
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero),
        onChanged: (v) {
          _writes = _writes.then((_) async {
            if (await store.setText(widget.storeKey, v)) _lastSaved = v;
          });
        },
      ),
    );
  }
}

/// Navy rounded vocabulary card, showing whichever word covers [date].
///
/// Resolves the word itself through `wordAt` / `wordIndexAt` so no call site
/// has to reason about the schedule. `compact` selects the smaller variant.
class WordCard extends StatelessWidget {
  const WordCard({super.key, required this.date, this.compact = false});
  final DateTime date;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final w = wordAt(date);
    final index = wordIndexAt(date);
    final pad = compact ? 14.0 : 24.0;
    return Container(
      padding: EdgeInsets.all(pad),
      decoration:
          BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(16)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(children: [
          // 3:2 rather than equal halves — the label column was starving and
          // the label wrapped to three cramped lines in the compact variant on
          // the Week view.
          Expanded(
            flex: 3,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // The range, not "word of the month": two words share every month
              // from 2027, so the range is what tells you which one is showing.
              Text(w?.rangeLabel ?? 'ARABIC WORD · الكلمة العربية',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.sans(compact ? 9 : 10,
                      color: C.goldBright,
                      w: FontWeight.w700,
                      spacing: compact ? 1 : 2)),
              const SizedBox(height: 6),
              if (w == null)
                Text('Coming soon',
                    style: T.serif(compact ? 14 : 22, color: Colors.white54))
              else ...[
                Text(w.en,
                    style: T.serif(compact ? 14 : 30, color: Colors.white)),
                Text(w.translit,
                    style: T.sans(compact ? 10 : 12, color: Colors.white60)),
                if (!compact) ...[
                  const SizedBox(height: 6),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: 'French: ',
                        style: T.sans(12, color: Colors.white70)),
                    TextSpan(
                        text: w.fr,
                        style: T.sans(12,
                            color: Colors.white, w: FontWeight.w700)),
                  ])),
                  const SizedBox(height: 6),
                  Text(w.noteEn, style: T.sans(11, color: Colors.white54)),
                ],
                SizedBox(height: compact ? 8 : 14),
                HearButton(index: index, compact: compact),
              ],
            ]),
          ),
          if (w != null)
            // Flexible + FittedBox stops the wide Arabic glyph overflowing the
            // row at narrow widths. Align keeps it on the right edge of the
            // card — without it the glyph floats mid-card with empty space
            // beside it, because Flexible made it a flex child sitting at the
            // left of its share.
            Flexible(
              flex: 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(left: 8, right: compact ? 2 : 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(w.ar,
                        textDirection: TextDirection.rtl,
                        style: T.arDisplay(compact ? 34 : 64,
                            color: C.goldBright)),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// "Hear now" pill. Plays assets/audio/words/<NN>.mp3 for a schedule slot;
/// shows a friendly message while the recording hasn't been added yet.
class HearButton extends StatelessWidget {
  const HearButton({super.key, required this.index, this.compact = false});

  /// 1-based position in the word schedule, or null outside it.
  final int? index;
  final bool compact;

  Future<void> _tap(BuildContext context) async {
    final i = index;
    if (i == null) return;
    final ok = await WordAudio.toggle(i);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Recording coming soon · التسجيل قريباً'),
          duration: Duration(seconds: 2),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int?>(
      valueListenable: WordAudio.playing,
      builder: (_, p, __) {
        final on = index != null && p == index;
        return GestureDetector(
          onTap: () => _tap(context),
          child: Container(
            padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 14, vertical: compact ? 5 : 8),
            decoration: BoxDecoration(
              color: on ? C.goldBright : Colors.transparent,
              border: Border.all(color: C.goldBright, width: 1.3),
              borderRadius: BorderRadius.circular(30),
            ),
            // FittedBox: the pill has a natural width from icon + two labels
            // and used to overflow its column on narrow cards. Shrink it to
            // fit rather than push past the edge.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(on ? Icons.stop_rounded : Icons.volume_up_rounded,
                    size: compact ? 14 : 18, color: on ? C.navy : C.goldBright),
                const SizedBox(width: 6),
                Text(on ? 'Stop' : 'Hear now',
                    style: T.sans(compact ? 10 : 12,
                        color: on ? C.navy : C.goldBright, w: FontWeight.w700)),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  Text('استمع',
                      textDirection: TextDirection.rtl,
                      style: T.ar(12,
                          color: on ? C.navy : C.goldBright,
                          w: FontWeight.w700)),
                ],
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Round M/T/W… toggle used by the "one Arabic word a day" tracker.
///
/// Either [label] (the week strip's day letters) or [icon] (the day page's
/// tick). The tick is an icon, not a '✓' character: no bundled font carries
/// U+2713, and the canvas renders missing glyphs as little boxes.
class HabitDot extends StatelessWidget {
  const HabitDot({
    super.key,
    required this.storeKey,
    this.label,
    this.icon,
    this.size = 30,
  }) : assert(label != null || icon != null);
  final String storeKey;
  final String? label;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final on = store.flag(storeKey);
    return GestureDetector(
      onTap: () => store.setFlag(storeKey, !on),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? C.gold : null,
          border: Border.all(color: C.gold, width: 1.5),
        ),
        child: icon != null
            ? Icon(icon,
                size: size * .55,
                color: on ? Colors.white : C.gold.withValues(alpha: .8))
            : Text(label!,
                style: T.sans(10,
                    color: on ? Colors.white : C.gold.withValues(alpha: .8),
                    w: FontWeight.w700)),
      ),
    );
  }
}

String habitKey(DateTime d) => 'habit:${dateKey(mondayOf(d))}:${d.weekday - 1}';

/// Swipeable pages that stay in sync with AppState.date.
/// [indexOf] maps the selected date to a page; [onPage] maps a page back to a date.
class PagedView extends StatefulWidget {
  const PagedView({
    super.key,
    required this.count,
    required this.indexOf,
    required this.onPage,
    required this.builder,
  });
  final int count;
  final int Function(DateTime date) indexOf;
  final void Function(AppState app, int page) onPage;
  final Widget Function(int page) builder;

  @override
  State<PagedView> createState() => _PagedViewState();
}

class _PagedViewState extends State<PagedView> {
  PageController? _c;
  int _gen = 0; // marks the newest build; stale syncs must not run or heal

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  /// Follow [target] with the pager, then heal the end state.
  ///
  /// A gesture can interrupt the animation, and Flutter's onPageChanged is
  /// one-shot per page value — a dropped event is never redelivered. So the
  /// finally block reconciles: when the dust settles the page and
  /// AppState.date must agree. [gen] identifies this sync; a superseded one
  /// must neither fight the animation that replaced it nor reconcile after
  /// it. Loop-safe: onPage → indexOf round-trips to the settled page.
  Future<void> _sync(int target, AppState app, int gen) async {
    final c = _c;
    if (c == null || !c.hasClients) return;
    if ((c.page ?? target.toDouble()).round() == target) return;
    try {
      await c.animateToPage(target,
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } finally {
      if (mounted &&
          gen == _gen &&
          c.hasClients &&
          c.page != null &&
          c.page!.round() != widget.indexOf(app.date)) {
        widget.onPage(app, c.page!.round());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final target = widget.indexOf(app.date).clamp(0, widget.count - 1);
    _c ??= PageController(initialPage: target);
    final gen = ++_gen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A newer build queued a fresher target; this one is stale.
      if (!mounted || gen != _gen) return;
      _sync(target, app, gen);
    });
    return PageView.builder(
      controller: _c,
      itemCount: widget.count,
      // No busy-gate: the old `if (_busy == 0)` dropped page changes that
      // arrived mid-animation, and one-shot events are never redelivered.
      onPageChanged: (i) => widget.onPage(app, i),
      itemBuilder: (_, i) => ColoredBox(
        color: C.paper,
        child: ScrollMore(
          child: SingleChildScrollView(child: widget.builder(i)),
        ),
      ),
    );
  }
}
