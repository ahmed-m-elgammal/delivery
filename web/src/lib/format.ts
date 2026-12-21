// Shared formatters (AGENTS.md rule 2): no component stringifies a number,
// a price or a time itself. Mirrors the app's AppNumberFormat: money arrives
// as integer piasters. Every number shows Western digits 0-9 in English and
// Arabic alike (Ali's decision): money, counts, minutes, dates, times, percents.
import type { Locale } from '@/i18n';

const ARABIC_INDIC_ZERO = 0x0660;
const EXTENDED_ARABIC_INDIC_ZERO = 0x06f0;

/**
 * The one place digits are decided. Turns Arabic-Indic and Persian digits (and
 * the Arabic decimal and thousands marks) into 0-9 . , so text typed or
 * produced by Intl in Arabic reads the same as everything else.
 */
export function westernDigits(text: string): string {
  return text
    .replace(/[\u0660-\u0669]/g, (d) => String(d.charCodeAt(0) - ARABIC_INDIC_ZERO))
    .replace(/[\u06f0-\u06f9]/g, (d) => String(d.charCodeAt(0) - EXTENDED_ARABIC_INDIC_ZERO))
    .replace(/\u066b/g, '.')
    .replace(/\u066c/g, ',');
}

/** Kept for existing callers: the locale no longer changes the digits. */
export function toLocaleDigits(text: string, _locale?: Locale): string {
  return westernDigits(text);
}

/** Integer counts: quantities, badge counts, minute values. */
export function formatCount(value: number, locale: Locale): string {
  return toLocaleDigits(String(Math.round(value)), locale);
}

function groupThousands(digits: string): string {
  return digits.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}

/** Money in EGP from integer piasters. Whole pounds show no decimals. */
export function formatAmountFromPiasters(piasters: number, locale: Locale): string {
  const sign = piasters < 0 ? '-' : '';
  const abs = Math.abs(Math.round(piasters));
  const pounds = Math.floor(abs / 100);
  const remainder = abs % 100;
  const grouped = groupThousands(String(pounds));
  const text =
    remainder === 0 ? `${sign}${grouped}` : `${sign}${grouped}.${String(remainder).padStart(2, '0')}`;
  return text;
}

/**
 * Money as one string: the amount from piasters, then the localized unit.
 * Every screen composes money through here (AGENTS.md rule 2), so the same
 * amount cannot read one way on settlements and another on growth. The unit
 * comes from the dictionaries (`common.egp`), never from a call site.
 */
export function formatMoney(piasters: number, locale: Locale, unit: string): string {
  return `${formatAmountFromPiasters(piasters, locale)} ${unit}`;
}

/** m:ss countdown, e.g. 0:48. */
export function formatCountdown(totalSeconds: number, locale: Locale): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const minutes = Math.floor(safe / 60);
  const seconds = safe % 60;
  return toLocaleDigits(`${minutes}:${String(seconds).padStart(2, '0')}`, locale);
}

/** Wall-clock time of day for timestamps on cards, e.g. 8:04 PM / 8:04 م. */
export function formatClock(isoTimestamp: string, locale: Locale): string {
  const date = new Date(isoTimestamp);
  const hours24 = date.getHours();
  const minutes = String(date.getMinutes()).padStart(2, '0');
  const suffix = hours24 < 12 ? (locale === 'ar' ? 'ص' : 'AM') : locale === 'ar' ? 'م' : 'PM';
  const hours12 = hours24 % 12 === 0 ? 12 : hours24 % 12;
  return `${toLocaleDigits(`${hours12}:${minutes}`, locale)} ${suffix}`;
}

/**
 * A moment as a person reads it: the clock when it was today, and the day before
 * it when it was not. A bare clock on something from two days ago reads as if it
 * just happened, which on a delivery report is the one thing the row must not
 * say.
 */
export function formatDayAndClock(iso: string, locale: Locale, now: Date = new Date()): string {
  const day = localDay(iso);
  const today = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(
    now.getDate(),
  ).padStart(2, '0')}`;
  const clock = formatClock(iso, locale);
  return day === today ? clock : `${formatDayInWords(day, locale)} ${clock}`;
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

const AR_MONTHS = [
  'يناير', 'فبراير', 'مارس',
  'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر',
  'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/**
 * A day written in words in both languages: "7 Dec 2026", "7 ديسمبر 2026".
 * A picked day shown this way cannot be read as 12 July when it means 7 Dec,
 * whatever the browser's own date field decides to print.
 */
export function formatDayInWords(isoDay: string, locale: Locale): string {
  const [year, month, day] = isoDay.split('-');
  if (!year || !month || !day) return isoDay;
  const names = locale === 'ar' ? AR_MONTHS : EN_MONTHS;
  const monthName = names[Number(month) - 1];
  if (!monthName) return isoDay;
  return toLocaleDigits(`${Number(day)} ${monthName} ${year}`, locale);
}

/**
 * A localized date from an ISO day. Arabic reads 31-01-2027; English carries a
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
  extra: Record<string, string | number> = {},
): string {
  const digits = formatCount(count, locale);
  const vars = { ...extra, count: digits };
  if (locale === 'ar') {
    if (count === 1) return t(keys.one, vars);
    if (count === 2) return t(keys.two, vars);
    if (count >= 3 && count <= 10) return t(keys.few, vars);
    return t(keys.many, vars);
  }
  return t(count === 1 ? keys.one : keys.many, vars);
}

/** A calendar day from 'YYYY-MM-DD', e.g. 7 Jan / 7 يناير (Western digits in both). */
export function formatDay(dayIso: string, locale: Locale): string {
  const [year, month, day] = dayIso.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day, 12));
  return new Intl.DateTimeFormat(locale === 'ar' ? 'ar-EG-u-nu-latn' : 'en-GB', {
    day: 'numeric',
    month: 'short',
    timeZone: 'UTC',
  }).format(date);
}

/**
 * A moment as a person reads it: the clock when it was today, and the day before
 * it when it was not. A bare clock on something from two days ago reads as if it
 * just happened, which on a refund or a withdrawal is the one thing the row must
 * not say.
 */
export function formatDayAndClock(iso: string, locale: Locale, now: Date = new Date()): string {
  const day = localDay(iso);
  const today = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(
    now.getDate(),
  ).padStart(2, '0')}`;
  const clock = formatClock(iso, locale);
  return day === today ? clock : `${formatDayInWords(day, locale)} ${clock}`;
}

/** A decimal that keeps its fraction (22.5, 1.3), without grouping: for settings like 1.3x or 12.5 km. */
export function formatDecimal(value: number, locale: Locale): string {
  return toLocaleDigits(String(value), locale);
}

/**
 * The local calendar day of a timestamp, as 'YYYY-MM-DD', for formatDate. A date
 * sliced out of a UTC string can land on the wrong day for anyone east or west
 * of Greenwich, so a screen that shows a day asks for it here.
 */
export function localDay(iso: string): string {
  const date = new Date(iso);
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${date.getFullYear()}-${month}-${day}`;
}
