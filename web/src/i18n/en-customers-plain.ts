// Plain-language layer for the customers list (en); merged with the admin
// strings in index.tsx.
export const enCustomersPlain: Record<string, string> = {
  'admin.plain.customers.summaryTitle': 'Where you stand today',
  'admin.plain.customers.lead':
    'This page shows {shown} of {total} customers. {flagged} of them refused {count} orders or more in the last {days} days.',
  'admin.plain.customers.leadEmpty': 'No customers on this page right now.',
  'admin.plain.customers.leadNone':
    'This page shows {shown} of {total} customers. None of them is flagged for refusals right now.',
  'admin.plain.customers.means':
    'A customer is flagged after too many refusals inside the window, and blocking stops them ordering again.',
  'admin.plain.customers.tileTotal': 'Customers',
  'admin.plain.customers.tileTotalHint': 'Matching your search or filter',
  'admin.plain.customers.tileFlagged': 'Flagged here',
  'admin.plain.customers.tileFlaggedHint': 'Refused {count} orders or more in {days} days',
  'admin.plain.customers.tileBlocked': 'Blocked here',
  'admin.plain.customers.tileBlockedHint': 'Cannot order again until unblocked',
  'admin.plain.customers.topTitle': 'Who refused the most',
  'admin.plain.customers.topEmpty': 'No refusals on this page.',
  'admin.plain.customers.hint.blocked': 'Blocked, cannot order again.',
  'admin.plain.customers.hint.flagged': 'Refused too many orders lately, so it is flagged.',
  'admin.plain.customers.hint.ok': 'No refusals lately.',
};
