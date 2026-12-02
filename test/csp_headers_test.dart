import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:asu_planner/update_check_io.dart';

/// `web/_headers` and `web/robots.txt` ride along in every deploy and pin the
/// site's public posture. The critical line in `_headers` is the
/// Content-Security-Policy: it must allow exactly the app itself and its one
/// known outbound call — the update check to GitHub's releases API — and
/// nothing else. If the update-check URL ever moves, this test fails until
/// the policy is updated too, and any accidental extra origin in
/// `connect-src` fails it as well.
void main() {
  final content = File('web/_headers').readAsStringSync();

  test('robots.txt asks every bot to stay out', () {
    // ASU's planner is not a public site to be indexed or scraped: it is a
    // tool people open from a QR code. Well-behaved crawlers obey this;
    // stubborn bots need Cloudflare's Bot Fight Mode on top (user-owned).
    expect(File('web/robots.txt').readAsStringSync(), contains('Disallow: /'));
  });

  test('the 404 page ships and stays self-contained', () {
    final page = File('web/404.html');
    expect(page.existsSync(), isTrue,
        reason: 'a wrong path on the domain must show the branded page, '
            "not the host's default 404");
    final html = page.readAsStringSync();
    expect(html, contains('href="/"'), reason: 'there must be a way home');
    expect(RegExp(r'(src|href)="https?:').hasMatch(html), isFalse,
        reason: 'the 404 obeys the app’s zero-external-requests rule');
  });

  test('the deploy ships the security headers', () {
    expect(content, contains('X-Frame-Options: DENY'),
        reason: 'no other site may frame the planner (clickjacking)');
    expect(content, contains('X-Content-Type-Options: nosniff'),
        reason: 'the browser must never guess a file into a script');
    expect(content, contains('Strict-Transport-Security: max-age=2592000'),
        reason: 'HSTS keeps visitors on HTTPS (audit finding 3); start at 30 '
            'days and raise once the domain is settled');
    expect(content, contains('Content-Security-Policy:'),
        reason: 'the content policy is the real enforcement');
  });

  test('the CSP allows the app and its one outbound call, nothing else', () {
    final match =
        RegExp(r'Content-Security-Policy:\s*(.+)').firstMatch(content);
    expect(match, isNotNull, reason: 'the policy line must exist');
    final csp = match!.group(1)!;

    expect(csp, contains("default-src 'self'"));
    expect(csp, contains("frame-ancestors 'none'"));
    expect(csp, contains("'wasm-unsafe-eval'"),
        reason: 'CanvasKit is WebAssembly: without permission to compile it '
            'the deployed app renders nothing (a CompileError in the console '
            'and a blank page)');
    final script = RegExp(r"script-src\s+([^;]+)").firstMatch(csp)?.group(1) ?? '';
    expect(script.contains("'unsafe-inline'"), isFalse,
        reason: 'no inline scripts — the splash script is an external file. '
            '(style-src keeps \'unsafe-inline\': the Flutter engine needs it '
            'for its hidden text-editing element, and every fetch directive '
            'being \'self\' means a style could neither load nor exfiltrate '
            'anything.)');
    expect(csp.contains('*'), isFalse,
        reason: 'no wildcard origins — the policy is an allowlist, not a sieve');

    final connect =
        RegExp(r"connect-src\s+([^;]+)").firstMatch(csp)?.group(1) ?? '';
    final external = connect
        .split(RegExp(r'\s+'))
        .where((t) => t.startsWith('http'))
        .toSet();
    expect(external, {Uri.parse(kReleasesApiUrl).origin},
        reason: 'the update check is the only call the app may make — '
            'kReleasesApiUrl says ${Uri.parse(kReleasesApiUrl).origin}');
  });
}
