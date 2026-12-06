import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

import 'pages/cover_page.dart';
import 'pages/day_page.dart';
import 'pages/month_page.dart';
import 'pages/notes_page.dart';
import 'pages/settings_sheet.dart';
import 'pages/update_banner.dart';
import 'pages/week_page.dart';
import 'pages/getting_started.dart';
import 'pages/words_page.dart';
import 'pages/year_page.dart';
import 'store.dart';
import 'theme.dart';
import 'layout/layout.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts are bundled under assets/fonts and declared in pubspec.yaml. Without
  // this flag google_fonts fetches from fonts.gstatic.com at runtime, which
  // fails in a sandbox with no network entitlement and on an offline device —
  // Arabic then renders as tofu boxes.
  GoogleFonts.config.allowRuntimeFetching = false;
  final store = await Store.open();
  runApp(PlannerApp(store: store));
}

class PlannerApp extends StatefulWidget {
  const PlannerApp({super.key, required this.store});
  final Store store;

  @override
  State<PlannerApp> createState() => _PlannerAppState();
}

class _PlannerAppState extends State<PlannerApp> {
  final _app = AppState();

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
        store: widget.store,
        child: AppScope(
          app: _app,
          child: MaterialApp(
            title: 'Yawmi',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            // Single choke point for the width-based type scale: every T.*
            // style scales without its call site knowing about layout.
            builder: (context, child) =>
                TypeScale(child: child ?? const SizedBox.shrink()),
            // UI chrome is LTR; Arabic strings set their own RTL direction.
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const PlannerScreen(),
          ),
        ),
      );
}

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen>
    with SingleTickerProviderStateMixin {
  /// One ticker-driven timeline: the cover holds for 2s, then fades over the
  /// last 400ms. Ticker-driven matters — `pumpAndSettle` fast-forwards
  /// through frames, while a `Future.delayed` hold schedules none and would
  /// strand the layout tests on the cover.
  static const int _holdMs = 2000;
  static const int _totalMs = 2400;

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _totalMs),
  );
  bool _introDone = false;

  @override
  void initState() {
    super.initState();
    _intro.forward();
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && !_introDone) {
        setState(() => _introDone = true);
      }
    });
    // Storage failures (quota, full disk) surface once as a banner. Writes
    // report instead of throwing — and a user whose notes cannot save must
    // be told to export a backup; silent loss is the one failure this app
    // cannot have (security audit, finding 1).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // read, not of: this only *wires a callback*. Listening here would make
      // every keystroke anywhere rebuild the whole screen (chrome + page).
      StoreScope.read(context).onWriteError = (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
            content: Text('Storage is full — export a backup from Settings · '
                'التخزين ممتلئ — احفظ نسخة احتياطية من الإعدادات'),
            duration: Duration(seconds: 6),
          ));
      };
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// Tap anywhere on the cover: skip the hold, run the fade now.
  void _skipIntro() {
    if (_intro.value < _holdMs / _totalMs) {
      _intro.forward(from: _holdMs / _totalMs);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);

    final Widget body = switch (app.view) {
      ViewMode.year => const _Scroll(child: YearPage()),
      ViewMode.month => const MonthView(),
      ViewMode.week => const WeekView(),
      ViewMode.day => const DayView(),
      ViewMode.notes => const NotesView(),
      ViewMode.words => const WordsView(),
    };

    return Stack(fit: StackFit.expand, children: [
      // The planner is live from the first frame, so the cover fades onto
      // the real thing beneath it — and the first-run notice can wait for
      // the intro instead of popping over a still-fading cover.
      _NoticeGate(
        enabled: _introDone,
        child: Scaffold(
          backgroundColor: C.paper,
          body: SafeArea(
            bottom: false,
            child: Column(children: [
              // Absent unless a newer build is actually available, so the
              // normal layout is untouched and the smoke tests see no change.
              const UpdateBanner(),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: body),
                ),
              ),
            ]),
          ),
          bottomNavigationBar: const _ViewBar(),
        ),
      ),
      if (!_introDone)
        Positioned.fill(
          child: FadeTransition(
            opacity: Tween<double>(begin: 1, end: 0)
                .chain(CurveTween(
                    curve: const Interval(_holdMs / _totalMs, 1.0,
                        curve: Curves.easeInOut)))
                .animate(_intro),
            child: GestureDetector(
              onTap: _skipIntro,
              child: const CoverPage(),
            ),
          ),
        ),
    ]);
  }
}

