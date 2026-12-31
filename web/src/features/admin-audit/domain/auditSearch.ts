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
 * after MK (a space, a non-breaking space, an en dash, an em dash, a
 * non-breaking hyphen, a minus sign, an underscore or a dot, typed or pasted
 * instead of the hyphen), and Arabic-Indic digits, which an Arabic keyboard
 * types. The dashes matter because they are what Word autocorrect and a PDF
 * copy write in place of the hyphen.
 *
 * And a number under three digits is never searched as bare digits, on either
 * path: MK-1 is order 1, and a bare %1% - or a bare %12% or %000% - would
 * answer most of the trail with nothing saying why. The digits are counted as
 * typed, so a code typed with leading zeros keeps working: '0012' is a four
 * character search and finds MK-000012.
 */
/** True when the digits, as typed, name an order: at least three characters,
 *  and not a run of zeros. The length is counted as typed, so a code typed with
 *  leading zeros ('0012') is still a code and still finds MK-000012, while a
 *  bare '12' and a bare '000' name nothing to search: %12% answers most of a
 *  12,000-row trail and %000% nearly all of it, and a page like that reads as a
 *  real answer with nothing on screen saying why. */
function namesAnOrder(digits: string): boolean {
  return digits.length >= 3 && Number(digits) > 0;
}

export function orderCodeTerms(text: string): string[] {
  const term = asciiDigits(orderCodeTerm(text));
  if (term === '') return [];
  const code = term.replace(/^MK[\s\u00a0\u2013\u2014\u2011\u2212._-]*/i, 'MK-');
  const whole = /^MK-(\d+)$/.exec(code);
  if (!whole) {
    // the same rule on the bare path: a bare number under three digits narrows
    // nothing at all rather than most of the trail
    return /^\d+$/.test(term) && !namesAnOrder(term) ? [] : [term];
  }
  const digits = whole[1];
  const padded = `MK-${digits.padStart(6, '0')}`;
  // a code already in the padded form is one search, not the same one twice, and
  // a number under three digits is a whole code and nothing more
  if (padded === code) return [padded];
  return namesAnOrder(digits) ? [padded, digits] : [padded];
}

/** A filter is on when it would narrow the list. The two text boxes count only
 *  once they carry enough to search with, so a first letter does not turn the
 *  empty state on while the operator is still typing. */
export function hasFilters(query: AuditFilterState): boolean {
  return (
    Boolean(query.actorId) ||
    actorTextTerm(query.actorText ?? '') !== '' ||
    // the same rule the query itself runs: orderCodeTerm answers "long enough
    // to be text", which is not the question here, and asking it left a box
    // holding '12' reporting an active filter over a query that narrowed
    // nothing
    orderCodeTerms(query.orderCode ?? '').length > 0 ||
    query.action !== '' ||
    query.from !== '' ||
    query.to !== ''
  );
}
