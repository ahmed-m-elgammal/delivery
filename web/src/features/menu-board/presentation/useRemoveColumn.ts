'use client';

// Removing a section from the board (0336): the confirmation, the send, and the
// refusal that comes back with a count. Kept out of useMenuBoard, which already
// carries the whole grid, so the removal has one small file of its own.
import { useCallback, useState } from 'react';
import { SectionRemovalError, menuRepository } from '@/features/menu/data';
import { columnByKey, type MenuGrid } from '../domain/grid';

/** The catalog removal form: which column, and the refusal the last send met. */
export interface RemoveColumnState {
  open: boolean;
  columnKey: string | null;
}

export type RemoveColumnProblem = 'hasItems' | 'notAllowed' | 'alreadyPending' | 'gone' | 'failed';

export interface RemoveColumn {
  removeColumn: RemoveColumnState;
  removeColumnProblem: RemoveColumnProblem | null;
  /** The count the server gave when it refused a removal, or 0 before it has said. */
  removeItemCount: number;
  removeColumnBusy: boolean;
  openRemoveColumn: (columnKey: string) => void;
  closeRemoveColumn: () => void;
  submitRemoveColumn: () => void;
}

/**
 * The request is a queued change, not a delete: the door writes a pending
 * catalog proposal and an admin decides. A section that still holds items is
 * refused there, with the count, and this hook keeps that number so the sheet can
 * say how many the vendor has to move out first.
 */
export function useRemoveColumn({
  grid,
  reload,
  onQueued,
}: {
  grid: MenuGrid;
  reload: () => void;
  /** The section's two names, so the board can say what was sent. */
  onQueued: (nameAr: string, nameEn: string) => void;
}): RemoveColumn {
  const [removeColumn, setRemoveColumn] = useState<RemoveColumnState>({ open: false, columnKey: null });
  const [removeColumnProblem, setRemoveColumnProblem] = useState<RemoveColumnProblem | null>(null);
  const [removeItemCount, setRemoveItemCount] = useState(0);
  const [removeColumnBusy, setRemoveColumnBusy] = useState(false);

  const openRemoveColumn = useCallback(
    (columnKey: string) => {
      const column = columnByKey(grid, columnKey);
      if (!column || column.categoryId === null) return;
      setRemoveColumnProblem(null);
      setRemoveItemCount(0);
      setRemoveColumn({ open: true, columnKey });
    },
    [grid],
  );

  const closeRemoveColumn = useCallback(() => {
    setRemoveColumn({ open: false, columnKey: null });
    setRemoveColumnProblem(null);
  }, []);

  const submitRemoveColumn = useCallback(() => {
    const column = columnByKey(grid, removeColumn.columnKey);
    if (!column || column.categoryId === null || removeColumnBusy) return;
    setRemoveColumnBusy(true);
    menuRepository
      .requestSectionRemoval(column.categoryId)
      .then(() => {
        onQueued(column.nameAr, column.nameEn);
        setRemoveColumn({ open: false, columnKey: null });
        reload();
      })
      .catch((error) => {
        if (error instanceof SectionRemovalError) {
          setRemoveColumnProblem(error.code);
          setRemoveItemCount(error.itemCount);
          // the section is gone already: the column on screen is stale, so the
          // board is re-read rather than left showing a section that cannot be
          // asked about again
          if (error.code === 'gone') reload();
        } else {
          setRemoveColumnProblem('failed');
        }
      })
      .finally(() => setRemoveColumnBusy(false));
  }, [grid, onQueued, reload, removeColumn.columnKey, removeColumnBusy]);

  return {
    removeColumn,
    removeColumnProblem,
    removeItemCount,
    removeColumnBusy,
    openRemoveColumn,
    closeRemoveColumn,
    submitRemoveColumn,
  };
}
