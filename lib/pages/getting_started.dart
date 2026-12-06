import 'package:flutter/material.dart';

import '../layout/layout.dart';
import '../links.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Key under which "the guide has been through" is stored.
/// Starts with [kUiKeyPrefix] so it never travels in a backup.
const String kGettingStartedSeenKey = 'ui:gettingStartedSeen';

/// First-run guide: two cards that set a user up on the right platform and
/// teach the backup flow, shown once after the cover opens and re-openable
/// from Settings. It replaces the old one-shot "Add to Home Screen" notice —
/// that data-loss warning now lives in card 1, where it belongs.
///
/// The guide never opens Settings itself — that would make this file depend
/// on the settings sheet. It returns the *intent* instead: [show] resolves to
/// true when the user tapped "Open Settings", and the caller acts. (When the
/// guide is opened *from* Settings the caller ignores the result: the sheet
/// is already open beneath the dialog.)
class GettingStarted {
  const GettingStarted._();

  /// Show the guide once per install. Resolves true for "Open Settings".
  ///
  /// Must be called with a context that has both [StoreScope] and a Navigator.
  static Future<bool> maybeShow(BuildContext context) async {
    final store = StoreScope.read(context);
    if (store.flag(kGettingStartedSeenKey)) return false;
    return show(context);
  }

  /// Show the guide regardless of the flag (the Settings row). Resolves true
  /// for "Open Settings"; a barrier dismiss resolves false and writes nothing.
  static Future<bool> show(BuildContext context) async {
    final result = await showDialog<bool>(
        context: context, builder: (_) => const _Guide());
    return result ?? false;
  }
}

class _Guide extends StatefulWidget {
  const _Guide();

  @override
  State<_Guide> createState() => _GuideState();
}

class _GuideState extends State<_Guide> {
  int _card = 0;

