// Plain-language layer for the vendors list (en); merged with the admin
// strings in index.tsx.
export const enVendorsPlain: Record<string, string> = {
  'admin.plain.vendors.summaryTitle': 'Where you stand today',
  'admin.plain.vendors.lead':
    'You have {total} vendors: {active} taking orders, {draft} not live yet, {suspended} suspended.',
  'admin.plain.vendors.means':
    'Only a live vendor can take orders. A draft is still being set up, and a suspended one is off the app until you turn it back on.',
  'admin.plain.vendors.busyTitle': 'Orders today by vendor',
  'admin.plain.vendors.busyEmpty': 'No orders have come in today yet.',
  'admin.plain.vendors.hint.active': 'Live and taking orders.',
  'admin.plain.vendors.hint.busy': 'Live, but paused for new orders right now.',
  'admin.plain.vendors.hint.draft': 'Not live yet, customers cannot see it.',
  'admin.plain.vendors.hint.suspended': 'Off the app until you turn it back on.',
};
