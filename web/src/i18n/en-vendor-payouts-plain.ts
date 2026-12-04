// Plain-language layer for the vendor's earnings screen (en); merged with the
// rest of the strings in index.tsx.
export const enVendorPayoutsPlain: Record<string, string> = {
  'vendor.plain.payouts.summaryTitle': 'Your money right now',
  'vendor.plain.payouts.lead':
    'You are owed {balance} right now: {food} of food sales, less {settled} already paid to you.',
  'vendor.plain.payouts.leadWithAdjustments':
    'You are owed {balance} right now: {food} of food sales, plus {adjustments} in corrections, less {settled} already paid to you.',
  'vendor.plain.payouts.leadZero':
    'Nothing is owed to you right now. Delivered orders show up here with what you are owed for them.',
  'vendor.plain.payouts.means':
    'Marketak takes nothing from your food sales. Money appears here when an order is delivered, and anything already paid to you is taken off.',
  'vendor.plain.payouts.section.breakdown':
    'How your balance is built: what you sold, any corrections, and what you were already paid.',
  'vendor.plain.payouts.section.settlements': 'Payments already sent to you, with the date of each one.',
  'vendor.plain.payouts.section.statement': 'Every order that counts for your money, newest first.',
  'vendor.plain.payouts.egp': '{value} EGP',
};
