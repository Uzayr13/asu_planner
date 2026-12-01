/// Calendar helpers for the planner: December 2026 through December 2027.
/// Weeks start on Monday.
library;

const planYear = 2027;
final yearStart = DateTime(planYear, 1, 1);
final yearEnd = DateTime(planYear, 12, 31);

/// The plan's coverage — the word schedule's range. Market covers the whole
/// launch month (1–31 Dec 2026; the presentation is 18 Dec), then the 2027
/// words run through the end of the year. Every date the planner can show
/// falls inside this, so a word is always in season.
final coverageStart = DateTime(2026, 12, 1);
final coverageEnd = DateTime(planYear, 12, 31);

/// True when [d] falls inside the covered period.
bool inCoverage(DateTime d) =>
    !d.isBefore(coverageStart) && !d.isAfter(coverageEnd);

/// Month page index: 0 = December 2026, 1..12 = January..December 2027.
int monthPageIndexOf(DateTime d) => d.year == 2026 ? 0 : d.month;

/// The first day of the month shown at [index] (see [monthPageIndexOf]).
DateTime monthPageDate(int index) =>
    index <= 0 ? DateTime(2026, 12, 1) : DateTime(planYear, index, 1);

/// The planner's reachable span: the December 2026 month page starts at 1 Dec
/// 2026 and the calendar runs to the end of [planYear]. Week/day paging, row
/// editability and date clamping all use this. It matches [inCoverage]: every
/// pageable day carries a word.
final plannerStart = DateTime(2026, 12, 1);
final plannerEnd = DateTime(planYear, 12, 31);

bool inPlannerSpan(DateTime d) => !d.isBefore(plannerStart) && !d.isAfter(plannerEnd);

/// Blank cells before day 1 in a Monday-first grid.
int leadingBlanks(int year, int month) => DateTime(year, month, 1).weekday - 1;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

DateTime _utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

// ---- Day pages: 396 days, index 0 = 1 Dec 2026 ----
const dayCount = 396;
DateTime dayAt(int i) => DateTime(2026, 12, 1 + i);
int dayIndex(DateTime d) => _utc(d).difference(_utc(plannerStart)).inDays;

// ---- Week pages: 57 weeks. Page 0 = Mon 30 Nov 2026 (the week containing
// 1 Dec); page 4 = Mon 28 Dec 2026 — Week 1 of 2027 (contains 1 Jan 2027).
// Days outside the planner span appear greyed out and are not editable. ----
const weekCount = 57;
DateTime weekMonday(int i) => DateTime(2026, 11, 30 + 7 * i);

/// Week [d] falls on, floor-divided: dates before the first page yield
/// negative indexes (clamped to page 0 by PagedView), never a false zero.
int weekIndex(DateTime d) {
  final diff = _utc(d).difference(DateTime.utc(2026, 11, 30)).inDays;
  return diff >= 0 ? diff ~/ 7 : -((6 - diff) ~/ 7);
}

/// The week label shown on the week pages. The four December 2026 lead-in
/// pages carry their 2026 week numbers (49..52); 2027's weeks keep 1..53 with
/// Week 1 = the week containing 1 Jan 2027 — the numbering the planner
/// printed before December became reachable.
int weekNumber(int i) => i < 4 ? 49 + i : i - 3;

DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
