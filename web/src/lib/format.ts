// Shared formatters (AGENTS.md rule 2): no component stringifies a number,
// a price or a time itself. Mirrors the app's AppNumberFormat: money arrives
// as integer piasters, Arabic locales get Arabic-Indic digits.
import type { Locale } from '@/i18n';

const ARABIC_DIGITS = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

export function toLocaleDigits(text: string, locale: Locale): string {
  if (locale !== 'ar') return text;
  return text.replace(/[0-9]/g, (digit) => ARABIC_DIGITS[Number(digit)] ?? digit);
}

/** Integer counts: quantities, badge counts, minute values. */
export function formatCount(value: number, locale: Locale): string {
  return toLocaleDigits(String(Math.round(value)), locale);
}

function groupThousands(digits: string, locale: Locale): string {
  const separator = locale === 'ar' ? '\u066C' : ',';
  return digits.replace(/\B(?=(\d{3})+(?!\d))/g, separator);
}

/** Money in EGP from integer piasters. Whole pounds show no decimals. */
export function formatAmountFromPiasters(piasters: number, locale: Locale): string {
  const sign = piasters < 0 ? '-' : '';
  const abs = Math.abs(Math.round(piasters));
  const pounds = Math.floor(abs / 100);
  const remainder = abs % 100;
  const grouped = groupThousands(String(pounds), locale);
  const text =
    remainder === 0 ? `${sign}${grouped}` : `${sign}${grouped}.${String(remainder).padStart(2, '0')}`;
  return toLocaleDigits(text, locale);
}

/** m:ss countdown, e.g. 0:48 (٠:٤٨ in Arabic). */
export function formatCountdown(totalSeconds: number, locale: Locale): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const minutes = Math.floor(safe / 60);
  const seconds = safe % 60;
  return toLocaleDigits(`${minutes}:${String(seconds).padStart(2, '0')}`, locale);
}

/** Wall-clock time of day for timestamps on cards, e.g. 8:04 PM / ٨:٠٤ م. */
export function formatClock(isoTimestamp: string, locale: Locale): string {
  const date = new Date(isoTimestamp);
  const hours24 = date.getHours();
  const minutes = String(date.getMinutes()).padStart(2, '0');
  const suffix = hours24 < 12 ? (locale === 'ar' ? 'ص' : 'AM') : locale === 'ar' ? 'م' : 'PM';
  const hours12 = hours24 % 12 === 0 ? 12 : hours24 % 12;
  return `${toLocaleDigits(`${hours12}:${minutes}`, locale)} ${suffix}`;
}

/** "assigned 3 min ago" style minute gaps. */
export function minutesSince(isoTimestamp: string, nowMs: number): number {
  return Math.max(0, Math.round((nowMs - new Date(isoTimestamp).getTime()) / 60000));
}

/** Item count line: Arabic plural forms differ from the English ones. */
export function formatItemsLabel(
  count: number,
  locale: Locale,
  t: (key: string, vars?: Record<string, string | number>) => string,
): string {
  return formatPlural(count, locale, t, {
    one: 'order.items.one',
    two: 'order.items.two',
    few: 'order.items.few',
    many: 'order.items.many',
  });
}

const EN_MONTHS = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/**
 * A localized date from an ISO day. Arabic reads ٣١-٠١-٢٠٢٧; English carries a
 * month name, 31 Jan 2027, so a day-first number cannot be read two ways.
 */
export function formatDate(isoDay: string, locale: Locale): string {
  const [year, month, day] = isoDay.split('-');
  if (!year || !month || !day) return isoDay;
  if (locale === 'en') {
    const monthName = EN_MONTHS[Number(month) - 1];
    if (monthName) return `${Number(day)} ${monthName} ${year}`;
  }
  return toLocaleDigits(`${day}-${month}-${year}`, locale);
}

/**
 * Counts with the right plural form. Arabic has one, two, a few (3-10) and
 * many; English only has one and many.
 */
export function formatPlural(
  count: number,
  locale: Locale,
  t: (key: string, vars?: Record<string, string | number>) => string,
  keys: { one: string; two: string; few: string; many: string },
): string {
  const digits = formatCount(count, locale);
  if (locale === 'ar') {
    if (count === 1) return t(keys.one);
    if (count === 2) return t(keys.two);
    if (count >= 3 && count <= 10) return t(keys.few, { count: digits });
    return t(keys.many, { count: digits });
  }
  return t(count === 1 ? keys.one : keys.many, { count: digits });
}

/** A calendar day from 'YYYY-MM-DD', e.g. 7 Jan / ٧ يناير. */
export function formatDay(dayIso: string, locale: Locale): string {
  const [year, month, day] = dayIso.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day, 12));
  return new Intl.DateTimeFormat(locale === 'ar' ? 'ar-EG' : 'en-GB', {
    day: 'numeric',
    month: 'short',
    timeZone: 'UTC',
  }).format(date);
}
