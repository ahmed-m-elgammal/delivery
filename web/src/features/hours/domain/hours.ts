// Weekly opening hours and the "pause new orders" window for one branch.
// These are settings-table rows (AGENTS.md rule 5), never constants inside a
// screen; the values below are the branch fixture used until the settings API
// is wired.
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

/** The clock time a pause of `minutes` ends at, or the branch close when 0. */
export function pauseEndsAt(minutes: number, nowMs: number, today: DayHours): string {
  const end = new Date(nowMs + minutes * 60_000);
  if (minutes > 0) {
    return `${String(end.getHours()).padStart(2, '0')}:${String(end.getMinutes()).padStart(2, '0')}`;
  }
  return today.closesAt;
}
