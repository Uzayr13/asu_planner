import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:asu_planner/update_check_io.dart';

/// `web/_headers` rides along in every deploy and pins the site's security
/// policy. The critical line is the Content-Security-Policy: it must allow
/// exactly the app itself and its one known outbound call — the update check
/// to GitHub's releases API — and nothing else. If the update-check URL ever
/// moves, this test fails until the policy is updated too, and any accidental
/// extra origin in `connect-src` fails it as well.
void main() {
  final content = File('web/_headers').readAsStringSync();

  test('the deploy ships the security headers', () {
    expect(content, contains('X-Frame-Options: DENY'),
        reason: 'no other site may frame the planner (clickjacking)');
    expect(content, contains('X-Content-Type-Options: nosniff'),
        reason: 'the browser must never guess a file into a script');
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
