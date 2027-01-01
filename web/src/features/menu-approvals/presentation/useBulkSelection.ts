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
  /** Ticked rows that are still pending. */
  selected: Set<string>;
  /** The store the selection belongs to, or null when it is empty or spans two. */
  vendor: string | null;
  /** Rows of that store the screen is showing, which is what select-all covers. */
  vendorTotal: number;
  /** What a run would send, and what it would leave behind. */
  plan: ReturnType<typeof targetsFor>;
  toggle: (id: string) => void;
  selectAllShown: () => void;
  clear: () => void;
}

export function useBulkSelection(edits: PendingEdit[], shown: PendingEdit[]): BulkSelection {
  const [ticked, setTicked] = useState<Set<string>>(new Set());
  // the store the last selection was made in. After a run the ticks are gone, and
  // without this the bar would say "0 of 0" over rows still on the screen and
  // offer no way to select them.
  const [lastVendor, setLastVendor] = useState<string | null>(null);

  // a tick on a row that is gone means nothing: after a bulk approve, what is
  // still ticked is exactly what did not go through
  const selected = useMemo(() => {
    const live = new Set(edits.map((edit) => edit.id));
    return new Set([...ticked].filter((id) => live.has(id)));
  }, [ticked, edits]);

  const vendor = selectionVendor(edits, selected);
  // what the counts are about: the store being ticked, or the one just finished
  const contextVendor = vendor ?? lastVendor;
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
    if (contextVendor !== null) setLastVendor(contextVendor);
    setTicked(selectShown(shownForVendor.map((edit) => edit.id)));
  }, [shownForVendor, contextVendor]);
  const clear = useCallback(() => setTicked(new Set()), []);

  return { selected, vendor, vendorTotal: shownForVendor.length, plan, toggle, selectAllShown, clear };
}
