import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The committee renamed the app to its transliteration: every name a user
/// SEES — tab title, launcher label, window title, file properties, the name
/// under an installed icon — reads "Yawmi". The cover artwork and Arabic
/// prose keep the Arabic name on purpose; those are design, not name slots.
///
/// The slots live in eight files across four platforms, so nothing keeps
/// them in step except this test: a future edit must not be able to leave
/// Windows showing the Arabic name while everything else says Yawmi.
const _arabicName = 'يَوْمي';

void main() {
  test('every platform name slot says Yawmi', () {
    // Web shell: tab title, iOS home-screen name, the splash name line.
    final index = File('web/index.html').readAsStringSync();
    expect(index, contains('<title>Yawmi</title>'),
        reason: 'browser tab');
    expect(index, contains('content="Yawmi"'),
        reason: 'apple-mobile-web-app-title — the iOS home-screen label');
    expect(index, contains('<div class="name">Yawmi</div>'),
        reason: 'the splash name line under the mark');

    // PWA manifest: the label under an installed home-screen icon.
    final manifest =
        jsonDecode(File('web/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    expect(manifest['name'], 'Yawmi');
    expect(manifest['short_name'], 'Yawmi');

    // The branded 404 page (its bilingual link line keeps the Arabic prose).
    final notFound = File('web/404.html').readAsStringSync();
    expect(notFound, contains('<title>404 — Yawmi</title>'));
    expect(notFound, contains('<div class="name">Yawmi</div>'));

    // MaterialApp title: Android task switcher and web tab.
    expect(File('lib/main.dart').readAsStringSync(), contains("title: 'Yawmi'"));

    // Android launcher label.
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android:label="Yawmi"'));

    // Windows: title bar, then the binary name and version resource.
    expect(File('windows/runner/main.cpp').readAsStringSync(),
        contains('window.Create(L"Yawmi"'));
    expect(File('windows/CMakeLists.txt').readAsStringSync(),
        contains('set(BINARY_NAME "yawmi")'));
    final rc = File('windows/runner/Runner.rc').readAsStringSync();
    expect(rc, contains('"FileDescription", "Yawmi"'));
    expect(rc, contains('"ProductName", "Yawmi"'));
    expect(rc, contains('"InternalName", "yawmi"'));
    expect(rc, contains('"OriginalFilename", "yawmi.exe"'));
  });

  test('no platform file still carries the Arabic name', () {
    const scanned = [
      'web/index.html',
      'web/manifest.json',
      'web/404.html', // only title + brand line; the link keeps its prose
      'lib/main.dart',
      'android/app/src/main/AndroidManifest.xml',
      'windows/runner/main.cpp',
      'windows/runner/Runner.rc',
      'windows/CMakeLists.txt',
    ];
    for (final path in scanned) {
      final text = File(path).readAsStringSync();
      final hits = _arabicName.allMatches(text).length;
      if (path == 'web/404.html') {
        // The one intentional survivor: the Arabic sentence in the link line.
        expect(hits, 1,
            reason: 'only the "افتح Yawmi" link prose may keep the Arabic name');
        continue;
      }
      expect(hits, 0,
          reason: '$path must not show the Arabic name — the display name '
              'is Yawmi (the 404 link prose is the one deliberate exception)');
    }
  });
}
