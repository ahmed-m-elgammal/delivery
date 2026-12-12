import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// The week on the vendor page: grouping, the 12-hour clock, and a window that
/// runs past midnight. No widget here, so the rules read on their own.
void main() {
  const sunToThu = [
    OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
    OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
    OpeningWindow(weekday: 2, opens: '09:00', closes: '23:00'),
    OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
    OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
  ];

  test('days that open the same way read as one line', () {
    final lines = hoursLines(sunToThu);
    expect(lines, hasLength(1));
    expect(lines.single.firstWeekday, 0);
    expect(lines.single.lastWeekday, 4);
    expect(lines.single.isRange, isTrue);
  });

  test('a day that opens differently starts its own line', () {
    final lines = hoursLines([
      ...sunToThu,
      const OpeningWindow(weekday: 5, opens: '14:00', closes: '23:00'),
      const OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
    ]);
    // Saturday shares the Sunday-to-Thursday hours, so the week wraps into one
    // line that runs Saturday to Thursday, and Friday stands alone
    expect(lines, hasLength(2));
    expect(lines[0].firstWeekday, 6);
    expect(lines[0].lastWeekday, 4);
    expect(lines[0].isRange, isTrue);
    expect(lines[1].firstWeekday, 5);
    expect(lines[1].isRange, isFalse);
  });

  test('a split shift stays two windows on the same day', () {
    final lines = hoursLines(const [
      OpeningWindow(weekday: 0, opens: '17:00', closes: '23:00'),
      OpeningWindow(weekday: 0, opens: '09:00', closes: '14:00'),
    ]);
    expect(lines, hasLength(1));
    // opening order, whatever order the server sent them in
    expect(lines.single.windows.map((w) => w.opens), ['09:00', '17:00']);
  });

  test('Saturday joins Sunday, because the week starts on Saturday here', () {
    // the same hours every day: one line, not two, and it runs Sat to Thu
    const everyDay = [
      OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 2, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
    ];
    final lines = hoursLines(everyDay);
    expect(lines, hasLength(1));
    expect(lines.single.firstWeekday, 6);
    expect(lines.single.lastWeekday, 4);
    expect(lines.single.isRange, isTrue);
  });

  test('a wrapped run spans every day it covers, not just its ends', () {
    // Thursday, Friday, Saturday and Sunday, all the same: the label must not
    // collapse to "Saturday - Sunday" and hide Thursday and Friday
    const four = [
      OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 5, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
    ];
    final lines = hoursLines(four);
    final covered = <int>{};
    for (final line in lines) {
      var day = line.firstWeekday;
      covered.add(day);
      while (day != line.lastWeekday) {
        day = (day + 1) % 7;
        covered.add(day);
      }
    }
    expect(covered, {4, 5, 6, 0});
    // and no line may claim a day that has no hours
    for (final line in lines) {
      var day = line.firstWeekday;
      expect(four.any((w) => w.weekday == day), isTrue);
      while (day != line.lastWeekday) {
        day = (day + 1) % 7;
        expect(four.any((w) => w.weekday == day), isTrue);
      }
    }
  });

  test('a gap in the middle is not covered by a wrapped label', () {
    // Sunday, Monday, Wednesday, Thursday, Friday and Saturday open, Tuesday
    // closed: no label may imply Tuesday
    const week = [
      OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 5, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
    ];
    final lines = hoursLines(week);
    for (final line in lines) {
      var day = line.firstWeekday;
      expect(day, isNot(2));
      while (day != line.lastWeekday) {
        day = (day + 1) % 7;
        expect(day, isNot(2));
      }
    }
  });

  test('a week open only Friday and Saturday reads as one run', () {
    final lines = hoursLines(const [
      OpeningWindow(weekday: 5, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
    ]);
    expect(lines, hasLength(1));
    expect(lines.single.firstWeekday, 5);
    expect(lines.single.lastWeekday, 6);
  });

  test('the days with no hours are named, in week order', () {
    final closed = closedWeekdays(const [
      OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 2, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
      OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
    ]);
    expect(closed, [5]);
  });

  test('a day with no hours is left out, not drawn as closed', () {
    expect(hoursLines(const []), isEmpty);
  });

  test('a window that closes before it opens runs past midnight', () {
    const late = OpeningWindow(weekday: 1, opens: '20:00', closes: '02:00');
    const normal = OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00');
    expect(late.closesAfterMidnight, isTrue);
    expect(normal.closesAfterMidnight, isFalse);
  });

  test('a window that opens and closes at once is all day', () {
    // every branch in the real-menu seed writes 00:00 to 00:00 for a shop that
    // never closes: one whole day, not a window past midnight
    const allDay = OpeningWindow(weekday: 0, opens: '00:00', closes: '00:00');
    expect(allDay.isAllDay, isTrue);
    expect(allDay.closesAfterMidnight, isFalse);
  });

  test('the clock reads in the language it is given', () {
    expect(formatWallClock('09:00', am: 'AM', pm: 'PM'), '9:00 AM');
    expect(formatWallClock('13:05', am: 'AM', pm: 'PM'), '1:05 PM');
    expect(formatWallClock('00:30', am: 'AM', pm: 'PM'), '12:30 AM');
    expect(formatWallClock('12:00', am: 'AM', pm: 'PM'), '12:00 PM');
    expect(formatWallClock('20:00', am: 'ص', pm: 'م'), '8:00 م');
    // a value the server should never send is shown as it came, not crashed on
    expect(formatWallClock('nonsense', am: 'AM', pm: 'PM'), 'nonsense');
  });

  test('an overnight window is carried onto the next day', () {
    // a shop open 20:00 to 02:00 on Saturday with nothing written for Sunday:
    // at 00:30 on Sunday it is open, because vendor_is_open (0034) reads
    // yesterday's row
    const saturday = [
      OpeningWindow(weekday: 6, opens: '20:00', closes: '02:00'),
    ];
    final week = weekWithOvernightTails(saturday);
    final sunday = week.where((w) => w.weekday == 0).toList();
    expect(sunday, hasLength(1));
    expect(sunday.single.opens, midnight);
    expect(sunday.single.closes, '02:00');
    // the tail ends inside its own day, so it carries no next-day marker
    expect(sunday.single.closesAfterMidnight, isFalse);
  });

  test('the day after an overnight window is not named closed', () {
    const saturday = [
      OpeningWindow(weekday: 6, opens: '20:00', closes: '02:00'),
    ];
    // the raw week has no Sunday row, so it used to read as closed
    expect(closedWeekdays(saturday), contains(0));
    final week = weekWithOvernightTails(saturday);
    expect(closedWeekdays(week), isNot(contains(0)));
    // the rest of the week is still shut
    expect(closedWeekdays(week), [1, 2, 3, 4, 5]);
  });

  test('the midnight boundary wraps from the last day to the first', () {
    // Friday 20:00 to 02:00 hands its tail to Saturday, the day the page's week
    // starts on, so the wrap cannot lose it
    const friday = [
      OpeningWindow(weekday: 5, opens: '20:00', closes: '02:00'),
    ];
    final week = weekWithOvernightTails(friday);
    expect(week.where((w) => w.weekday == 6).single.opens, midnight);
    expect(closedWeekdays(week), isNot(contains(6)));
  });

  test('an all-day window has no tail to carry', () {
    const allDay = [OpeningWindow(weekday: 0, opens: '00:00', closes: '00:00')];
    expect(weekWithOvernightTails(allDay), hasLength(1));
    expect(closedWeekdays(allDay), isNot(contains(0)));
  });
}
