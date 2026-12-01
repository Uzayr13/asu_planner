import 'package:flutter_test/flutter_test.dart';

import 'package:asu_planner/widgets/common.dart';

/// The app opens on today (one-time) so week and day views start on the
/// current week/date; tab switches keep whatever date was browsed to.
void main() {
  test('opens on today inside the planner span', () {
    final app = AppState(now: DateTime(2027, 6, 15, 9, 30));
    expect(app.today, DateTime(2027, 6, 15), reason: 'clock normalized to a date');
    expect(app.date, DateTime(2027, 6, 15));
  });

  test('December 2026 dates open on themselves, not 1 Jan 2027', () {
    // The gap the old coverage clamp missed: 1-17 Dec 2026 is inside the
    // month/week/day reach but before the word schedule's coverage.
    final app = AppState(now: DateTime(2026, 12, 5));
    expect(app.date, DateTime(2026, 12, 5));
  });

  test('outside the span, clamps to the nearest edge', () {
    final early = AppState(now: DateTime(2026, 11, 15));
    expect(early.date, DateTime(2026, 12, 1));
    expect(early.today, DateTime(2026, 11, 15), reason: 'today stays the truth');
    expect(AppState(now: DateTime(2028, 1, 1)).date, DateTime(2027, 12, 31));
  });

  test('tab switches keep the browsed date', () {
    final app = AppState(now: DateTime(2027, 6, 15));
    app.setDate(DateTime(2027, 1, 4));
    app.show(ViewMode.week);
    expect(app.date, DateTime(2027, 1, 4), reason: 'Week opens on the browsed week');
    app.show(ViewMode.day);
    expect(app.date, DateTime(2027, 1, 4), reason: 'Day opens on the browsed date');
  });
}
