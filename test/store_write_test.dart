import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/store.dart';

/// Security-audit finding 1: writes must not throw at their call sites, and
/// a failure must not vanish silently. When storage is full (localStorage
/// quota on web), SharedPreferences throws inside the awaited write — the
/// store reports it once and keeps the caller running.
class _FullDisk implements SharedPreferences {
  int attempts = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('setString') ||
        name.contains('setBool') ||
        name.contains('remove')) {
      attempts++;
      throw StateError('storage full');
    }
    return null;
  }
}

void main() {
  test('a failed write is reported once and never throws', () async {
    final prefs = _FullDisk();
    final store = Store.withPrefs(prefs);
    final errors = <Object>[];
    store.onWriteError = errors.add;

    await store.setText('day:2027-01-01', 'x');
    await store.setFlag('habit:2027-01-01:0', true);
    await store.setText('day:2027-01-01', 'y');

    expect(prefs.attempts, 3, reason: 'every write still reaches storage');
    expect(errors, hasLength(1),
        reason: 'reported once per session, not once per keystroke');
    expect(errors.single, isA<StateError>());
  });

  test('a failed import keeps merging the rest', () async {
    final prefs = _FullDisk();
    final store = Store.withPrefs(prefs);
    var reports = 0;
    store.onWriteError = (_) => reports++;

    await store.applyAll({
      'day:2027-01-01': 'a',
      'flag:k': true,
      'day:2027-01-02': 'b',
    });

    expect(prefs.attempts, 3,
        reason: 'one failed key must not abandon the merge — the pre-import '
            'snapshot is the undo either way');
    expect(reports, 1);
  });
}
