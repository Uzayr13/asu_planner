import 'package:flutter/material.dart';

import '../layout/layout.dart';
import '../theme.dart';

/// In-app Arabic keyboard for the الكلمة column of the words table.
///
/// A controlled panel: [value] is the text being typed, [onChanged] reports
/// every edit (grapheme-safe backspace included — a shadda belongs to its
/// letter and must not be deleted alone), [onDone] closes. The panel exists
/// because typing Arabic is awkward on some device keyboards, and because
/// the الكلمة column must never open the system keyboard at all.
class ArabicKeyboard extends StatelessWidget {
  const ArabicKeyboard({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onDone,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;

  /// The standard Arabic keyboard layout (iOS/Android order) — the committee's
  /// request: keys sit where phone typists' fingers expect them. Rows are
  /// listed in visual order; the RTL Directionality renders row[0] rightmost.
  static const rows = [
    ['ض', 'ص', 'ث', 'ق', 'ف', 'غ', 'ع', 'ه', 'خ', 'ح', 'ج', 'د'],
    ['ش', 'س', 'ي', 'ب', 'ل', 'ا', 'ت', 'ن', 'م', 'ك', 'ط'],
    ['ئ', 'ء', 'ؤ', 'ر', 'لا', 'ى', 'ة', 'و', 'ز', 'ظ'],
  ];

  /// Alef-hamza forms: on a phone these live under long-press on ا; the panel
  /// gives them a dedicated row instead.
  static const variants = ['أ', 'إ', 'آ'];

  /// Harakat insert bare (the mark attaches to the letter before it); they
  /// display on a dotted circle so they are visible on their own.
  static const harakat = <(String, String)>[
    ('◌ً', 'ً'), // tanween fath
    ('◌ٍ', 'ٍ'), // tanween kasr
    ('◌ٌ', 'ٌ'), // tanween damm
    ('◌َ', 'َ'), // fatha
    ('◌ِ', 'ِ'), // kasra
    ('◌ُ', 'ُ'), // damma
    ('◌ْ', 'ْ'), // sukun
    ('◌ّ', 'ّ'), // shadda
  ];

  void _backspace() {
    if (value.isEmpty) return;
    onChanged(value.characters.skipLast(1).toString());
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final keyH = l.isShort ? 36.0 : 44.0;
    Widget row(List<Widget> keys) => Padding(
          padding: EdgeInsets.only(bottom: l.gapXs),
          child: Row(children: [
            for (final k in keys) Expanded(child: k),
          ]),
        );
    Widget letter(String k) => _Key(
        label: k, height: keyH, onTap: () => onChanged('$value$k'));

    return Directionality(
      textDirection: TextDirection.rtl,
      // Keys are chrome: clamp their labels so accessibility text scale
      // cannot outgrow the key boxes.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: Container(
          padding: EdgeInsets.all(l.gapXs),
          decoration: const BoxDecoration(
            color: C.paper,
            border: Border(top: BorderSide(color: C.line, width: 1.5)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final r in rows) row([for (final k in r) letter(k)]),
            row([for (final k in variants) letter(k)]),
            row([
              for (final (display, insert) in harakat)
                _Key(
                    label: display,
                    height: keyH,
                    onTap: () => onChanged('$value$insert')),
            ]),
            Row(children: [
              Expanded(
                flex: 3,
                child: _Key(
                    label: 'مسافة',
                    height: keyH,
                    onTap: () => onChanged('$value ')),
              ),
              Expanded(
                child: _Key(
                  icon: Icons.backspace_outlined,
                  height: keyH,
                  onTap: _backspace,
                ),
              ),
              Expanded(
                flex: 2,
                child: _Key(label: 'تم · Done', height: keyH, onTap: onDone),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(
      {this.label, this.icon, required this.height, required this.onTap});

  final String? label;
  final IconData? icon;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label ?? 'Backspace',
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: C.input,
            border: Border.all(color: C.line, width: .5),
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, size: 18, color: C.navy)
              : Text(label!, maxLines: 1, style: T.ar(14)),
        ),
      ),
    );
  }
}
