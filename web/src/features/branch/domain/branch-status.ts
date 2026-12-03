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

/** When a pause ends, as a Cairo clock time. Zero minutes means today's close. */
export function pauseEndClock(minutes: number, nowMs: number, days: DayHours[]): string {
  if (minutes > 0) return branchClock(new Date(nowMs + minutes * 60_000));
  const today = days[branchDayIndex(new Date(nowMs))] ?? days[0];
  return today.closesAt;
}
