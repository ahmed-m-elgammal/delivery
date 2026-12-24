'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { WEEK_DAYS, type DayHours, type DayKey } from '@/features/branch/domain/branch-status';
import { HoursError, hoursRepository } from '../data';
import {
  addDays,
  cairoDayIso,
  cairoDayStart,
  closureCovers,
  currentWindowEndAt,
  rowsToWeek,
  weekSaveBlocker,
  weekToRows,
  type ClosureRow,
  type HoursFailure,
} from '../domain/hours';

export interface ClosureDraft {
  /** First day the branch is closed, as 'YYYY-MM-DD'. */
  startDay: string;
  /** Last day it is closed, inclusive. */
  endDay: string;
  reasonAr: string;
  reasonEn: string;
}

export interface HoursEditorState {
  loading: boolean;
  saving: boolean;
  /** The closure being removed right now. */
  busyClosureId: string | null;
  days: DayHours[];
  closures: ClosureRow[];
  /** Days the table holds more than one window for; a save replaces them. */
  split: DayKey[];
  dirty: boolean;
  saved: boolean;
  error: HoursFailure | null;
  setDay: (key: DayKey, patch: Partial<DayHours>) => void;
  save: () => Promise<void>;
  addClosure: (draft: ClosureDraft) => Promise<boolean>;
  removeClosure: (id: string) => Promise<void>;
  /** Close the branch from now until its current window ends (or midnight). */
  closeNow: () => Promise<boolean>;
  /** Drop the closure that is covering now, so the branch opens again. */
  reopenNow: () => Promise<void>;
  reload: () => Promise<void>;
}

const sameWeek = (a: DayHours[], b: DayHours[]) => JSON.stringify(a) === JSON.stringify(b);

/**
 * The week and the closures of one branch, read from and written to the
 * functions in migration 0042. A save moves the baseline only after the server
 * accepted it, so a refusal leaves the unsaved line in place.
 */
export function useHoursEditor(branchId: string): HoursEditorState {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [busyClosureId, setBusyClosureId] = useState<string | null>(null);
  const [baseline, setBaseline] = useState<DayHours[]>(WEEK_DAYS);
  const [days, setDays] = useState<DayHours[]>(WEEK_DAYS);
  const [closures, setClosures] = useState<ClosureRow[]>([]);
  const [split, setSplit] = useState<DayKey[]>([]);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState<HoursFailure | null>(null);

  const load = useCallback(async () => {
    if (!branchId) {
      setLoading(false);
      return;
    }
    setLoading(true);
    try {
      const { rows, closures: savedClosures } = await hoursRepository.load(branchId);
      const week = rowsToWeek(rows);
      setBaseline(week.days);
      setDays(week.days);
      setSplit(week.split);
      setClosures(savedClosures);
      setError(null);
    } catch (caught) {
      setError(caught instanceof HoursError ? caught.code : 'failed');
    } finally {
      setLoading(false);
    }
  }, [branchId]);

  useEffect(() => {
    void load();
  }, [load]);

  const setDay = useCallback((key: DayKey, patch: Partial<DayHours>) => {
    setSaved(false);
    setDays((current) => current.map((day) => (day.key === key ? { ...day, ...patch } : day)));
  }, []);

  const save = useCallback(async () => {
    if (saving) return;
    // a week with every day off would send nothing and save nothing; saying so
    // is the point, because the server answers that save with success
    const blocker = weekSaveBlocker(days);
    if (blocker) {
      setSaved(false);
      setError(blocker);
      return;
    }
    setSaving(true);
    setError(null);
    try {
      await hoursRepository.saveWeek(branchId, weekToRows(days));
      setBaseline(days);
      // the week the server holds is one window per day now
      setSplit([]);
      setSaved(true);
    } catch (caught) {
      setError(caught instanceof HoursError ? caught.code : 'failed');
    } finally {
      setSaving(false);
    }
  }, [branchId, days, saving]);

  const addClosure = useCallback(
    async (draft: ClosureDraft) => {
      setError(null);
      if (draft.startDay === '' || draft.endDay === '' || draft.endDay < draft.startDay) {
        setError('invalidWindow');
        return false;
      }
      try {
        // a closure covers whole Cairo days: from the first day's midnight to
        // the midnight after the last one
        const created = await hoursRepository.addClosure(branchId, {
          startsAt: new Date(cairoDayStart(draft.startDay)).toISOString(),
          endsAt: new Date(cairoDayStart(addDays(draft.endDay, 1))).toISOString(),
          reasonAr: draft.reasonAr.trim(),
          reasonEn: draft.reasonEn.trim(),
        });
        setClosures((current) =>
          [...current, created].sort((a, b) => a.startsAt.localeCompare(b.startsAt)),
        );
        return true;
      } catch (caught) {
        setError(caught instanceof HoursError ? caught.code : 'failed');
        return false;
      }
    },
    [branchId],
  );

  const removeClosure = useCallback(async (id: string) => {
    if (busyClosureId) return;
    setBusyClosureId(id);
    setError(null);
    try {
      await hoursRepository.removeClosure(id);
      setClosures((current) => current.filter((closure) => closure.id !== id));
    } catch (caught) {
      setError(caught instanceof HoursError ? caught.code : 'failed');
    } finally {
      setBusyClosureId(null);
    }
  }, [busyClosureId]);

  const closeNow = useCallback(async () => {
    const at = Date.now();
    const end =
      currentWindowEndAt(days, closures, at) ?? cairoDayStart(addDays(cairoDayIso(at), 1));
    setError(null);
    try {
      const created = await hoursRepository.addClosure(branchId, {
        startsAt: new Date(at).toISOString(),
        endsAt: new Date(end).toISOString(),
        reasonAr: '',
        reasonEn: '',
      });
      setClosures((current) =>
        [...current, created].sort((a, b) => a.startsAt.localeCompare(b.startsAt)),
      );
      return true;
    } catch (caught) {
      setError(caught instanceof HoursError ? caught.code : 'failed');
      return false;
    }
  }, [branchId, closures, days]);

  const reopenNow = useCallback(async () => {
    const at = Date.now();
    const covering = closures.filter((closure) => closureCovers([closure], at));
    for (const closure of covering) {
      try {
        await hoursRepository.removeClosure(closure.id);
        setClosures((current) => current.filter((row) => row.id !== closure.id));
      } catch (caught) {
        setError(caught instanceof HoursError ? caught.code : 'failed');
        return;
      }
    }
  }, [closures]);

  const dirty = useMemo(() => !sameWeek(days, baseline), [days, baseline]);

  return {
    loading,
    saving,
    busyClosureId,
    days,
    closures,
    split,
    dirty,
    saved,
    error,
    setDay,
    save,
    addClosure,
    removeClosure,
    closeNow,
    reopenNow,
    reload: load,
  };
}

/** Today in Cairo, as the closure form starts from. */
export function todayInCairo(): string {
  return cairoDayIso(Date.now());
}
