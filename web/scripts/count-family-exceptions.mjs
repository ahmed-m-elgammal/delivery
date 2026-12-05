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
export const EXCEPTIONS = new Map([
  // e.g. ['admin.customers.subtitle', {
  //   reason: 'both numbers arrive as phrases from countNoun',
  //   site: 'src/features/admin-customers/presentation/components/CustomersView.tsx:55',
  //   proof: "countNoun(page.flagAt, 'refusedOrder')",
  // }],
]);
