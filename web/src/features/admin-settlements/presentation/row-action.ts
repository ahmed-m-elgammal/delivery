/** The row's own button carries the money action while the row is closed, so it
 *  wears the brand tint and reads as the thing to do. Once the form is open the
 *  same button only closes it, so it drops to a plain outline and leaves the
 *  single filled primary to the form's submit. */
export type RowActionVariant = 'ghost' | 'tonal';

export function rowActionVariant(open: boolean): RowActionVariant {
  return open ? 'ghost' : 'tonal';
}

/** The row button says what pressing it does: settle up, or close the form. */
export function rowActionLabelKey(open: boolean): 'admin.settlements.close' | 'admin.settlements.open' {
  return open ? 'admin.settlements.close' : 'admin.settlements.open';
}

/** A row with nothing to hand over offers no action: the button appears only
 *  where there is money to record, and stays while its own form is open, so a
 *  row that was just settled down to zero keeps its Close until it is closed. */
export function rowShowsAction(balancePiasters: number, open: boolean): boolean {
  return open || balancePiasters > 0;
}
