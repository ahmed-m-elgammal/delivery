// The trail's two search boxes, as data: what the Who box and the order number
// box each turn into, and whether a set of filters narrows anything. Kept apart
// from the rest of the audit domain so the rules can be read and tested on their
// own; audit.ts re-exports them, so a caller keeps importing that one module.

/** The filters a query narrows by. AuditQuery is this plus the page it asks for. */
export interface AuditFilterState {
  actorId: string | null;
  actorText?: string;
  orderCode?: string;
  action: string;
  from: string;
  to: string;
}

/** PostgREST reads `or=(...)` as syntax, so the search text may not carry its punctuation. */
export function actorSearchTerm(text: string): string {
  return text
    .replace(/[(),*%\\]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

/** The shortest text either search box acts on: one letter would empty the
 *  trail on the way to a word, and no order number is a single character. */
export const AUDIT_TEXT_MIN = 2;

/** The Who text as a search, or '' while it is too short to narrow anything. */
export function actorTextTerm(text: string): string {
  const term = actorSearchTerm(text);
  return term.length >= AUDIT_TEXT_MIN ? term : '';
}

/**
 * The order number as a search, or '' while it is too short to narrow anything.
 * The punctuation PostgREST would read as syntax is dropped rather than spaced:
 * an order number is one token, so 'MK-1065' must stay one token too.
 */
export function orderCodeTerm(text: string): string {
  const term = text.trim().replace(/[(),*%\\".]/g, '').trim();
  return term.length >= AUDIT_TEXT_MIN ? term : '';
}

/** Arabic-Indic digits, then the Persian ones, as the digits the database
 *  stores. The console is Arabic-first, so a code typed there arrives in these
 *  unless the operator switches the keyboard. */
const ARABIC_DIGITS = '٠١٢٣٤٥٦٧٨٩';
const PERSIAN_DIGITS = '۰۱۲۳۴۵۶۷۸۹';

function asciiDigits(text: string): string {
  return text.replace(/[٠-٩۰-۹]/g, (digit) => {
    const arabic = ARABIC_DIGITS.indexOf(digit);
    return String(arabic >= 0 ? arabic : PERSIAN_DIGITS.indexOf(digit));
  });
}

/**
 * The order numbers the trail searches for, or [] while the box is too short to
 * narrow anything. 0134 stores the code as 'MK-' plus the order number padded to
 * six digits (MK-001065), while the box shows and is typed the short form
 * (MK-1065). Searching the short form alone matched no stored code and the trail
 * answered nothing, with no error, which reads as "nothing happened to that
 * order". So a whole code is padded here to the form the database holds, and the
 * digits are kept as typed as well, which is what makes a part of a code still
 * find its rows (MK-105 finds MK-001058 and MK-001051). Bare digits are one
 * search: '1065' is already inside MK-001065.
 *
 * Two things are normalised before that, because each one would otherwise bring
 * the same silent empty trail back through a single keystroke: the separator
 * after MK (a space, a non-breaking space, an en dash, an underscore or a dot,
 * typed or pasted instead of the hyphen), and Arabic-Indic digits, which an
 * Arabic keyboard types. And a number shorter than three digits is never
 * searched as bare digits: MK-1 is order 1, and a bare %1% would answer most of
 * the trail with nothing saying why.
 */
export function orderCodeTerms(text: string): string[] {
  const term = asciiDigits(orderCodeTerm(text));
  if (term === '') return [];
  const code = term.replace(/^MK[\s\u00a0\u2013._-]*/i, 'MK-');
  const whole = /^MK-(\d+)$/.exec(code);
  if (!whole) return [term];
  const digits = whole[1];
  const padded = `MK-${digits.padStart(6, '0')}`;
  // a code already in the padded form is one search, not the same one twice, and
  // a one- or two-digit number is a whole code and nothing more
  if (padded === code || digits.length < 3) return [padded];
  return [padded, digits];
}

/** A filter is on when it would narrow the list. The two text boxes count only
 *  once they carry enough to search with, so a first letter does not turn the
 *  empty state on while the operator is still typing. */
export function hasFilters(query: AuditFilterState): boolean {
  return (
    Boolean(query.actorId) ||
    actorTextTerm(query.actorText ?? '') !== '' ||
    orderCodeTerm(query.orderCode ?? '') !== '' ||
    query.action !== '' ||
    query.from !== '' ||
    query.to !== ''
  );
}
