'use client';

import { useCallback, useRef, useState } from 'react';
import { parseDelimited } from '@/features/menu-import/domain/csv';
import { actingStoreId } from '@/features/session/data/acting-store';
import {
  planAttachment,
  rowsToAttach,
  rowsToFix,
  type AttachCounts,
  type AttachPlan,
  type MapRow,
  type PlannedRow,
  type ShopCategory,
  type ShopItem,
} from '../domain/attachRows';
import { AttachError, photoAttachGateway, type AttachFailure } from '../data';

export type AttachStep = 'input' | 'working' | 'done';

/** The header words the map tool writes, and the ones a hand-made file tends to use. */
const HEADERS: Record<string, 'name' | 'category' | 'photo'> = {
  name_en: 'name',
  name: 'name',
  category: 'category',
  photo: 'photo',
  image: 'photo',
};

/** The map's rows, read the way the menu import reads a sheet: header first, then one row each. */
export function parseMap(rows: string[][]): MapRow[] {
  const header = (rows[0] ?? []).map((cell) => HEADERS[cell.trim().toLowerCase()] ?? null);
  const nameAt = header.indexOf('name');
  const categoryAt = header.indexOf('category');
  const photoAt = header.indexOf('photo');
  if (nameAt === -1 || categoryAt === -1 || photoAt === -1) return [];
  const out: MapRow[] = [];
  for (let i = 1; i < rows.length; i += 1) {
    const row = rows[i] as string[];
    const name = (row[nameAt] ?? '').trim();
    const category = (row[categoryAt] ?? '').trim();
    const photo = (row[photoAt] ?? '').trim();
    if (name === '' && category === '' && photo === '') continue;
    out.push({ line: i + 1, name, category, photo });
  }
  return out;
}

export interface PhotoAttachState {
  step: AttachStep;
  /** False when this build cannot reach the picture storage. */
  connected: boolean;
  fileName: string | null;
  plan: AttachPlan | null;
  replaceExisting: boolean;
  loading: boolean;
  done: number;
  total: number;
  stopped: boolean;
  error: AttachFailure | 'noGateway' | 'unreadable' | 'noSession' | null;
  /** The row the run stopped on, so the message can name it. */
  failedRow: PlannedRow | null;
  /** The plan's counts, kept live: a row skipped at run time moves from attach to notInBucket. */
  counts: AttachCounts | null;
  leftOut: PlannedRow[];
  /** True in a build with a sample map: the demo build, not a configured one. */
  canSample: boolean;
  chooseFile: (file: File) => Promise<void>;
  useSample: () => Promise<void>;
  setReplaceExisting: (next: boolean) => void;
  apply: () => Promise<void>;
  stop: () => void;
  startOver: () => void;
}

/**
 * Bulk photo attach state: choose the map, check it against the shop's items,
 * confirm, then write one item at a time.
 *
 * Nothing is written before confirm, and the only write is set_item_photo, which
 * changes an item's picture and nothing else. Each picture key is confirmed with
 * the storage gateway first, because the worker is the only writer of the bucket
 * and so the only thing that can say a key is really there.
 *
 * Stopping is a ref, not state: the loop reads it between rows, and a state value
 * captured when the run started would never see the click.
 */
