// Which row actions have to be confirmed before they run. A reversible move
// (turning something back on) does not; anything that takes something away
// from the customer, or that cannot be undone, does.
export type RowActionKind = 'edit' | 'turnOn' | 'turnOff' | 'delete';

export function needsConfirm(kind: RowActionKind): boolean {
  return kind === 'turnOff' || kind === 'delete';
}

/** The sheet weight: losing a record is the strongest of the two. */
export function isIrreversible(kind: RowActionKind): boolean {
  return kind === 'delete';
}