  Future<void> _finish(bool openSettings) async {
    final store = StoreScope.read(context);
    // Record before dismissing: if the write failed we would rather show the
    // guide again than silently lose it (the welcome-notice convention).
    await store.setFlag(kGettingStartedSeenKey, true);
    if (!mounted) return;
    // Route guard on top of `mounted`: the State stays mounted through the
    // exit animation, so a double-tap or barrier tap racing this await must
    // not pop the route *below* the guide — a closed settings sheet, or a
    // blank first-run screen.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context).pop(openSettings);
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final first = _card == 0;

    return AlertDialog(
      backgroundColor: C.paper,
      contentPadding: EdgeInsets.fromLTRB(l.gapL, l.gapL, l.gapL, l.gapS),
      actionsPadding: EdgeInsets.fromLTRB(l.gapL, 0, l.gapL, l.gapS),
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(first ? 'Get Yawmi on your device' : 'Keep your notes safe',
            style: T.sans(17, w: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(first ? 'احصل على يَوْمي على جهازك' : 'حافظ على سلامة ملاحظاتك',
            textDirection: TextDirection.rtl,
            style: T.ar(13, color: C.navy.withValues(alpha: .8))),
      ]),
      content: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: 420, maxHeight: l.screenHeight * .7),
          child: ScrollMore(
            // Keyed on the card: switching cards resets the scroll offset,
            // so card 2 never opens scrolled halfway down card 1's story.
            child: SingleChildScrollView(
              key: ValueKey(_card),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: first ? _cardDevices() : _cardBackup(),
              ),
            ),
          ),
        ),
      ),
      actions: [
        if (first) ...[
          TextButton(
            onPressed: () => _finish(false),
            child: Text('Skip · تخطي', style: T.sans(13, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => setState(() => _card = 1),
            child: Text('Next · التالي', style: T.sans(13, w: FontWeight.w700)),
          ),
        ] else ...[
          TextButton(
            onPressed: () => setState(() => _card = 0),
            child: Text('Back · رجوع', style: T.sans(13, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => _finish(false),
            child: Text('Done · تم', style: T.sans(13, w: FontWeight.w700)),
          ),
        ],
      ],
    );
  }

  List<Widget> _cardDevices() => [
        const _GuideBlock(
          titleEn: 'Apple devices — iPhone, iPad, Mac',
          titleAr: 'أجهزة أبل — آيفون وآيباد وماك',
          diagram: _StepDiagram([
            (_Picto.phoneShare, 'tap Share'),
            (_Picto.phonePlus, 'Add to Home Screen'),
          ]),
          bodyEn: 'Keep using the website. On iPhone or iPad, tap Share → '
              'Add to Home Screen first — Safari deletes website data after a '
              'week in a normal tab, so without it your notes are not safe. '
              'On a Mac, use the website in Safari and choose File → Add to '
              'Dock.',
          bodyAr: 'استخدم الموقع. على الآيفون أو الآيباد، اضغط «مشاركة» ثم '
              '«إضافة إلى الشاشة الرئيسية» أولاً — يحذف سفاري بيانات الموقع '
              'بعد أسبوع، ولن تكون ملاحظاتك آمنة بدون ذلك. على الماك، استخدم '
              'الموقع في سفاري واختر «ملف» ثم «إضافة إلى الرصيف».',
        ),
        _GuideBlock(
          titleEn: 'Android',
          titleAr: 'أندرويد',
          diagram: const _StepDiagram([
            (_Picto.phoneLink, 'open the link'),
            (_Picto.download, 'download'),
            (_Picto.phoneCheck, 'install & open'),
          ]),
          bodyEn: 'Install the app for the best experience.',
          bodyAr: 'ثبّت التطبيق للحصول على أفضل تجربة.',
          trailing: _GuidePill(
            label: 'Download APK',
            labelAr: 'تحميل APK',
            onTap: () => openExternalLink(context, kAndroidApkUrl),
          ),
        ),
        _GuideBlock(
          titleEn: 'Windows',
          titleAr: 'ويندوز',
          diagram: const _StepDiagram([
            (_Picto.download, 'download'),
            (_Picto.unzip, 'unzip it'),
            (_Picto.windowPlay, 'run yawmi.exe'),
          ]),
          bodyEn: 'Download the ZIP, unzip it, and run yawmi.exe.',
          bodyAr: 'حمّل ملف ZIP، فك ضغطه، ثم شغّل yawmi.exe.',
          trailing: _GuidePill(
            label: 'Download ZIP',
            labelAr: 'تحميل ZIP',
            onTap: () => openExternalLink(context, kWindowsZipUrl),
          ),
        ),
      ];

  List<Widget> _cardBackup() => [
        const _GuideBlock(
          titleEn: 'Save a copy',
          titleAr: 'احفظ نسخة',
          diagram: _StepDiagram([
            (_Picto.notesPage, 'your notes'),
            (_Picto.fileSafe, 'one safe file'),
          ]),
          bodyEn: 'Tap Export in Settings to save everything you have written '
              'into one file you can keep — on your phone, computer, or a '
              'memory stick. Do this before you change phone or browser.',
          bodyAr: 'اضغط «تصدير» في الإعدادات لحفظ كل ما كتبته في ملف واحد '
              'يمكنك الاحتفاظ به — على هاتفك أو حاسوبك أو ذاكرة USB. افعل '
              'ذلك قبل تغيير الهاتف أو المتصفح.',
        ),
        _GuideBlock(
          titleEn: 'Bring it back',
          titleAr: 'استرجع ملاحظاتك',
          diagram: const _StepDiagram([
            (_Picto.fileSafe, 'the file'),
            (_Picto.notesPage, 'notes back'),
          ]),
          bodyEn: 'If you lose your notes or move to a new device, tap Import '
              'and choose that file to bring everything back. We keep a copy '
              'of your current notes first, so even the wrong file can be '
              'undone.',
          bodyAr: 'إذا فقدت ملاحظاتك أو انتقلت إلى جهاز جديد، اضغط «استيراد» '
              'واختر الملف لإعادة كل شيء. نحتفظ بنسخة من ملاحظاتك الحالية '
              'أولاً حتى يمكن التراجع حتى عن الملف الخطأ.',
          trailing: _GuidePill(
            label: 'Open Settings',
            labelAr: 'فتح الإعدادات',
            onTap: () => _finish(true),
          ),
        ),
      ];
}

/// One labelled block of the guide: optional step diagram, bilingual heading
/// and body, optional action pill. The body idiom is the welcome-notice one.
class _GuideBlock extends StatelessWidget {
  const _GuideBlock({
    required this.titleEn,
    required this.titleAr,
    required this.bodyEn,
    required this.bodyAr,
    this.diagram,
    this.trailing,
  });

  final String titleEn, titleAr, bodyEn, bodyAr;
  final Widget? diagram;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: l.gapL),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (diagram != null) ...[
          Center(child: diagram!),
          SizedBox(height: l.gapS),
        ],
        Text(titleEn, style: T.sans(13.5, w: FontWeight.w700)),
        Text(titleAr, textDirection: TextDirection.rtl, style: T.ar(12.5)),
        SizedBox(height: l.gapXs),
        Text(bodyEn, style: T.sans(12.5, color: C.navy.withValues(alpha: .85))),
        SizedBox(height: l.gapXs),
        Text(bodyAr,
            textDirection: TextDirection.rtl,
            style: T.ar(12, color: C.navy.withValues(alpha: .7))),
        if (trailing != null) ...[
          SizedBox(height: l.gapS),
          trailing!,
        ],
      ]),
    );
  }
}

