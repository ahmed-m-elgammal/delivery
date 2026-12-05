// Count-bearing Arabic keys that need no plural family, each with the reason and
// the call site that proves it.
//
// Every entry names its call site as file:line AND the expression at that line.
// A reader a year from now checks the claim in ten seconds instead of searching,
// and the check re-reads the proof on every run: if the call moved, or started
// passing a bare number, the entry fails loudly rather than staying plausibly
// true. Add nothing here without both.
//
// The companion check (check-count-strings.mjs) reads the call site and fails
// when a key that claims a routed phrase is handed a bare numeral.
// A count under a placeholder name this file does not know is never a candidate,
// so it is never checked. That is the weakest link of the dictionary check, and
// the names below are the ones the tree already uses for a count without being
// on the list in check-count-families.mjs. Each is written down here so the hole
// is read by whoever adds the next entry, not discovered by whoever trusts a
// green run. Move a name onto the list, with a test, rather than growing this.
export const NAMES_NOT_COVERED = [
  'soldOut',
  'hidden',
  'hours',
  'late',
  'owing',
  'holding',
  'working',
  'limit',
  'from',
  'to',
];

export const EXCEPTIONS = new Map([
  // e.g. ['admin.customers.subtitle', {
  //   reason: 'both numbers arrive as phrases from countNoun',
  //   site: 'src/features/admin-customers/presentation/components/CustomersView.tsx:55',
  //   proof: "countNoun(page.flagAt, 'refusedOrder')",
  // }],
  // the two settlement leads: {total} is money, formatted by money() in the same
  // call that supplies it, so the count list reads it as a count and it is not
  ['admin.money.settle.vendor.lead', {
    reason: 'the placeholder holds money, not a count: the call formats it with money()',
    site: 'src/features/admin-ops/domain/counts-copy.ts:162',
    proof: 'total: money(counts.outstanding)',
  }],
  ['admin.money.settle.rider.lead', {
    reason: 'the same call site as the vendor lead, the same money formatter',
    site: 'src/features/admin-ops/domain/counts-copy.ts:162',
    proof: 'total: money(counts.outstanding)',
  }],
]);
