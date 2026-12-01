import 'package:flutter_test/flutter_test.dart';
import 'package:asu_planner/data/content.dart';
import 'package:asu_planner/data/holidays.dart';

void main() {
  test('17 public holidays: 16 in 2027 plus Christmas 2026, no duplicates', () {
    expect(holidays.length, 17);
    final dates = holidays.map((h) => h.date).toSet();
    expect(dates.length, 17);
    expect(holidays.where((h) => h.date.year == 2027).length, 16);
    expect(holidays.where((h) => h.date.year == 2026).length, 1);
  });

  test('Ganesh Chaturthi on Sunday 5 Sep has a day in lieu on Monday 6 Sep', () {
    expect(DateTime(2027, 9, 5).weekday, DateTime.sunday);
    expect(isHoliday(DateTime(2027, 9, 5)), isTrue);
    expect(isHoliday(DateTime(2027, 9, 6)), isTrue);
  });

  test('Assumption (Sunday 15 Aug) is not on the 2027 Cabinet list', () {
    expect(isHoliday(DateTime(2027, 8, 15)), isFalse);
  });

  test('only Eid-Ul-Fitr is provisional', () {
    final p = holidays.where((h) => h.provisional).toList();
    expect(p.length, 1);
    expect(p.single.date, DateTime(2027, 3, 10));
  });

  test('December 2026 carries Christmas, and 18 Dec stays an event', () {
    expect(holidaysOn(DateTime(2026, 12, 25)).single.en, 'Christmas Day');
    expect(isHoliday(DateTime(2026, 12, 25)), isTrue);
    // World Arabic Language Day is an ASU event (gold), not a holiday.
    expect(holidaysOn(DateTime(2026, 12, 18)), isEmpty);
    expect(eventsOn(DateTime(2026, 12, 18)).single.en, 'World Arabic Language Day');
    expect(isEventDay(DateTime(2027, 12, 18)), isTrue);
    // Lookups are year-scoped: 2027 dates never leak onto 2026 pages.
    expect(holidaysOn(DateTime(2026, 12, 25)).every((h) => h.year == 2026), isTrue);
    expect(eventsOn(DateTime(2026, 12, 18)).every((e) => e.date.year == 2026), isTrue);
  });

  test('month filter is year-scoped', () {
    expect(holidaysInMonth(11).length, 2);
    expect(holidaysInMonth(6), isEmpty);
    expect(holidaysInMonth(12, year: 2026).single.en, 'Christmas Day');
    expect(holidaysInMonth(12, year: 2027).single.en, 'Christmas Day');
  });
}
