import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asu_planner/store.dart';
import 'package:asu_planner/widgets/common.dart';

/// Security-audit finding: EditableBox used to fire a write per keystroke and
/// forget it. Writes could reach storage out of order, and — worse — the
/// notification from an earlier write would roll the field back to the store's
/// still-stale value mid-typing. The field now chains its writes and ignores
/// store notifications while any are in flight.
///
/// [_HoldingPrefs] reproduces the slow storage that makes the race visible:
/// every write parks until the test completes it, and completion is what
/// updates the readable value — so completing writes out of order reproduces
/// the reordering the chain exists to prevent.
class _HoldingPrefs implements SharedPreferences {
  /// When true, writes land immediately (for the external-change case).
  bool auto = false;

  final cache = <String, Object>{};
  final issued = <_PendingWrite>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    final args = invocation.positionalArguments;
    if (name.contains('setString') || name.contains('setBool')) {
      final write = _PendingWrite(args[0] as String, args[1] as Object);
      issued.add(write);
      if (auto) {
        cache[write.key] = write.value;
        write.completer.complete(true);
      }
      return write.completer.future;
    }
    if (name.contains('remove')) {
      cache.remove(args[0] as String);
      return Future<bool>.value(true);
    }
    if (name.contains('getString')) {
      final v = cache[args[0]];
      return v is String ? v : null;
    }
    if (name.contains('getBool')) {
      final v = cache[args[0]];
      return v is bool ? v : null;
    }
    return null;
  }

  /// Land a parked write: the value becomes readable, the future resolves.
  void land(int index) {
    final write = issued[index];
    cache[write.key] = write.value;
    write.completer.complete(true);
  }
}

class _PendingWrite {
  _PendingWrite(this.key, this.value);
  final String key;
  final Object value;
  final completer = Completer<bool>();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pumpBox(WidgetTester tester, Store store) async {
    await tester.pumpWidget(StoreScope(
      store: store,
      child: const MaterialApp(
          home: Scaffold(body: EditableBox(storeKey: 'day:2027-01-01'))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('rapid keystrokes reach storage in order, never clobbered',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prefs = _HoldingPrefs();
    final store = Store.withPrefs(prefs);
    await pumpBox(tester, store);

    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pump();

    expect(prefs.issued, hasLength(1),
        reason: 'the second keystroke must wait for the first to land — '
            'unserialized writes can reach storage out of order');

    // First write lands. Its notification must NOT reset the field to 'a':
    // the store is behind the controller, not different from it.
    prefs.land(0);
    await tester.pump();
    expect(store.text('day:2027-01-01'), 'a');
    expect(find.text('ab'), findsOneWidget,
        reason: 'a completed write must never roll the field back to an '
            'earlier keystroke');
    expect(find.text('a'), findsNothing);

    // The chained second write now goes out — in order.
    await tester.pump();
    expect(prefs.issued, hasLength(2));
    expect(prefs.issued[1].value, 'ab');
    prefs.land(1);
    await tester.pumpAndSettle();

    expect(store.text('day:2027-01-01'), 'ab');
    expect(find.text('ab'), findsOneWidget);
  });

  testWidgets('an external change still replaces the text once settled',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prefs = _HoldingPrefs()..auto = true;
    final store = Store.withPrefs(prefs);
    await pumpBox(tester, store);

    await tester.enterText(find.byType(TextField), 'typed');
    await tester.pumpAndSettle();

    // A backup import / snapshot restore writes the same key from outside.
    await store.applyAll({'day:2027-01-01': 'imported'});
    await tester.pumpAndSettle();

    expect(find.text('imported'), findsOneWidget,
        reason: 'the stale-reset guard must not block imports — it only '
            'ignores the store while our own writes are in flight');
    expect(find.text('typed'), findsNothing);
  });
}
