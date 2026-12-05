import type { AccountType, SettleDirection } from '../domain/settlements.ts';
import { settleDirectionFor } from '../domain/settlements.ts';

/** The row's own button carries the money action while the row is closed, so it
 *  wears the brand tint and reads as the thing to do. Once the form is open the
 *  same button only closes it, so it drops to a plain outline and leaves the
 *  single filled primary to the form's submit. */
export type RowActionVariant = 'ghost' | 'tonal';

export function rowActionVariant(open: boolean): RowActionVariant {
  return open ? 'ghost' : 'tonal';
}

/** The row button says what pressing it does: settle up, pay a rider the company
 *  owes, or close the form. */
export function rowActionLabelKey(
  open: boolean,
  direction: SettleDirection | null,
): 'admin.settlements.close' | 'admin.settlements.open' | 'admin.settlements.pay' {
  if (open) return 'admin.settlements.close';
  return direction === 'out' ? 'admin.settlements.pay' : 'admin.settlements.open';
}

/** A row with nothing an admin can record offers no action: the button appears
 *  only where the balance points somewhere, and stays while its own form is
 *  open, so a row that was just settled down to zero keeps its Close until it is
 *  closed. */
export function rowShowsAction(type: AccountType, balancePiasters: number, open: boolean): boolean {
  return open || settleDirectionFor(type, balancePiasters) !== null;
}
