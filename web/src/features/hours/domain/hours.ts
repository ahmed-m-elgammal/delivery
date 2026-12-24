// The branch week as the dashboard writes it.
//
// branch_hours stores one row per opening window, with weekday 0 = Sunday
// (migration 0042, the same numbering vendor_is_open reads in 0034). The screen
// shows one window per day. A branch that trades in two shifts keeps both rows
// in the table, and the screen says so instead of quietly merging them: what a
// save would replace is visible before it happens.
//
// Opening and closing are Cairo wall-clock times, whatever clock the device
// runs on, and a closing time earlier than the opening time runs past midnight,
// the way 0034 already reads it.

import {
  BRANCH_TIME_ZONE,
  WEEK_DAYS,
  cairoOffsetMs,
  type DayHours,
  type DayKey,
} from '../../branch/domain/branch-week.ts';

/** branch_hours.weekday for each day of the vendor's week. */
export const WEEKDAY_BY_DAY: Record<DayKey, number> = {
  sun: 0,
  mon: 1,
  tue: 2,
  wed: 3,
  thu: 4,
  fri: 5,
  sat: 6,
};

const DAY_BY_WEEKDAY: Record<number, DayKey> = {
  0: 'sun',
  1: 'mon',
  2: 'tue',
  3: 'wed',
  4: 'thu',
  5: 'fri',
  6: 'sat',
};

/** One row of branch_hours as the dashboard reads it. */
export interface HoursRow {
  branchId: string;
  weekday: number;
  /** 'HH:MM:SS' as Postgres returns a time. */
  opens: string;
  closes: string;
}

/** One row of branch_closures. The reason is the vendor's own words. */
export interface ClosureRow {
  id: string;
  startsAt: string;
  endsAt: string;
  reasonAr: string;
  reasonEn: string;
}

export interface WeekView {
  days: DayHours[];
  /** Days the table holds more than one window for. A save replaces them. */
  split: DayKey[];
}

export type HoursFailure =
  | 'notAllowed'
  | 'notSignedIn'
  | 'branchNotFound'
  | 'invalidHours'
  | 'tooManyRows'
  | 'duplicateRow'
  | 'invalidWindow'
  | 'closureTooLong'
  | 'invalidReason'
  | 'tooManyClosures'
  | 'closureNotFound'
  | 'emptyWeek'
  | 'failed';

/** The codes the functions in 0042 raise, as the screen names them. */
const FAILURE_BY_CODE: Record<string, HoursFailure> = {
  not_signed_in: 'notSignedIn',
  not_your_branch: 'notAllowed',
  branch_not_found: 'branchNotFound',
  invalid_hours: 'invalidHours',
  too_many_rows: 'tooManyRows',
  duplicate_row: 'duplicateRow',
  invalid_window: 'invalidWindow',
  closure_too_long: 'closureTooLong',
  invalid_reason: 'invalidReason',
  too_many_closures: 'tooManyClosures',
  closure_not_found: 'closureNotFound',
};

/** 'set_branch_hours:invalid_hours' becomes a code the screen localizes. */
export function failureFor(message: string | undefined): HoursFailure {
  const code = (message ?? '').split(':')[1]?.trim();
  return (code && FAILURE_BY_CODE[code]) || 'failed';
}

/** 'HH:MM:SS' as the pickers hold it. */
export function hhmm(value: string): string {
  return value.slice(0, 5);
}

/** The week the table holds, in the vendor's own order (Saturday first). */
export function rowsToWeek(rows: HoursRow[]): WeekView {
  const split: DayKey[] = [];
  const days = WEEK_DAYS.map((base) => {
    const windows = rows
      .filter((row) => DAY_BY_WEEKDAY[row.weekday] === base.key)
      .sort((a, b) => a.opens.localeCompare(b.opens));
    if (windows.length === 0) return { ...base, closed: true };
    if (windows.length > 1) split.push(base.key);
    const first = windows[0];
    return { ...base, opensAt: hhmm(first.opens), closesAt: hhmm(first.closes), closed: false };
  });
  return { days, split };
}

/** The rows a save sends: one window per day that is open. */
export function weekToRows(days: DayHours[]): { weekday: number; opens: string; closes: string }[] {
  return days
    .filter((day) => !day.closed)
    .map((day) => ({
      weekday: WEEKDAY_BY_DAY[day.key],
      opens: day.opensAt,
      closes: day.closesAt,
    }));
}

/**
 * Why this week cannot be saved, or null when it can.
 *
 * A week with every day switched off saves nothing: the save sends one row per
 * open day, so it sends an empty list, and the branch is then closed every
 * minute of every day while the screen says the week was saved. A shop that
 * never opens is not a week, it is a holiday (a closure, which ends by itself)
 * or a suspension (the vendor's status), so the screen refuses it here and says
 * which of the two to use instead.
 */