export function usePhotoAttach(): PhotoAttachState {
  const [step, setStep] = useState<AttachStep>('input');
  const [fileName, setFileName] = useState<string | null>(null);
  const [plan, setPlan] = useState<AttachPlan | null>(null);
  const [replaceExisting, setReplace] = useState(false);
  const [loading, setLoading] = useState(false);
  const [done, setDone] = useState(0);
  const [total, setTotal] = useState(0);
  const [stopped, setStopped] = useState(false);
  const [leftOut, setLeftOut] = useState<PlannedRow[]>([]);
  const [counts, setCounts] = useState<AttachCounts | null>(null);
  const [failedRow, setFailedRow] = useState<PlannedRow | null>(null);
  const [error, setError] = useState<PhotoAttachState['error']>(null);
  const shop = useRef<{ vendorId: string; items: ShopItem[]; categories: ShopCategory[] } | null>(null);
  const stopRequested = useRef(false);

  const planText = useCallback(
    async (text: string, name: string) => {
      setFileName(name);
      setPlan(null);
      setError(null);
      const rows = parseMap(parseDelimited(text));
      const vendorId = actingStoreId() ?? photoAttachGateway?.shopId ?? null;
      if (!photoAttachGateway) {
        setError('noGateway');
        return;
      }
      if (!vendorId) {
        setError('noSession');
        return;
      }
      if (rows.length === 0) {
        setError('unreadable');
        return;
      }
      setLoading(true);
      try {
        const [items, categories] = await Promise.all([
          photoAttachGateway.items(vendorId),
          photoAttachGateway.categories(vendorId),
        ]);
        shop.current = { vendorId, items, categories };
        setPlan(planAttachment({ rows, items, categories, vendorId, replaceExisting }));
      } catch (failure) {
        setError(failure instanceof AttachError ? failure.code : 'failed');
      } finally {
        setLoading(false);
      }
    },
    [replaceExisting],
  );

  const chooseFile = useCallback(
    async (file: File) => {
      await planText(await file.text(), file.name);
    },
    [planText],
  );

  /** The demo build's own map: one row for each way the screen can refuse. */
  const useSample = useCallback(async () => {
    const sample = await photoAttachGateway?.sampleMap?.();
    if (sample) await planText(sample.text, sample.name);
  }, [planText]);

  const setReplaceExisting = useCallback(
    (next: boolean) => {
      setReplace(next);
      const held = shop.current;
      if (!held || !plan) return;
      setPlan(
        planAttachment({
          rows: plan.rows.map(({ line, name, category, photo }) => ({ line, name, category, photo })),
          items: held.items,
          categories: held.categories,
          vendorId: held.vendorId,
          replaceExisting: next,
        }),
      );
    },
    [plan],
  );

  const apply = useCallback(async () => {
    const held = shop.current;
    if (!photoAttachGateway || !plan || !held) return;
    const rows = rowsToAttach(plan);
    setTotal(rows.length);
    setDone(0);
    setStopped(false);
    setError(null);
    setLeftOut(rowsToFix(plan));
    setCounts({ ...plan.counts });
    setFailedRow(null);
    setStep('working');
    stopRequested.current = false;
    let written = 0;
    for (const row of rows) {
      if (stopRequested.current) {
        setStopped(true);
        break;
      }
      // the bucket is asked first, and "I could not tell" stops the run instead of
      // being read as "the picture is missing": a spent session must not report
      // 3,918 rows as absent
      const verdict = await photoAttachGateway.checkKey(row.photo.trim());
      if (verdict === 'error') {
        setFailedRow(row);
        setError('failed');
        break;
      }
      if (verdict === 'absent') {
        setLeftOut((current) => [...current, { ...row, status: 'notInBucket' as const }]);
        setCounts((current) =>
          current ? { ...current, attach: current.attach - 1, notInBucket: current.notInBucket + 1 } : current,
        );
        continue;
      }
      try {
        await photoAttachGateway.setPhoto(row.itemId as string, row.photo.trim());
        written += 1;
        setDone(written);
      } catch (failure) {
        setFailedRow(row);
        setError(failure instanceof AttachError ? failure.code : 'failed');
        break;
      }
    }
    setStep('done');
  }, [plan]);

  const stop = useCallback(() => {
    stopRequested.current = true;
  }, []);
  const startOver = useCallback(() => {
    shop.current = null;
    setFileName(null);
    setPlan(null);
    setDone(0);
    setTotal(0);
    setStopped(false);
    setLeftOut([]);
    setCounts(null);
    setFailedRow(null);
    setError(null);
    setStep('input');
  }, []);

  return {
    step,
    connected: photoAttachGateway !== null,
    fileName,
    plan,
    replaceExisting,
    loading,
    done,
    total,
    stopped,
    error,
    leftOut,
    failedRow,
    counts,
    canSample: typeof photoAttachGateway?.sampleMap === 'function',
    chooseFile,
    useSample,
    setReplaceExisting,
    apply,
    stop,
    startOver,
  };
}
