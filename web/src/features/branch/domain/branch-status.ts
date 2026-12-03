// One place for "is this branch taking orders". The shell, the hours screen
// and the orders board all read the same state, so a pause shows up everywhere
// at once instead of living inside one screen.
//
// Opening hours and the open switch are settings rows (AGENTS.md rule 5) and
// the pause is a branch flag written through the API; the values here are local
// state for the review build.
import type { Locale } from '@/i18n';
import { toLocaleDigits } from '@/lib/format';

export type DayKey = 'sat' | 'sun' | 'mon' | 'tue' | 'wed' | 'thu' | 'fri';

export interface DayHours {
  key: DayKey;
  labelKey: string;
  /** 'HH:MM' on a 24-hour clock. */
  opensAt: string;
  /** 'HH:MM'. Earlier than opensAt means the day runs past midnight. */
  closesAt: string;
  closed: boolean;
}

/** The branch's week, starting on Saturday the way an Egyptian week does. */
export const WEEK_DAYS: DayHours[] = [
  { key: 'sat', labelKey: 'hours.day.sat', opensAt: '10:00', closesAt: '02:00', closed: false },
  { key: 'sun', labelKey: 'hours.day.sun', opensAt: '10:00', closesAt: '02:00', closed: false },
  { key: 'mon', labelKey: 'hours.day.mon', opensAt: '10:00', closesAt: '02:00', closed: false },
  { key: 'tue', labelKey: 'hours.day.tue', opensAt: '10:00', closesAt: '02:00', closed: false },
  { key: 'wed', labelKey: 'hours.day.wed', opensAt: '10:00', closesAt: '02:00', closed: false },
  { key: 'thu', labelKey: 'hours.day.thu', opensAt: '10:00', closesAt: '03:00', closed: false },
  { key: 'fri', labelKey: 'hours.day.fri', opensAt: '13:00', closesAt: '03:00', closed: false },
];

export interface PauseChoice {
  key: string;
  /** Minutes to pause for. Zero means "until the branch closes today". */
  minutes: number;
  labelKey: string;
}

export const PAUSE_CHOICES: PauseChoice[] = [
  { key: 'thirty', minutes: 30, labelKey: 'hours.pause30' },
  { key: 'hour', minutes: 60, labelKey: 'hours.pause60' },
  { key: 'today', minutes: 0, labelKey: 'hours.pauseToday' },
];

/** The busy switch in the top bar pauses for this long. */
export const BUSY_PAUSE_CHOICE = PAUSE_CHOICES[1];

/**
 * Branch hours are Cairo hours, whatever clock the device happens to run on.
 * The dashboard must not print a time an hour off because the phone is set to
 * another zone.
 */
export const BRANCH_TIME_ZONE = 'Africa/Cairo';

/** Half-hour steps across a day, for the time pickers. */
export function timeOptions(): string[] {
  const options: string[] = [];
  for (let minutes = 0; minutes < 24 * 60; minutes += 30) {
    const hours = String(Math.floor(minutes / 60)).padStart(2, '0');
    const rest = String(minutes % 60).padStart(2, '0');
    options.push(`${hours}:${rest}`);
  }
  return options;
}

/** 'HH:MM' as the vendor reads a clock: ١٠:٠٠ ص / 10:00 AM. */
export function formatHour(value: string, locale: Locale): string {
  const [hoursRaw, minutes] = value.split(':');
  const hours = Number(hoursRaw);
  const isMorning = hours < 12;
  const twelve = hours % 12 === 0 ? 12 : hours % 12;
  const clock = toLocaleDigits(`${twelve}:${minutes}`, locale);
  const suffix = locale === 'ar' ? (isMorning ? 'ص' : 'م') : isMorning ? 'AM' : 'PM';
  return `${clock} ${suffix}`;
}

/** Index into WEEK_DAYS for the day it is right now in Cairo. */
export function branchDayIndex(now: Date): number {
  const weekday = new Intl.DateTimeFormat('en-GB', {
    timeZone: BRANCH_TIME_ZONE,
    weekday: 'short',
  }).format(now);
  const keyByWeekday: Record<string, DayKey> = {
    Sun: 'sun',
    Mon: 'mon',
    Tue: 'tue',
    Wed: 'wed',
    Thu: 'thu',
    Fri: 'fri',
    Sat: 'sat',
  };
  const key = keyByWeekday[weekday] ?? 'sat';
  const index = WEEK_DAYS.findIndex((day) => day.key === key);
  return index === -1 ? 0 : index;
}

/** The wall clock in Cairo as 'HH:MM'. */
export function branchClock(date: Date): string {
  return new Intl.DateTimeFormat('en-GB', {
    timeZone: BRANCH_TIME_ZONE,
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).format(date);
}

/** How far Cairo is from UTC at a given instant, in milliseconds. */
function cairoOffsetMs(date: Date): number {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone: BRANCH_TIME_ZONE,
    hour12: false,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  })
    .formatToParts(date)
    .reduce<Record<string, string>>((acc, part) => {
      if (part.type !== 'literal') acc[part.type] = part.value;
      return acc;
    }, {});
  const asUtc = Date.UTC(
    Number(parts.year),
    Number(parts.month) - 1,
    Number(parts.day),
    Number(parts.hour) % 24,
    Number(parts.minute),
    Number(parts.second),
  );
  return asUtc - date.getTime();
}

/** The instant today's closing time falls on in Cairo, or tomorrow's if it passed. */
function cairoCloseInstant(nowMs: number, days: DayHours[]): number {
  const now = new Date(nowMs);
  const today = days[branchDayIndex(now)] ?? days[0];
  const [hours, minutes] = today.closesAt.split(':').map(Number);
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: BRANCH_TIME_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  })
    .format(now)
    .split('-')
    .map(Number);
  const wall = Date.UTC(parts[0], parts[1] - 1, parts[2], hours, minutes);
  // Two passes: the offset that applies is the one at the closing instant, not
  // the one now, so a pause that spans a Cairo DST change still lands right.
  let instant = wall - cairoOffsetMs(now);
  instant = wall - cairoOffsetMs(new Date(instant));
  // A closing time earlier than opening time runs past midnight.
  if (instant <= nowMs) instant += 24 * 60 * 60 * 1000;
  return instant;
}

/**
 * When a pause ends, as an epoch instant. Zero minutes means "until the branch
 * closes", which may be after midnight; a positive number of minutes is simply
 * now plus that many minutes.
 */
export function pauseEndAt(minutes: number, nowMs: number, days: DayHours[]): number {
  return minutes > 0 ? nowMs + minutes * 60_000 : cairoCloseInstant(nowMs, days);
}
