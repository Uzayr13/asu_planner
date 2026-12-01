import 'package:flutter_test/flutter_test.dart';
import 'package:asu_planner/data/calendar_math.dart';

void main() {
  test('Jan 2027 starts on Friday (4 blanks, Monday-first)', () {
    expect(leadingBlanks(2027, 1), 4);
    expect(daysInMonth(2027, 1), 31);
  });

  test('Feb 2027 has 28 days and starts on Monday', () {
    expect(daysInMonth(2027, 2), 28);
    expect(leadingBlanks(2027, 2), 0);
  });

  test('396 day pages cover Dec 2026 and all of 2027', () {
    expect(dayAt(0), DateTime(2026, 12, 1));
    expect(dayAt(dayCount - 1), DateTime(2027, 12, 31));
    expect(dayIndex(DateTime(2026, 12, 1)), 0);
    expect(dayIndex(DateTime(2027, 12, 31)), 395);
    // Before the first page: negative, floor-divided (clamped to 0 downstream).
    expect(dayIndex(DateTime(2026, 11, 30)), -1);
  });

  test('57 week pages cover Dec 2026 and all of 2027', () {
    expect(weekIndex(DateTime(2026, 12, 1)), 0);
    expect(weekIndex(DateTime(2027, 1, 1)), 4);
    expect(weekIndex(DateTime(2027, 1, 4)), 5);
    expect(weekIndex(DateTime(2027, 12, 31)), 56);
    expect(weekMonday(0), DateTime(2026, 11, 30));
    expect(weekMonday(56), DateTime(2027, 12, 27));
    // Flooring, not truncation: -8 days is two weeks back, not one.
    expect(weekIndex(DateTime(2026, 11, 29)), -1);
    expect(weekIndex(DateTime(2026, 11, 22)), -2);
  });

  test('week numbers keep 2027 numbering after the December lead-in', () {
    // Pages 0..3 are the 2026 lead-in weeks (49..52); Week 1 stays the week
    // containing 1 Jan 2027 (page 4), Week 53 the last page (56).
    expect([for (var i = 0; i < 4; i++) weekNumber(i)], [49, 50, 51, 52]);
    expect(weekNumber(4), 1);
    expect(weekNumber(56), 53);
  });

  test('the planner span brackets Dec 2026 through Dec 2027', () {
    expect(inPlannerSpan(DateTime(2026, 11, 30)), isFalse);
    expect(inPlannerSpan(DateTime(2026, 12, 1)), isTrue);
    expect(inPlannerSpan(DateTime(2027, 12, 31)), isTrue);
    expect(inPlannerSpan(DateTime(2028, 1, 1)), isFalse);
  });
}