/// Gold-bordered pill action — the settings sheet's `_ActionButton` look
/// without its enabled/disabled machinery.
class _GuidePill extends StatelessWidget {
  const _GuidePill(
      {required this.label, required this.labelAr, required this.onTap});
  final String label, labelAr;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
          decoration: BoxDecoration(
            border: Border.all(color: C.gold),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text('$label · $labelAr',
              style: T.sans(12, color: C.gold, w: FontWeight.w700)),
        ),
      );
}

/// The pictograms the step diagrams draw. Deliberately code-drawn line art
/// in the cover's thin-gold style — no image assets.
enum _Picto {
  phoneShare,
  phonePlus,
  phoneLink,
  phoneCheck,
  download,
  unzip,
  windowPlay,
  notesPage,
  fileSafe,
}

/// A row of small framed pictograms with captions and dotted arrows between,
/// showing the exact taps of a task. Scales itself down rather than overflow.
class _StepDiagram extends StatelessWidget {
  const _StepDiagram(this.steps);

  /// `(pictogram, caption)` per step, left to right.
  final List<(_Picto, String)> steps;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const _DottedArrow(),
              Column(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    border: Border.all(color: C.line, width: 1.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: CustomPaint(
                    size: const Size(46, 40),
                    painter: _PictogramPainter(steps[i].$1),
                  ),
                ),
                const SizedBox(height: 3),
                Text(steps[i].$2,
                    style: T.sans(9, color: C.navy.withValues(alpha: .7))),
              ]),
            ],
          ],
        ),
      );
}

/// Three dots and a head: the connector between diagram frames. Dotted so it
/// reads as "then" rather than as part of the pictograms.
class _DottedArrow extends StatelessWidget {
  const _DottedArrow();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 21),
        child: CustomPaint(
          size: const Size(20, 8),
          painter: _DottedArrowPainter(),
        ),
      );
}

class _DottedArrowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = C.gold.withValues(alpha: .7);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(2.0 + i * 4.5, size.height / 2), 1.1, dot);
    }
    final head = Paint()
      ..color = C.gold.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final tip = Offset(size.width - 1, size.height / 2);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx - 5, tip.dy - 4)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx - 5, tip.dy + 4),
      head,
    );
  }

  @override
  bool shouldRepaint(covariant _DottedArrowPainter oldDelegate) => false;
}

