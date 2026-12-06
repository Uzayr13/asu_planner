import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// The project's external links, in one place.
///
/// `releases/latest/download/<asset>` always resolves to the newest release,
/// so these links never rot as long as the CI release job keeps publishing.
const String kRepoUrl = 'https://github.com/Uzayr13/asu_planner';
const String kAndroidApkUrl =
    '$kRepoUrl/releases/latest/download/app-release.apk';
const String kWindowsZipUrl = '$kRepoUrl/releases/latest/download/windows.zip';

/// Open [url] in a new tab; a failure is reported with the app's SnackBar idiom.
///
/// The messenger is captured before the await: `launchUrl` hands control to
/// the browser, and the calling context may not be mounted when it returns.
/// `launchUrl` can also *throw* (a device with no browser handler) — that is
/// the same failure with the same message, not an unhandled async error.
Future<void> openExternalLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  bool ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
  } catch (_) {
    ok = false;
  }
  if (!context.mounted) return;
  if (!ok) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('Could not open the link · تعذر فتح الرابط'),
        duration: Duration(seconds: 2),
      ));
  }
}
