'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { menuRepository } from '@/features/menu/data';
import type { MenuCategory, MenuItem } from '@/features/menu/domain/menu';
import type { PendingRow } from '../domain/grid';
import {
  readDraftColumns,
  withoutLiveColumns,
  writeDraftColumns,
  type DraftColumn,
} from '../domain/draftColumns';

/** The server caps one read at 50 rows; a catalog that has more offers "show more". */
export const BOARD_SECTION_LIMIT = 50;

export type BoardStatus = 'loading' | 'ready' | 'error';

export interface BoardData {
  status: BoardStatus;
  categories: MenuCategory[];
  items: MenuItem[];
  /** New items queued for approval, so the grid can show them in their catalog. */
  pending: PendingRow[];
  /** Items a catalog has beyond the rows already read, by category id. */
  more: Record<string, number>;
  /** Columns this store added that no live category stands behind yet. */
  drafts: DraftColumn[];
  reload: () => void;
  showMore: (categoryId: string) => Promise<void>;
  addDraft: (column: DraftColumn) => void;
}

/**
 * Everything the grid draws, read once: the catalogs, every item (one unfiltered
 * page plus one page per catalog, in parallel), the new items waiting for
 * approval, and the columns this store added. Nothing here writes a live row.
 */
export function useBoardData(vendorId: string | null): BoardData {
  const [status, setStatus] = useState<BoardStatus>('loading');
  const [categories, setCategories] = useState<MenuCategory[]>([]);
  const [items, setItems] = useState<MenuItem[]>([]);
  const [pending, setPending] = useState<PendingRow[]>([]);
  const [more, setMore] = useState<Record<string, number>>({});
  const [drafts, setDrafts] = useState<DraftColumn[]>([]);
  const [reloadKey, setReloadKey] = useState(0);

  const load = useCallback(async () => {
    if (!vendorId) return;
    setStatus('loading');
    try {
      const sections = await menuRepository.categories(vendorId);
      const [waiting, all, ...perSection] = await Promise.all([
        menuRepository.pendingNewItems(vendorId),
        menuRepository.page({ vendorId, categoryId: null, query: '', cursor: null, limit: BOARD_SECTION_LIMIT }),
        ...sections.map((category) =>
          menuRepository.page({
            vendorId,
            categoryId: category.id,
            query: '',
            cursor: null,
            limit: BOARD_SECTION_LIMIT,
          }),
        ),
      ]);
      const byId = new Map<string, MenuItem>();
      for (const item of [...all.items, ...perSection.flatMap((page) => page.items)]) byId.set(item.id, item);
      setCategories(sections);
      setItems([...byId.values()]);
      setPending(waiting);
      setMore(
        Object.fromEntries(
          sections.map((category, index) => [
            category.id,
            Math.max(0, (perSection[index]?.total ?? 0) - (perSection[index]?.items.length ?? 0)),
          ]),
        ),
      );
      // a column the store added stops being a draft once a catalog carries its
      // name: the admin approved the first item in it
      const stored = readDraftColumns(vendorId);
      const live = withoutLiveColumns(stored, sections);
      if (live.length !== stored.length) writeDraftColumns(vendorId, live);
      setDrafts(live);
      setStatus('ready');
    } catch {
      setStatus('error');
    }
  }, [vendorId]);

  useEffect(() => {
    void load();
  }, [load, reloadKey]);

  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  const addDraft = useCallback(
    (column: DraftColumn) => {
      if (!vendorId) return;
      setDrafts((current) => {
        if (current.some((entry) => entry.key === column.key)) return current;
        const next = [...current, column];
        writeDraftColumns(vendorId, next);
        return next;
      });
    },
    [vendorId],
  );

  const showMore = useCallback(
    async (categoryId: string) => {
      if (!vendorId) return;
      const inColumn = items.filter((item) => item.categoryId === categoryId);
      const last = inColumn[inColumn.length - 1];
      try {
        const page = await menuRepository.page({
          vendorId,
          categoryId,
          query: '',
          cursor: last ? { sort: last.sortOrder, id: last.id } : null,
          limit: BOARD_SECTION_LIMIT,
        });
        setItems((current) => {
          const byId = new Map(current.map((item) => [item.id, item]));
          for (const item of page.items) byId.set(item.id, item);
          return [...byId.values()];
        });
        setMore((current) => ({
          ...current,
          [categoryId]: Math.max(0, page.total - (inColumn.length + page.items.length)),
        }));
      } catch {
        setStatus('error');
      }
    },
    [items, vendorId],
  );

  return useMemo(
    () => ({ status, categories, items, pending, more, drafts, reload, showMore, addDraft }),
    [status, categories, items, pending, more, drafts, reload, showMore, addDraft],
  );
}
