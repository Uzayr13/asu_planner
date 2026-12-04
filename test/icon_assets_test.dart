import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The committee's icon set (delivered December 2026) is the brand authority:
/// navy #111F41 ground, gold ring, يومي over Africa. The files are committed
/// assets — the old generator that redrew them from the cover emblem is gone,
/// because running it would have replaced the official set.
///
/// This is the guard that took its place: every icon the deploy references
/// must exist, on every platform. A renamed or forgotten file here shows up
/// as a broken favicon, a missing PWA icon, or a stock launcher icon — none
/// of which anyone notices until it is on someone's home screen.
void main() {
  test('every icon the web shell references exists', () {
    final scanned = ['web/index.html', 'web/404.html', 'web/sw.js', 'web/manifest.json'];
    final refPattern = RegExp(r'''["'](\.?/?[\w./-]+\.(?:png|ico))["']''');
    final missing = <String>[];
    for (final path in scanned) {
      final text = File(path).readAsStringSync();
      for (final m in refPattern.allMatches(text)) {
        final rel = m.group(1)!.replaceFirst(RegExp(r'^\.?/'), '');
        if (!File('web/$rel').existsSync()) missing.add('$path -> $rel');
      }
    }
    expect(missing, isEmpty,
        reason: 'every icon path in the web shell must resolve to a file '
            'under web/ — a dangling one is a 404 on a favicon or the splash '
            'mark: $missing');
  });

  test('the brand set is complete at the paths the templates expect', () {
    const required = [
      'web/favicon.ico',
      'web/favicon-16.png',
      'web/favicon-32.png',
      'web/apple-touch-icon.png',
      'web/icons/Icon-192.png',
      'web/icons/Icon-512.png',
      'web/icons/Icon-maskable-192.png',
      'web/icons/Icon-maskable-512.png',
    ];
    for (final path in required) {
      expect(File(path).existsSync(), isTrue, reason: '$path must ship');
    }
  });

  test('android ships the adaptive launcher icon in every density', () {
    const buckets = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];
    for (final b in buckets) {
      for (final name in [
        'ic_launcher.png',
        'ic_launcher_round.png',
        'ic_launcher_foreground.png',
      ]) {
        expect(File('android/app/src/main/res/mipmap-$b/$name').existsSync(),
            isTrue,
            reason: 'mipmap-$b/$name must ship — this is the launcher icon');
      }
    }

    // Android 8+ reads the adaptive icon: brand-navy background colour plus
    // the foreground layer, for both the square and the round slot.
    for (final xml in ['ic_launcher.xml', 'ic_launcher_round.xml']) {
      final text =
          File('android/app/src/main/res/mipmap-anydpi-v26/$xml').readAsStringSync();
      expect(text, contains('@mipmap/ic_launcher_foreground'));
      expect(text, contains('@color/ic_launcher_background'));
    }
    expect(
        File('android/app/src/main/res/values/ic_launcher_background.xml')
            .readAsStringSync(),
        contains('#111F41'),
        reason: 'the adaptive background must be the icon’s own navy ground');
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
    expect(manifest, contains('android:roundIcon="@mipmap/ic_launcher_round"'));
  });

  test('windows carries a real multi-size .ico', () {
    final ico = File('windows/runner/resources/app_icon.ico').readAsBytesSync();
    expect(ico.length, greaterThan(6), reason: 'the .ico must not be empty');
    expect(ico.sublist(0, 4), [0, 0, 1, 0], reason: 'ICONDIR magic, type icon');
    final count = ico[4] | (ico[5] << 8);
    final widths = <int>{};
    for (var i = 0; i < count; i++) {
      final w = ico[6 + 16 * i]; // 0 stands for 256
      widths.add(w == 0 ? 256 : w);
    }
    expect(widths, containsAll({16, 32, 256}),
        reason: 'Windows asks for 16 (shell), 32 (title bar) and 256 '
            '(downscale source) — got $widths');
  });
}
