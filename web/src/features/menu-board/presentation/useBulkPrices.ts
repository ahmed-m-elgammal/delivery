'use client';

import { useCallback, useMemo, useState } from 'react';
import { menuRepository } from '@/features/menu/data';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import { priceInputText, type ItemEdit, type MenuItem } from '@/features/menu/domain/menu';
import { draftFor, sheetEdit } from '../domain/itemSheet';

interface Options {
  vendorId: string | null;
  items: MenuItem[];
  busy: boolean;
  setBusy: (value: boolean) => void;
  onOpen: () => void;
  onDone: (count: number, failed: boolean) => void | Promise<void>;
}

/**
 * The bulk price list: one screen for a section's prices, sent together.
 *
 * "Together" is the screen, not the row. The database keeps one pending row per
 * item, so a section of fifty repriced dishes is fifty pending rows that an
 * admin still approves one at a time; the constraint is per item, not per
 * vendor, which is why this path exists next to the per-card sheet. Items with
 * sizes are left to the card, because a bulk field cannot say which size moved.
 */
export function useBulkPrices({ vendorId, items, busy, setBusy, onOpen, onDone }: Options) {
  const [priceDrafts, setPriceDrafts] = useState<Record<string, string> | null>(null);
  const [priceProblem, setPriceProblem] = useState<'badPrice' | 'noChange' | null>(null);

  const priceItems = useMemo(() => items.filter((item) => item.variants.length === 1), [items]);

  const openPrices = useCallback(() => {
    onOpen();
    setPriceProblem(null);
    setPriceDrafts(
      Object.fromEntries(priceItems.map((item) => [item.id, priceInputText(item.variants[0].pricePiasters)])),
    );
  }, [onOpen, priceItems]);

  const closePrices = useCallback(() => {
    setPriceDrafts(null);
    setPriceProblem(null);
  }, []);

  const setPrice = useCallback((itemId: string, text: string) => {
    setPriceDrafts((current) => (current ? { ...current, [itemId]: text } : current));
    setPriceProblem(null);
  }, []);

  const edits = useMemo(() => {
    const out: Array<{ edit: ItemEdit; problem: 'badPrice' | null }> = [];
    if (!priceDrafts) return out;
    for (const item of priceItems) {
      const text = priceDrafts[item.id];
      if (text === undefined || item.pendingEdit) continue;
      const base = draftFor(item);
      const result = sheetEdit(
        item,
        { ...base, prices: { ...base.prices, [item.variants[0].id]: text } },
        parsePricePiasters,
      );
      if (result.problem === 'badPrice') return [{ edit: null as unknown as ItemEdit, problem: 'badPrice' }];
      if (result.edit) out.push({ edit: result.edit, problem: null });
    }
    return out;
  }, [priceDrafts, priceItems]);

  const badPrice = edits.some((entry) => entry.problem === 'badPrice');
  const priceCount = badPrice ? 0 : edits.length;

  const sendPrices = useCallback(() => {
    if (!vendorId || !priceDrafts || busy) return;
    if (badPrice) {
      setPriceProblem('badPrice');
      return;
    }
    const list = edits.map((entry) => entry.edit);
    if (list.length === 0) {
      setPriceProblem('noChange');
      return;
    }
    setBusy(true);
    void (async () => {
      let sent = 0;
      let failed = false;
      for (const edit of list) {
        try {
          await menuRepository.submitItemEdit(vendorId, edit);
          sent += 1;
        } catch {
          failed = true;
        }
      }
      setBusy(false);
      setPriceDrafts(null);
      await onDone(sent, failed);
    })();
  }, [badPrice, busy, edits, onDone, priceDrafts, setBusy, vendorId]);

  return { priceDrafts, priceProblem, priceCount, openPrices, closePrices, setPrice, sendPrices };
}