/// Fires the first-visit notice exactly once, after the intro completes.
///
/// [enabled] flips when the cover's fade finishes: the dialog needs a
/// mounted context with a Navigator, and it must not pop over the still
/// fading cover. [_fired] stops rebuilds from stacking a second dialog
/// before the first is dismissed.
class _NoticeGate extends StatefulWidget {
  const _NoticeGate({required this.enabled, required this.child});
  final bool enabled;
  final Widget child;

  @override
  State<_NoticeGate> createState() => _NoticeGateState();
}

class _NoticeGateState extends State<_NoticeGate> {
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeFire());
  }

  @override
  void didUpdateWidget(covariant _NoticeGate old) {
    super.didUpdateWidget(old);
    _maybeFire();
  }

  void _maybeFire() {
    if (!widget.enabled || _fired || !mounted) return;
    _fired = true;
    // showDialog pushes a route: never during build (didUpdateWidget runs in
    // the build phase) — wait for the frame, as the original post-frame
    // trigger did. If the widget is gone by then, drop it: the guide's own
    // `ui:gettingStartedSeen` flag was never written, so it shows again next
    // launch. The guide resolves true for "Open Settings" — this gate is the
    // caller that acts on it.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final openSettings = await GettingStarted.maybeShow(context);
      if (openSettings && mounted) await SettingsSheet.open(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Scroll extends StatelessWidget {
  const _Scroll({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ColoredBox(
      color: C.paper,
      child: ScrollMore(child: SingleChildScrollView(child: child)));
}

/// Bottom bar: Year · Month · Week · Day · Notes · Words
class _ViewBar extends StatelessWidget {
  const _ViewBar();

  static const _items = <(ViewMode, IconData, String, String)>[
    (ViewMode.year, Icons.grid_view_rounded, 'Year', 'السنة'),
    (ViewMode.month, Icons.calendar_month_rounded, 'Month', 'الشهر'),
    (ViewMode.week, Icons.view_week_rounded, 'Week', 'الأسبوع'),
    (ViewMode.day, Icons.today_rounded, 'Day', 'اليوم'),
    (ViewMode.notes, Icons.edit_note_rounded, 'Notes', 'ملاحظات'),
    (ViewMode.words, Icons.translate_rounded, 'Words', 'كلماتي'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Container(
      color: C.navy,
      child: SafeArea(
        top: false,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            for (final (mode, icon, en, ar) in _items)
              Expanded(
                child: InkWell(
                  onTap: () => app.show(mode),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    // Chrome must not blow up with accessibility text scale —
                    // clamp it so the six tabs always fit the bar.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.4,
                      // Keyed by the active view: the tab labels switch
                      // colour (a paint-only style change), and a paint-only
                      // change rebuilds the paragraph without a layout pass —
                      // racing font-metric settling it trips Flutter's
                      // debugSize assert. Remounting gives each colour a
                      // fresh layout, which is what real devices want too.
                      child: Column(
                          key: ValueKey(app.view),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon,
                                size: 22,
                                color: app.view == mode
                                    ? C.goldBright
                                    : Colors.white54),
                            const SizedBox(height: 2),
                            Text(en,
                                style: T.sans(10,
                                    color: app.view == mode
                                        ? C.goldBright
                                        : Colors.white70,
                                    w: FontWeight.w700)),
                            // Six tabs share the bar; on the narrowest band the
                            // Arabic sub-label would clip, so drop it rather than
                            // cut it. The English label still identifies the tab.
                            if (L.of(context).band != WidthBand.xs)
                              Text(ar,
                                  textDirection: TextDirection.rtl,
                                  style: T.ar(9.5,
                                      color: app.view == mode
                                          ? C.goldBright
                                          : Colors.white54)),
                          ]),
                    ),
                  ),
                ),
              ),
            // Fixed-width trailing slot, not a seventh Expanded tab: the six
            // bilingual tabs keep their widths and nothing crowds them. Icon
            // only, so there is no label to clip at narrow widths.
            SizedBox(
              width: 48,
              child: Semantics(
                button: true,
                label: 'Settings',
                child: InkWell(
                  onTap: () => SettingsSheet.open(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.4,
                      child: const Icon(Icons.settings_rounded,
                          size: 22, color: Colors.white54),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