class _PictogramPainter extends CustomPainter {
  const _PictogramPainter(this.kind);
  final _Picto kind;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = C.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case _Picto.phoneShare:
        _phone(canvas, stroke);
        _glyph(canvas, stroke, const Offset(37, 12), _Glyph.up);
      case _Picto.phonePlus:
        _phone(canvas, stroke);
        _glyph(canvas, stroke, const Offset(37, 12), _Glyph.plus);
      case _Picto.phoneLink:
        _phone(canvas, stroke);
        _link(canvas, stroke);
      case _Picto.phoneCheck:
        _phone(canvas, stroke);
        _glyph(canvas, stroke, const Offset(37, 13), _Glyph.check);
      case _Picto.download:
        _download(canvas, stroke);
      case _Picto.unzip:
        _unzip(canvas, stroke);
      case _Picto.windowPlay:
        _windowPlay(canvas, stroke);
      case _Picto.notesPage:
        _page(canvas, stroke);
      case _Picto.fileSafe:
        _archive(canvas, stroke);
    }
  }

  /// Phone body with a speaker slot and home line, left of centre.
  void _phone(Canvas canvas, Paint p) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(12, 4, 17, 32), const Radius.circular(3.5)),
        p);
    canvas.drawLine(const Offset(17.5, 8), const Offset(23.5, 8), p);
    canvas.drawLine(const Offset(17, 32.5), const Offset(24, 32.5), p);
  }

  /// Small overlay glyph to the right of the phone.
  void _glyph(Canvas canvas, Paint p, Offset c, _Glyph g) {
    switch (g) {
      case _Glyph.up:
        canvas.drawLine(Offset(c.dx, c.dy + 8), Offset(c.dx, c.dy - 4), p);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 4, c.dy)
            ..lineTo(c.dx, c.dy - 4)
            ..lineTo(c.dx + 4, c.dy),
          p,
        );
      case _Glyph.plus:
        canvas.drawLine(Offset(c.dx - 5, c.dy), Offset(c.dx + 5, c.dy), p);
        canvas.drawLine(Offset(c.dx, c.dy - 5), Offset(c.dx, c.dy + 5), p);
      case _Glyph.check:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 5, c.dy)
            ..lineTo(c.dx - 1, c.dy + 4)
            ..lineTo(c.dx + 6, c.dy - 5),
          p,
        );
    }
  }

  /// Two interlocking rings: "the link".
  void _link(Canvas canvas, Paint p) {
    canvas.drawCircle(const Offset(34, 12), 4.2, p);
    canvas.drawCircle(const Offset(40, 16), 4.2, p);
  }

  /// Download arrow into a tray.
  void _download(Canvas canvas, Paint p) {
    canvas.drawLine(const Offset(12, 12), const Offset(22, 12), p);
    canvas.drawLine(const Offset(17, 12), const Offset(17, 26), p);
    canvas.drawPath(
      Path()
        ..moveTo(13, 22)
        ..lineTo(17, 26)
        ..lineTo(21, 22),
      p,
    );
    canvas.drawLine(const Offset(11, 31), const Offset(23, 31), p);
    // The file it lands as.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(28, 8, 12, 24), const Radius.circular(2)),
        p);
    canvas.drawLine(const Offset(31, 14), const Offset(37, 14), p);
  }

  /// Box with a zip running down the middle.
  void _unzip(Canvas canvas, Paint p) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(11, 7, 24, 27), const Radius.circular(3)),
        p);
    for (var y = 10.0; y < 31; y += 4) {
      canvas.drawCircle(Offset(23, y), 1, Paint()..color = C.gold);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(20.5, 16, 5, 6), const Radius.circular(1)),
        p);
  }

  /// A window with a play triangle.
  void _windowPlay(Canvas canvas, Paint p) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(7, 8, 32, 25), const Radius.circular(3)),
        p);
    canvas.drawLine(const Offset(7, 15), const Offset(39, 15), p);
    final tri = Paint()..color = C.gold;
    canvas.drawPath(
      Path()
        ..moveTo(20, 20)
        ..lineTo(20, 30)
        ..lineTo(29, 25)
        ..close(),
      tri,
    );
  }

  /// A lined notes page.
  void _page(Canvas canvas, Paint p) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(14, 4, 19, 32), const Radius.circular(2.5)),
        p);
    for (var y = 13.0; y <= 27.0; y += 7) {
      canvas.drawLine(Offset(18, y), Offset(29, y), p);
    }
  }

  /// Archive box: the one safe file.
  void _archive(Canvas canvas, Paint p) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(11, 8, 24, 7), const Radius.circular(1.5)),
        p);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(13, 15, 20, 19), const Radius.circular(2)),
        p);
    canvas.drawLine(const Offset(19, 22), const Offset(27, 22), p);
    _glyph(canvas, p, const Offset(23, 27), _Glyph.check);
  }

  @override
  bool shouldRepaint(covariant _PictogramPainter old) => old.kind != kind;
}

enum _Glyph { up, plus, check }
