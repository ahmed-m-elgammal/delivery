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
  const term = text.trim().replace(/[(),*%\\]/g, '').trim();
  return term.length >= AUDIT_TEXT_MIN ? term : '';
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
