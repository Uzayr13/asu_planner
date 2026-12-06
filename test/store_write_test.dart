import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/backup/backup.dart';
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

  test('an exact restore keeps UI state — the guide must not re-show',
      () async {
    final prefs = _FakePrefs({
      'day:2027-01-01': 'old note',
      'ui:gettingStartedSeen': true,
      'ui:monthWordsCollapsed': true,
    });
    final store = Store.withPrefs(prefs);

    final ok = await store.applyAll({'day:2027-01-02': 'restored'}, exact: true);

    expect(ok, isTrue);
    expect(store.text('day:2027-01-01'), '',
        reason: 'exact means exactly what the file holds');
    expect(store.flag('ui:gettingStartedSeen'), isTrue,
        reason: 'UI state is not note data');
    expect(store.flag('ui:monthWordsCollapsed'), isTrue);
  });

  test('a failed write-up preserves the data it could not replace', () async {
    final prefs = _FakePrefs({'day:2027-01-01': 'old note'})
      ..failWrites = true;
    final store = Store.withPrefs(prefs);

    final ok = await store.applyAll({'day:2027-01-02': 'new'}, exact: true);

    expect(ok, isFalse);
    expect(store.text('day:2027-01-01'), 'old note',
        reason: 'removals must not run when the writes failed — that would '
            'destroy the data without replacing it');
  });

  test('restoreSnapshot keeps its undo when the restore cannot land',
      () async {
    final snapshotJson = encodeBackup({'day:2027-01-01': 'after'});
    final prefs = _FakePrefs(
        {'backup:snapshot': snapshotJson, 'day:2027-01-01': 'before'});
    final store = Store.withPrefs(prefs);

    prefs.failWrites = true;
    final ok = await store.restoreSnapshot();

    expect(ok, isFalse);
    expect(store.text('day:2027-01-01'), 'before');
    expect(prefs.cache['backup:snapshot'], snapshotJson,
        reason: 'the only undo must survive a failed restore');
  });

  test('type-mismatched values read as empty instead of throwing', () {
    final prefs = _FakePrefs({'note:1:0': true, 'habit:2027-01-01:0': 'text'});
    final store = Store.withPrefs(prefs);
    expect(store.text('note:1:0'), '');
    expect(store.flag('habit:2027-01-01:0'), isFalse);
  });
}

/// Cache-backed fake whose writes can be made to fail on demand.
class _FakePrefs implements SharedPreferences {
  _FakePrefs([Map<String, Object>? initial]) : cache = {...?initial};
  final Map<String, Object> cache;
  bool failWrites = false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    final args = invocation.positionalArguments;
    if (name.contains('setString') ||
        name.contains('setBool') ||
        name.contains('remove')) {
      if (failWrites) throw StateError('storage full');
      if (name.contains('remove')) {
        cache.remove(args[0] as String);
      } else {
        cache[args[0] as String] = args[1] as Object;
      }
      return Future<bool>.value(true);
    }
    if (name.contains('getKeys')) return cache.keys.toSet();
    if (name.contains('getBool')) {
      final v = cache[args[0]];
      return v is bool ? v : null;
    }
    if (name.contains('getString')) {
      final v = cache[args[0]];
      return v is String ? v : null;
    }
    if (name.endsWith('"get")')) return cache[args[0]];
    return null;
  }
}
