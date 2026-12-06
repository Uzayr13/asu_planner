import 'package:flutter/material.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/arabic_keyboard.dart';
import '../widgets/common.dart';

/// "Words I learned" vocabulary log — one of three pages of a 4-column
/// table ([WordsView] swipes between them). Rows are global: page 0 holds
/// rows 0–12, page 1 holds 13–25, page 2 holds 26–38, keyed `word:<row>:<col>`
/// exactly as before — pagination is a view concern, so every existing key
/// and backup keeps working and the growth is purely additive.
///
/// The الكلمة column is not a text field: it is a tap target for the in-app
/// [ArabicKeyboard] (see [WordsView]) — the system keyboard must never open
/// there. The other three columns are ordinary EditableBoxes.
class WordsPage extends StatelessWidget {
  const WordsPage({
    super.key,
    required this.page,
    this.onWordTap,
    this.activeKey,
    this.activeText,
  });

  static const rows = 13;
  static const headers = ['الكلمة', 'Meaning', 'Where I heard it', 'Date'];

  /// 0-based page within the three.
  final int page;

  /// Tap handler for the الكلمة cells: receives the store key, the current
  /// text and the cell's context (for scrolling it into view). Null makes
  /// the cells read-only, which is how the page behaves standalone.
  final void Function(String key, String text, BuildContext context)? onWordTap;

  /// The cell being typed into via [ArabicKeyboard], and its in-flight text.
  final String? activeKey;
  final String? activeText;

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
                padding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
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
                            textDirection:
                                i == 0 ? TextDirection.rtl : TextDirection.ltr,
                            style: i == 0
                                ? T.ar(13,
                                    color: Colors.white70, w: FontWeight.w700)
                                : T.sans(12,
                                    color: Colors.white70,
                                    w: FontWeight.w700,
                                    spacing: .5)),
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
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var c = 0; c < 4; c++)
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                    border:
                                        Border.all(color: C.line, width: .5)),
                                child: c == 0
                                    ? _wordCell(
                                        context, 'word:${page * rows + r}:$c')
                                    : EditableBox(
                                        storeKey: 'word:${page * rows + r}:$c',
                                        maxLines: 2,
                                        style: T.sans(11),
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

  /// A الكلمة cell: a tap target over the stored word, never a TextField —
  /// tapping opens [ArabicKeyboard], so the system keyboard cannot appear.
  Widget _wordCell(BuildContext context, String storeKey) {
    final store = StoreScope.of(context);
    final text = activeKey == storeKey ? activeText! : store.text(storeKey);
    return InkWell(
      key: ValueKey(storeKey),
      onTap: onWordTap == null
          ? null
          : () => onWordTap!(storeKey, store.text(storeKey), context),
      child: Container(
        padding: const EdgeInsets.all(8),
        alignment: Alignment.topRight,
        child: Text(text,
            textDirection: TextDirection.rtl,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.ar(15)),
      ),
    );
  }
}

/// Swipeable pages over the vocabulary table — NotesView's plain PageView
/// pattern (no date dimension, so not PagedView) — with the in-app Arabic
/// keyboard for the الكلمة column layered on top.
class WordsView extends StatefulWidget {
  const WordsView({super.key});

  static const pages = 3;

  @override
  State<WordsView> createState() => _WordsViewState();
}

class _WordsViewState extends State<WordsView> {
  String? _activeKey;
  String _draft = '';

  /// In-flight text per cell. Store writes are async; tapping a cell again
  /// before a write lands must not resurrect the stale value.
  final _drafts = <String, String>{};

  /// Writes are chained so rapid taps can never land out of order.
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
    // setState drives the display) — listening would rebuild the whole
    // 39-cell table on every keystroke anywhere.
    final store = StoreScope.read(context);
    return Column(children: [
      Expanded(
        child: Listener(
          // Any pointer on the table closes the panel — including taps on
          // other cells (their own handlers reopen as needed) and drags to
          // scroll. The panel is a sibling below, so its keys are exempt.
          onPointerDown: (_) => _close(),
          child: PageView.builder(
            itemCount: WordsView.pages,
            onPageChanged: (_) => _close(),
            itemBuilder: (_, i) => ColoredBox(
              color: C.paper,
              child: ScrollMore(
                child: SingleChildScrollView(
                  child: WordsPage(
                    page: i,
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
          ),
        ),
      ),
      // The panel takes its own row, not an overlay: cells can never hide
      // under the keys, and the table simply scrolls in what remains.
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
