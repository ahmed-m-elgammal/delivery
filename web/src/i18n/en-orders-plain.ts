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
  'admin.plain.orders.line.late.vendor': 'Past its limit by {over}, waiting on the shop.',
  'admin.plain.orders.line.late.rider': 'Past its limit by {over}, waiting on a rider.',
  'admin.plain.orders.line.late.customer': 'Past its limit by {over}, waiting on the customer.',
  'admin.plain.orders.line.done': 'Finished, nothing left to do.',
  'admin.plain.orders.line.stopped': 'Stopped, no more work on it.',
  'vendor.refused.title': 'Refused today',
  'vendor.refused.paid': 'You are paid for this food',
  'vendor.refused.notPaid': 'You bear the cost of this food',
  'vendor.refused.reason.wrong_item': 'Wrong item',
  'vendor.refused.reason.missing_item': 'Missing item',
  'vendor.refused.reason.damaged': 'Damaged',
  'vendor.refused.reason.cold_or_not_as_described': 'Cold or not as described',
  'vendor.refused.reason.late_past_promise': 'Late past the promise',
  'vendor.refused.reason.changed_mind': 'Customer changed their mind',
  'vendor.refused.reason.no_answer_at_the_door': 'No answer at the door',
  'vendor.refused.reason.wrong_address': 'Wrong address',
  'vendor.refused.reason.rider_never_arrived': 'Rider never arrived',
  'vendor.refused.reason.theft': 'Proven theft',
};
