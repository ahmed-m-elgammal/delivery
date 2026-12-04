// Plain-language layer for the money screen (en).
export const enAnalyticsPlain: Record<string, string> = {
  'admin.plain.analytics.revenue.lead':
    'You kept {net} in this period, after paying {discounts} in discounts.',
  'admin.plain.analytics.revenue.bestDay': 'Your best day was {day}, with {net}.',
  'admin.plain.analytics.revenue.means':
    'the money left for you after the discounts you paid and what the riders earned.',

  'admin.plain.analytics.cash.lead':
    'Riders are holding {riders} of your cash, and {late} of it has been sitting longer than {hours} hours.',
  'admin.plain.analytics.cash.worst': '{name} holds the most: {balance}.',
  'admin.plain.analytics.cash.means':
    'where your money is right now: with riders, still to pay vendors, or owed by customers.',

  'admin.plain.analytics.riders.lead':
    '{riders} riders made {deliveries} deliveries and earned {earnings}; you kept {kept}.',
  'admin.plain.analytics.riders.means': 'what each rider collected, what they earned, and what you kept.',
};
