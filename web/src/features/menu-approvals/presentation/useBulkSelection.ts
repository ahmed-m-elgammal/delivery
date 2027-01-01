'use client';

// The selection behind the bulk approve, kept out of the view so it can be read
// and tested on its own: which rows are ticked, which store that selection
// belongs to, and what a run would send.
//
// The rules it holds are the ones that make a bulk action safe, and none of them
// are the view's business:
//   * a tick on a row that is no longer pending means nothing, so the selection
//     is read against the queue as it stands;
//   * a selection is one store's queue, and select-all takes only the rows on
//     screen, never the store behind a search.
import { useCallback, useMemo, useState } from 'react';
import type { PendingEdit } from '../domain/approvals';
import { selectShown, selectionVendor, targetsFor, toggleOne } from '../domain/bulkApprove';

export interface BulkSelection {
  /** Ticked rows that are still pending and on the screen: what a run may send. */
  selected: Set<string>;
  /** Ticked rows the search, the filter or a chip change has hidden. Never sent. */
  hidden: number;
  /** The store the selection belongs to, or null when it is empty or spans two. */
  vendor: string | null;
  /** Rows of that store the screen is showing, which is what select-all covers. */
  vendorTotal: number;
  /** False when the rows on screen belong to more than one store, so select all cannot mean anything. */
  canSelectAll: boolean;
  /** What a run would send, and what it would leave behind. */
  plan: ReturnType<typeof targetsFor>;
  toggle: (id: string) => void;
  selectAllShown: () => void;
  clear: () => void;
}

export function useBulkSelection(
  edits: PendingEdit[],
  shown: PendingEdit[],
  /** The store the screen is narrowed to, which is the context when nothing is ticked. */
  store: string | null = null,
): BulkSelection {
  const [ticked, setTicked] = useState<Set<string>>(new Set());
  // the store the last selection was made in. After a run the ticks are gone, and
  // without this the bar would say "0 of 0" over rows still on the screen and
  // offer no way to select them.
  const [lastVendor, setLastVendor] = useState<string | null>(null);

  // a tick on a row that is gone means nothing: after a bulk approve, what is
  // still ticked is exactly what did not go through
  const live = useMemo(() => {
    const ids = new Set(edits.map((edit) => edit.id));
    return new Set([...ticked].filter((id) => ids.has(id)));
  }, [ticked, edits]);
  // and a tick on a row that is not on the screen cannot be acted on. QA found
  // this by pressing it: a tick in one store, then the pharmacy's chip, and
  // Approve sent a row nobody could see. Only what is shown is ever sent, and
  // what is ticked but hidden is counted and said out loud.
  const selected = useMemo(() => {
    const shownIds = new Set(shown.map((edit) => edit.id));
    return new Set([...live].filter((id) => shownIds.has(id)));
  }, [live, shown]);
  const hidden = live.size - selected.size;

  const vendor = selectionVendor(edits, selected);
  // what the counts are about: the store being ticked, or the one just finished
  const contextVendor = vendor ?? store ?? lastVendor;
  const shownForVendor = useMemo(
    () => (contextVendor === null ? [] : shown.filter((edit) => edit.vendorId === contextVendor)),
    [shown, contextVendor],
  );
  const plan = useMemo(() => targetsFor(edits, selected), [edits, selected]);

  const toggle = useCallback(
    (id: string) => {
      const next = toggleOne(edits, ticked, id);
      const owner = selectionVendor(edits, next);
      if (owner !== null) setLastVendor(owner);
      setTicked(next);
    },
    [edits, ticked],
  );
  const selectAllShown = useCallback(() => {
    if (contextVendor !== null) {
      setLastVendor(contextVendor);
      setTicked(selectShown(shownForVendor.map((edit) => edit.id)));
      return;
    }
    // no store chosen: everything on screen. A selection that spans two stores
    // is refused by the plan and said out loud, which is the honest answer to
    // "select all" over a queue that holds more than one shop.
    setTicked(selectShown(shown.map((edit) => edit.id)));
  }, [shown, shownForVendor, contextVendor]);
  const clear = useCallback(() => setTicked(new Set()), []);

  // with nothing ticked the count is what is on screen - the chip, the search and
  // the kind filter decide it - so select all is pressable before the first tick
  const vendorTotal = selected.size > 0 ? shownForVendor.length : shown.length;
  // a bulk approve is one store's decision, so a select-all over rows from two
  // stores could only ever be refused. The control is disabled and says why; the
  // refusal underneath stays, because that is the safety and this is the manner.
  const shownVendors = new Set(shown.map((edit) => edit.vendorId).filter((id) => id !== ''));
  const canSelectAll = contextVendor !== null || shownVendors.size <= 1;
  return { selected, hidden, vendor, vendorTotal, canSelectAll, plan, toggle, selectAllShown, clear };
}
