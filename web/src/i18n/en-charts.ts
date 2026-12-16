// Chart and visual-pass copy (en); merged with the admin strings in index.tsx.
export const enCharts: Record<string, string> = {
  'admin.charts.noCompare': 'no earlier window',
  'admin.charts.noChange': 'no change',
  'admin.charts.details': 'Details',
  'admin.charts.chartNote': 'The charts show the same figures as the table under Details.',
  'admin.charts.summaryOne': 'From {from} to {to} on a single day',
  // English has no separate form above two; Arabic does, so the keys stay in step.
  'admin.charts.summaryTwo': 'From {from} to {to} over {days} days',
  'admin.charts.summaryFew': 'From {from} to {to} over {days} days',
  'admin.charts.summaryMany': 'From {from} to {to} over {days} days',
  'admin.charts.pointReadout': '{label}: {value}',
  'admin.charts.pointReadoutPair': '{primary}, {secondary}',
  'admin.charts.pointListOrder': 'Each day: {primary} first, then {secondary}.',
  'admin.charts.pointListDays': 'Day by day',
  'admin.charts.pointListHours': 'Hour by hour',
  'admin.charts.seriesLabel': '{series}: {summary}',
  'admin.charts.twoSeries': '{primary} and {secondary}',

  'admin.growth.visual.ordersByDay': 'Orders by day',
  'admin.growth.visual.customersByDay': 'Customers by day',
  'admin.growth.visual.vendorRank': 'Sales by vendor',
  'admin.growth.visual.promoCost': 'Cost by promo',
  'admin.growth.visual.promoRepeat': 'Ordered again, by promo',
  'admin.growth.visual.rankEmpty': 'Nothing to rank in this window',
  'admin.growth.visual.vsPrior': 'against the previous period',
  'admin.growth.visual.marginNote': 'you keep {value}',
};
