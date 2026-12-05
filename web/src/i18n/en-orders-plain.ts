// Plain-language layer for the orders list (en); merged with the admin strings
// in index.tsx.
export const enOrdersPlain: Record<string, string> = {
  'admin.plain.orders.summaryTitle': 'What is on this page',
  'admin.plain.orders.lead': 'On this page: {parts}.',
  'admin.plain.orders.leadEmpty': 'No order matches what you are looking at.',
  'admin.plain.orders.means':
    'A finished order needs nothing from you. An open one is the one to chase, and the longest wait comes first.',
  'admin.plain.orders.oldest':
    'Waiting longest: {code} from {vendor}, open {minutes} minutes since it was placed.',
  'admin.plain.orders.byStatus': 'Orders by status on this page',
  'admin.plain.orders.line.needsYou': 'Needs you: someone has to act on this one.',
  'admin.plain.orders.line.moving': 'Moving, nobody is stuck on it.',
  'admin.plain.orders.line.withRider': 'A rider has it and is on the way.',
  'admin.plain.orders.line.needsRider': 'Ready and waiting for a rider.',
  'admin.plain.orders.minutes.one': '{count} minute',
  'admin.plain.orders.minutes.two': '{count} minutes',
  'admin.plain.orders.minutes.few': '{count} minutes',
  'admin.plain.orders.minutes.many': '{count} minutes',
  'admin.plain.orders.line.late.vendor': 'Past its limit by {over}, waiting on the shop.',
  'admin.plain.orders.line.late.rider': 'Past its limit by {over}, waiting on a rider.',
  'admin.plain.orders.line.late.customer': 'Past its limit by {over}, waiting on the customer.',
  'admin.plain.orders.line.done': 'Finished, nothing left to do.',
  'admin.plain.orders.line.stopped': 'Stopped, no more work on it.',
};