export function weekSaveBlocker(days: DayHours[]): HoursFailure | null {
  return weekToRows(days).length === 0 ? 'emptyWeek' : null;
}

/** A calendar day in Cairo as 'YYYY-MM-DD'. */
export function cairoDayIso(atMs: number): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: BRANCH_TIME_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date(atMs));
}

/** Shift a 'YYYY-MM-DD' day by whole days. */
export function addDays(dayIso: string, days: number): string {
  const [year, month, day] = dayIso.split('-').map(Number);
  const shifted = new Date(Date.UTC(year, month - 1, day + days));
  return shifted.toISOString().slice(0, 10);
}

/** The instant a Cairo wall-clock time on a Cairo day falls on. */
export function cairoInstant(dayIso: string, clock: string): number {
  const [year, month, day] = dayIso.split('-').map(Number);
  const [hours, minutes] = clock.split(':').map(Number);
  const wall = Date.UTC(year, month - 1, day, hours, minutes);
  // Two passes, like the pause helper: the offset that applies is the one at
  // the instant, not the one a day earlier.
  return wall - cairoOffsetMs(new Date(wall - cairoOffsetMs(new Date(wall))));
}

/** Start of a Cairo day, and the start of the day after it. */
export function cairoDayStart(dayIso: string): number {
  return cairoInstant(dayIso, '00:00');
}

function windowEnd(day: DayHours, dayIso: string): number {
  const start = cairoInstant(dayIso, day.opensAt);
  const end = cairoInstant(dayIso, day.closesAt);
  // A closing time earlier than the opening time runs past midnight.
  return end > start ? end : end + 24 * 60 * 60 * 1000;
}

function windowCovers(day: DayHours, dayIso: string, atMs: number): boolean {
  if (day.closed) return false;
  const start = cairoInstant(dayIso, day.opensAt);
  return atMs >= start && atMs < windowEnd(day, dayIso);
}

/** A closure covers an instant when it starts at or before it and ends after. */
export function closureCovers(closures: ClosureRow[], atMs: number): boolean {
  return closures.some(
    (closure) =>
      new Date(closure.startsAt).getTime() <= atMs && atMs < new Date(closure.endsAt).getTime(),
  );
}

function dayFor(dayIso: string): DayKey | null {
  const weekday = new Intl.DateTimeFormat('en-GB', {
    timeZone: BRANCH_TIME_ZONE,
    weekday: 'short',
  }).format(new Date(cairoInstant(dayIso, '12:00')));
  const byName: Record<string, DayKey> = {
    Sun: 'sun',
    Mon: 'mon',
    Tue: 'tue',
    Wed: 'wed',
    Thu: 'thu',
    Fri: 'fri',
    Sat: 'sat',
  };
  return byName[weekday] ?? null;
}

/**
 * Is the branch taking orders at this instant: inside one of its windows and
 * not inside a closure. The same rule vendor_is_open applies on the server, so
 * the dashboard does not show a branch as open when place_order refuses it.
 */
export function isOpenAt(days: DayHours[], closures: ClosureRow[], atMs: number): boolean {
  if (closureCovers(closures, atMs)) return false;
  const today = cairoDayIso(atMs);
  const todayKey = dayFor(today);
  const yesterday = addDays(today, -1);
  const yesterdayKey = dayFor(yesterday);
  const todayWindow = days.find((day) => day.key === todayKey);
  if (todayWindow && windowCovers(todayWindow, today, atMs)) return true;
  // yesterday's window can still be running after midnight
  const yesterdayWindow = days.find((day) => day.key === yesterdayKey);
  if (yesterdayWindow && yesterdayWindow.closesAt <= yesterdayWindow.opensAt) {
    return windowCovers(yesterdayWindow, yesterday, atMs);
  }
  return false;
}

/** When the window that is open now ends, or null when nothing is open. */
export function currentWindowEndAt(
  days: DayHours[],
  closures: ClosureRow[],
  atMs: number,
): number | null {
  if (!isOpenAt(days, closures, atMs)) return null;
  const today = cairoDayIso(atMs);
  const todayWindow = days.find((day) => day.key === dayFor(today));
  if (todayWindow && windowCovers(todayWindow, today, atMs)) return windowEnd(todayWindow, today);
  const yesterday = addDays(today, -1);
  const yesterdayWindow = days.find((day) => day.key === dayFor(yesterday));
  if (yesterdayWindow) return windowEnd(yesterdayWindow, yesterday);
  return null;
}
