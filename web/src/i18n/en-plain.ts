// Plain-language layer for the admin screens (en): one takeaway sentence per
// section, a named best and worst, and a line that says what the card means.
export const enPlain: Record<string, string> = {
  'admin.plain.whatMeans': 'What this means',

  'admin.plain.promo.lead':
    'Promos cost you {cost} in this period, and {rate} of the customers who used one ordered again.',
  'admin.plain.promo.leadNoRate':
    'Promos cost you {cost} in this period, and there is not enough history yet to say how many of those customers came back.',
  'admin.plain.promo.one': '{code} is the only promo here, and {rate} of its customers ordered again.',
  'admin.plain.promo.bestWorst':
    'Best at bringing customers back: {best} ({bestRate}). Weakest: {worst} ({worstRate}).',
  'admin.plain.promo.means':
    'the money you gave away as discounts, and whether the people who took them came back to order again.',

  'admin.plain.margin.lead':
    'Your vendors sold {sales} in this period, and the top three bring in {share} of it.',
  'admin.plain.margin.leadNoShare': 'Your vendors sold {sales} in this period.',
  'admin.plain.margin.one':
    '{best} is the only vendor who sold anything, with {bestSales}, and you keep {bestKeep} from it.',
  'admin.plain.margin.bestWorst':
    '{best} sells the most ({bestSales}), and you keep {bestKeep} from it. {worst} sells the least ({worstSales}).',
  'admin.plain.margin.means':
    'what each vendor sold, what you still have to pay them, and what is left for you after the discounts you funded.',

  'admin.plain.trend.lead':
    'You took {orders} orders from {customers} customers, and {newCount} of them were new.',
  'admin.plain.trend.means':
    'who ordered, how many of them were new, and whether people came back for a second order.',
};
