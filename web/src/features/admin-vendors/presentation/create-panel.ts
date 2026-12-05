// The add-vendor form is a panel behind a button, not a block that always sits
// on the list. One exception: a list with no vendors yet opens the panel by
// itself, because there is nothing to look at and adding one is the only move.

/** True when the panel should be open before the admin touches anything. */
export function createPanelStartsOpen(vendorCount: number): boolean {
  return vendorCount === 0;
}
