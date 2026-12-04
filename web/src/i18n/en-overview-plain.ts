// Plain-language layer for the overview screen (en); merged with the admin
// strings in index.tsx.
export const enOverviewPlain: Record<string, string> = {
  'admin.plain.overview.lead':
    'Today {orders} orders came in, worth {sales} in food. Marketak keeps {kept} of the delivery fees.',
  'admin.plain.overview.leadQuiet': 'No orders have come in yet today. The last few days are below.',
  'admin.plain.overview.oneDay': 'Only {day} had orders, worth {sales} in food.',
  'admin.plain.overview.bestWorst':
    'The best day was {best} with {bestSales} in food. The weakest was {worst} with {worstSales}.',
  'admin.plain.overview.means':
    'Food sales are owed to the vendors. Marketak keeps a share of the delivery fee only.',
  'admin.plain.overview.chartOrders': 'Orders each day',
  'admin.plain.overview.chartSales': 'Food sales by day',
  'admin.plain.overview.chartEmpty': 'No day in this window has orders yet.',
};
