// Plain-language layer for the vendors list (en); merged with the admin
// strings in index.tsx.
export const enVendorsPlain: Record<string, string> = {
  'admin.plain.vendors.summaryTitle': 'Where you stand today',
  'admin.plain.vendors.lead': 'You have {total}: {list}.',
  'admin.plain.vendors.leadEmpty': 'You have {total} so far.',
  // One state, so the count is said once: the clause carries its own noun
  'admin.plain.vendors.leadSolo': 'You have {list}.',
  'admin.plain.vendors.clause.active.one': '{count} vendor taking orders',
  'admin.plain.vendors.clause.active.two': '{count} vendors taking orders',
  'admin.plain.vendors.clause.active.few': '{count} vendors taking orders',
  'admin.plain.vendors.clause.active.many': '{count} vendors taking orders',
  'admin.plain.vendors.clause.draft.one': '{count} vendor not live yet',
  'admin.plain.vendors.clause.draft.two': '{count} vendors not live yet',
  'admin.plain.vendors.clause.draft.few': '{count} vendors not live yet',
  'admin.plain.vendors.clause.draft.many': '{count} vendors not live yet',
  'admin.plain.vendors.clause.suspended.one': '{count} vendor suspended',
  'admin.plain.vendors.clause.suspended.two': '{count} vendors suspended',
  'admin.plain.vendors.clause.suspended.few': '{count} vendors suspended',
  'admin.plain.vendors.clause.suspended.many': '{count} vendors suspended',
  'admin.plain.vendors.means':
    'Only a live vendor can take orders. A draft is still being set up, and a suspended one is off the app until you turn it back on.',
  'admin.plain.vendors.busyTitle': 'Orders today by vendor',
  'admin.plain.vendors.busyEmpty': 'No orders have come in today yet.',
  'admin.plain.vendors.hint.active': 'Live and taking orders.',
  'admin.plain.vendors.hint.busy': 'Live, but paused for new orders right now.',
  'admin.plain.vendors.hint.draft': 'Not live yet, customers cannot see it.',
  'admin.plain.vendors.hint.suspended': 'Off the app until you turn it back on.',
  'admin.vendors.manage': 'Manage',
  'admin.vendors.manageHint': 'The login this store runs on, and whether it can take orders',
  'admin.vendors.ownerLinked': 'This store already has an owner login.',
  // The number the shop answers on, kept by the shop on its own branch.
  'admin.vendors.phone': 'Phone',
  'admin.vendors.phoneNone': 'No phone on file',
  'admin.vendors.phoneUnknown': 'Phone could not be read',
  'admin.vendors.phoneCall': 'Call {name} on {number}',
};
