// Plain-language layer for the customers list (en); merged with the admin
// strings in index.tsx.
export const enCustomersPlain: Record<string, string> = {
  'admin.plain.customers.tileTotal': 'Customers',
  'admin.plain.customers.tileTotalHint': 'Matching your search, across every page',
  'admin.plain.customers.tileFlagged': 'Flagged',
  'admin.plain.customers.tileFlaggedHint': 'On this page, refused {countOrders} or more in {days}',
  'admin.plain.customers.tileBlocked': 'Blocked',
  'admin.plain.customers.tileBlockedHint': 'On this page, cannot order again until unblocked',
  'admin.plain.customers.topTitle': 'Who refused the most',
  'admin.plain.customers.topEmpty': 'No refusals on this page.',
  'admin.plain.customers.hint.blocked': 'Blocked, cannot order again.',
  'admin.plain.customers.hint.flagged': 'Refused too many orders lately, so it is flagged.',
  'admin.plain.customers.hint.ok': 'No refused orders lately.',
};
