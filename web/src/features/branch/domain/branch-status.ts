// Copy that needs the reader's language, on top of the week in branch-week.ts.
import type { Locale } from '@/i18n';
import { toLocaleDigits } from '../../../lib/format.ts';

export * from './branch-week.ts';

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
