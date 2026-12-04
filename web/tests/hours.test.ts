import assert from 'node:assert/strict';
import { test } from 'node:test';
import { WEEK_DAYS } from '../src/features/branch/domain/branch-week.ts';
import {
  failureFor,
  hhmm,
  isOpenAt,
  rowsToWeek,
  weekToRows,
  type ClosureRow,
} from '../src/features/hours/domain/hours.ts';

// Cairo is UTC+2 in December, so a Cairo wall-clock time is two hours behind
// UTC. Sunday 6 December 2026 is the day the open/closed cases use.
const SUNDAY_NOON = Date.parse('2026-12-06T10:00:00Z'); // 12:00 in Cairo
const SUNDAY_LATE = Date.parse('2026-12-06T21:00:00Z'); // 23:00 in Cairo
const SUNDAY_EARLY = Date.parse('2026-12-05T23:00:00Z'); // 01:00 in Cairo

function week(openDay: string, opens: string, closes: string) {
  const days = WEEK_DAYS.map((day) => ({ ...day, closed: day.key !== openDay }));
  const target = days.find((day) => day.key === openDay);
  if (target) {
    target.closed = false;
    target.opensAt = opens;
    target.closesAt = closes;
  }
  return days;
}

const closure = (startsAt: string, endsAt: string): ClosureRow => ({
  id: 'c1',
  startsAt,
  endsAt,
  reasonAr: '',
  reasonEn: '',
});

test('rowsToWeek reads weekday 0 as Sunday and keeps the vendor order', () => {
  const rows = [
    { branchId: 'b', weekday: 0, opens: '10:00:00', closes: '22:00:00' },
    { branchId: 'b', weekday: 6, opens: '09:00:00', closes: '23:30:00' },
  ];
  const view = rowsToWeek(rows);
  assert.equal(view.days[0]?.key, 'sat');
  assert.equal(view.days[0]?.opensAt, '09:00');
  assert.equal(view.days[1]?.key, 'sun');
  assert.equal(view.days[1]?.opensAt, '10:00');
  assert.equal(view.days[1]?.closed, false);
  // a day with no row is closed, not open all day
  assert.equal(view.days[2]?.closed, true);
  assert.deepEqual(view.split, []);
});

test('rowsToWeek keeps the first window of a split day and names the day', () => {
  const rows = [
    { branchId: 'b', weekday: 1, opens: '18:00:00', closes: '23:00:00' },
    { branchId: 'b', weekday: 1, opens: '09:00:00', closes: '14:00:00' },
  ];
  const view = rowsToWeek(rows);
  const monday = view.days.find((day) => day.key === 'mon');
  assert.equal(monday?.opensAt, '09:00');
  assert.equal(monday?.closesAt, '14:00');
  assert.deepEqual(view.split, ['mon']);
});

test('weekToRows drops closed days and numbers the days the table expects', () => {
  const rows = weekToRows(week('sun', '10:00', '22:00'));
  assert.deepEqual(rows, [{ weekday: 0, opens: '10:00', closes: '22:00' }]);
  assert.equal(hhmm('07:30:00'), '07:30');
});

test('isOpenAt follows the window, including one that runs past midnight', () => {
  const sunday = week('sun', '10:00', '22:00');
  assert.equal(isOpenAt(sunday, [], SUNDAY_NOON), true);
  assert.equal(isOpenAt(sunday, [], SUNDAY_LATE), false);

  // Saturday 22:00 to 02:00 still covers 01:00 on Sunday
  const saturday = week('sat', '22:00', '02:00');
  assert.equal(isOpenAt(saturday, [], SUNDAY_EARLY), true);
});

test('isOpenAt closes the branch inside a closure and opens it after', () => {
  const sunday = week('sun', '10:00', '22:00');
  const covering = [closure('2026-12-06T00:00:00+02:00', '2026-12-07T00:00:00+02:00')];
  assert.equal(isOpenAt(sunday, covering, SUNDAY_NOON), false);
  const past = [closure('2026-12-05T00:00:00+02:00', '2026-12-06T00:00:00+02:00')];
  assert.equal(isOpenAt(sunday, past, SUNDAY_NOON), true);
});

test('an empty week is never open', () => {
  const closed = WEEK_DAYS.map((day) => ({ ...day, closed: true }));
  assert.equal(isOpenAt(closed, [], SUNDAY_NOON), false);
});

test('failureFor reads the code the database function raised', () => {
  assert.equal(failureFor('set_branch_hours:not_your_branch'), 'notAllowed');
  assert.equal(failureFor('set_branch_hours:invalid_hours'), 'invalidHours');
  assert.equal(failureFor('branch_closure:invalid_window'), 'invalidWindow');
  assert.equal(failureFor('branch_closure:closure_too_long'), 'closureTooLong');
  assert.equal(failureFor('some other failure'), 'failed');
  assert.equal(failureFor(undefined), 'failed');
});
