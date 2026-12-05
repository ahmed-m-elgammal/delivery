// The one day field the dashboards filter bars use. A native date input prints
// its parts in the browser's own language, which put mm/dd/yyyy inside an
// Arabic screen; here the day is always typed and shown day first, the order
// formatDate already reads in Arabic (31-01-2027).
import { westernDigits } from './format.ts';

/** dd-mm-yyyy carries this many digits. */
export const DAY_DIGITS = 8;

/** Groups typed digits as dd-mm-yyyy while the person types. */
export function maskDayInput(text: string): string {
  const digits = westernDigits(text)
    .replace(/[^0-9]/g, '')
    .slice(0, DAY_DIGITS);
  return [digits.slice(0, 2), digits.slice(2, 4), digits.slice(4, DAY_DIGITS)]
    .filter((part) => part !== '')
    .join('-');
}

/** A stored ISO day (2026-12-05) as the field shows it (05-12-2026); '' stays ''. */
export function dayToField(isoDay: string): string {
  const [year, month, day] = isoDay.split('-');
  if (!year || !month || !day) return '';
  return `${day}-${month}-${year}`;
}

/** The field's text back to an ISO day, or null when it is not a real day. */
export function fieldToDay(text: string): string | null {
  const parts = maskDayInput(text).split('-');
  if (parts.length !== 3) return null;
  const [day, month, year] = parts as [string, string, string];
  if (day.length !== 2 || month.length !== 2 || year.length !== 4) return null;
  const iso = `${year}-${month}-${day}`;
  return isRealDay(iso) ? iso : null;
}

/** Every digit typed, so a half-typed day is "still typing", not "wrong". */
export function isDayInputComplete(text: string): boolean {
  return maskDayInput(text).replace(/-/g, '').length === DAY_DIGITS;
}

function isRealDay(iso: string): boolean {
  const [year, month, day] = iso.split('-').map(Number) as [number, number, number];
  const date = new Date(Date.UTC(year, month - 1, day, 12));
  return (
    date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day
  );
}
