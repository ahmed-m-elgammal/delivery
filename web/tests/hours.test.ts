import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { WEEK_DAYS } from '../src/features/branch/domain/branch-week.ts';
import { formatHour } from '../src/features/branch/domain/branch-status.ts';
import { statusFor } from '../src/features/hours/domain/hours-status.ts';
import { arHours } from '../src/i18n/ar-hours.ts';
import { enHours } from '../src/i18n/en-hours.ts';
import { ar } from '../src/i18n/ar.ts';
import { en } from '../src/i18n/en.ts';
import {
  failureFor,
  hhmm,
  isOpenAt,
  rowsToWeek,
  weekSaveBlocker,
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

test('a week with every day off cannot be saved, and says why', () => {
  // the save sends one row per open day, so this week sends nothing at all:
  // the branch would be closed every minute while the screen said "saved"
  const allOff = WEEK_DAYS.map((day) => ({ ...day, closed: true }));
  assert.equal(weekToRows(allOff).length, 0);
  assert.equal(weekSaveBlocker(allOff), 'emptyWeek');

  // one day on is a week, and a full one is too
  assert.equal(weekSaveBlocker(week('mon', '09:00', '23:00')), null);
  assert.equal(
    weekSaveBlocker(WEEK_DAYS.map((day) => ({ ...day, closed: false, opensAt: '00:00', closesAt: '00:00' }))),
    null,
  );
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

// The same saved week has to read the same in both languages. The screenshots
// once looked like they disagreed (2:00 AM in English, 3:00 in Arabic, open in
// one and closed in the other), which is the failure this pins down: a vendor
// who opens an hour late or closes an hour early because the screen was read in
// the other language.
const ARABIC_DIGITS = '٠١٢٣٤٥٦٧٨٩';

function asEnglishClock(text: string): string {
  const digits = [...text].map((char) => {
    const index = ARABIC_DIGITS.indexOf(char);
    return index === -1 ? char : String(index);
  });
  return digits
    .join('')
    .replace(/ص/g, 'AM')
    .replace(/م/g, 'PM')
    .replace(/\s+/g, ' ')
    .trim();
}

test('every half hour reads the same clock in Arabic and in English', () => {
  for (let minutes = 0; minutes < 24 * 60; minutes += 30) {
    const value = `${String(Math.floor(minutes / 60)).padStart(2, '0')}:${String(minutes % 60).padStart(2, '0')}`;
    const english = formatHour(value, 'en');
    const arabic = asEnglishClock(formatHour(value, 'ar'));
    assert.equal(arabic, english, `${value} reads ${arabic} in Arabic and ${english} in English`);
  }
});

test('the status card picks the same line in both dictionaries', () => {
  const cases: { input: Parameters<typeof statusFor>[0]; action: string }[] = [
    { input: { isOpen: true, closedByClosure: false, paused: false }, action: 'close' },
    { input: { isOpen: true, closedByClosure: false, paused: true }, action: 'close' },
    { input: { isOpen: false, closedByClosure: true, paused: false }, action: 'reopen' },
    { input: { isOpen: false, closedByClosure: false, paused: false }, action: 'none' },
  ];
  for (const { input, action } of cases) {
    const view = statusFor(input);
    assert.equal(view.action, action);
    // both languages carry every line the card can show, so a missing key can
    // never fall back to the other locale's words
    for (const key of [view.textKey, view.hintKey]) {
      assert.ok(enHours[key], `en is missing ${key}`);
      assert.ok(arHours[key], `ar is missing ${key}`);
    }
    assert.ok(en[view.pillKey], `en is missing ${view.pillKey}`);
    assert.ok(ar[view.pillKey], `ar is missing ${view.pillKey}`);
  }
  // and the two states never read the same, in either language
  const open = statusFor({ isOpen: true, closedByClosure: false, paused: false });
  const closed = statusFor({ isOpen: false, closedByClosure: false, paused: false });
  assert.notEqual(enHours[open.textKey], enHours[closed.textKey]);
  assert.notEqual(arHours[open.textKey], arHours[closed.textKey]);
});

test('one week and one closure give one answer, whatever the language', () => {
  const sunday = week('sun', '10:00', '22:00');
  const closure: ClosureRow[] = [
    { id: 'c', startsAt: '2026-12-06T00:00:00+02:00', endsAt: '2026-12-07T00:00:00+02:00', reasonAr: '', reasonEn: '' },
  ];
  const open = statusFor({ isOpen: isOpenAt(sunday, [], SUNDAY_NOON), closedByClosure: false, paused: false });
  const shut = statusFor({
    isOpen: isOpenAt(sunday, closure, SUNDAY_NOON),
    closedByClosure: true,
    paused: false,
  });
  assert.equal(open.textKey, 'hours.openNow');
  assert.equal(shut.textKey, 'hours.closedNow');
  assert.equal(open.action, 'close');
  assert.equal(shut.action, 'reopen');
});

test('the pause is one state with one clock, not a line per screen', () => {
  const open = statusFor({ isOpen: true, closedByClosure: false, paused: false });
  const paused = statusFor({ isOpen: true, closedByClosure: false, paused: true });
  // the card names the state; the top bar is the one place that prints when
  // the pause ends, so the card's line carries no time to disagree with it
  assert.notEqual(paused.textKey, open.textKey);
  assert.ok(!enHours[paused.textKey].includes('{time}'));
  assert.ok(!arHours[paused.textKey].includes('{time}'));
});

test('nothing on the bar pauses for a length the vendor did not pick', () => {
  // the bar used to hold a switch that paused for BUSY_PAUSE_CHOICE (one hour)
  // without saying so; the durations belong to the card, and the bar's menu
  // offers the same three, so this reads the component rather than a copy
  const bar = readFileSync('src/features/session/presentation/components/VendorTopBar.tsx', 'utf8');
  assert.ok(bar.includes('PAUSE_CHOICES'), 'the bar offers the shared durations');
  assert.ok(!bar.includes('BUSY_PAUSE_CHOICE'), 'no control may pick a duration by itself');
  assert.ok(!bar.includes('<Toggle'), 'the pause is not a switch any more');
});
