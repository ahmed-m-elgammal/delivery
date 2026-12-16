import type { AccountType, SettleDirection } from '../domain/settlements.ts';
import { settleDirectionFor } from '../domain/settlements.ts';

/** The row's own button is an outline while the row is closed: the money action
 *  is the one thing to do on the row, but a column of brand-tinted buttons is a
 *  resting fill on every row. The sheet's submit is the one filled action on the
 *  screen, so once the row is open the same button drops to plain text. */
export type RowActionVariant = 'ghost' | 'secondary';

export function rowActionVariant(open: boolean): RowActionVariant {
  return open ? 'ghost' : 'secondary';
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
