// What the shared FilterBar keeps in view and what it folds away. The split is
// a pure decision so the orders list and the order history can be tested
// without a browser: a few filters stay on the bar, the rest wait behind one
// control, and that control says how many folded filters are on.

export interface FilterChip {
  /** Stable key: the status code, the period, the fulfilment kind. */
  key: string;
  label: string;
  active: boolean;
  /** Stays on the bar even when it falls past the visible limit. */
  pinned?: boolean;
  /** Counts toward the "more filters" number when on. Off for an "all" chip. */
  counts?: boolean;
  onSelect: () => void;
}

/** At most `visible` chips stay on the bar, in order; pinned ones always stay. */
export function splitChips(
  chips: FilterChip[],
  visible: number,
): { shown: FilterChip[]; folded: FilterChip[] } {
  const shown: FilterChip[] = [];
  const folded: FilterChip[] = [];
  let room = Math.max(0, visible);
  for (const chip of chips) {
    if (chip.pinned === true) {
      shown.push(chip);
    } else if (room > 0) {
      shown.push(chip);
      room -= 1;
    } else {
      folded.push(chip);
    }
  }
  return { shown, folded };
}

/**
 * How many folded filters are on, for the count on the control that hides
 * them. An "all" chip is on whenever nothing else is, so it does not count.
 */
export function foldedActiveCount(chips: FilterChip[]): number {
  return chips.filter((chip) => chip.active && chip.counts !== false).length;
}
