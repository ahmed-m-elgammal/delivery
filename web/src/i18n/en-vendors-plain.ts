// Plain-language layer for the vendors list (en); merged with the admin
// strings in index.tsx.
export const enVendorsPlain: Record<string, string> = {
  'admin.plain.vendors.summaryTitle': 'Where you stand today',
  'admin.plain.vendors.lead': 'You have {total}: {list}.',
  'admin.plain.vendors.leadEmpty': 'You have {total} so far.',
  'admin.plain.vendors.clause.active.one': '{count} taking orders',
  'admin.plain.vendors.clause.active.two': '{count} taking orders',
  'admin.plain.vendors.clause.active.few': '{count} taking orders',
  'admin.plain.vendors.clause.active.many': '{count} taking orders',
  'admin.plain.vendors.clause.draft.one': '{count} not live yet',
  'admin.plain.vendors.clause.draft.two': '{count} not live yet',
  'admin.plain.vendors.clause.draft.few': '{count} not live yet',
  'admin.plain.vendors.clause.draft.many': '{count} not live yet',
  'admin.plain.vendors.clause.suspended.one': '{count} suspended',
  'admin.plain.vendors.clause.suspended.two': '{count} suspended',
  'admin.plain.vendors.clause.suspended.few': '{count} suspended',
  'admin.plain.vendors.clause.suspended.many': '{count} suspended',
  'admin.plain.vendors.means':
    'Only a live vendor can take orders. A draft is still being set up, and a suspended one is off the app until you turn it back on.',
  'admin.plain.vendors.busyTitle': 'Orders today by vendor',
  'admin.plain.vendors.busyEmpty': 'No orders have come in today yet.',
  'admin.plain.vendors.hint.active': 'Live and taking orders.',
  'admin.plain.vendors.hint.busy': 'Live, but paused for new orders right now.',
  'admin.plain.vendors.hint.draft': 'Not live yet, customers cannot see it.',
  'admin.plain.vendors.hint.suspended': 'Off the app until you turn it back on.',
};
