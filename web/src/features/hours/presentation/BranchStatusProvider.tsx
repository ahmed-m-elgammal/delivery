'use client';

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import {
  BUSY_PAUSE_CHOICE,
  branchClock,
  pauseEndAt,
  type DayHours,
  type DayKey,
  type PauseChoice,
} from '@/features/branch/domain/branch-status';
import { useVendorIdentity } from '@/features/session/presentation/VendorSessionProvider';
import { closureCovers, isOpenAt, type ClosureRow, type HoursFailure } from '../domain/hours';
import { busyRepository } from '../data';
import { BusyError, type BusyState } from '../data/busy-repository';
import { useHoursEditor, type ClosureDraft } from './useHoursEditor';

export { BUSY_PAUSE_CHOICE };

export interface BranchStatusValue {
  /**
   * The branch takes orders at this moment: inside one of its saved windows and
   * not inside a closure. It is read from the same rule vendor_is_open applies,
   * never a switch that can disagree with what place_order enforces.
   */
  isOpen: boolean;
  /** True when a closure is what keeps the branch closed right now. */
  closedByClosure: boolean;
  /** True while the vendor paused new orders on the server (0057). */
  paused: boolean;
  /** Epoch instant the current pause ends at, or null when it has no end. */
  pausedUntil: number | null;
  /** That instant as a Cairo clock time, ready to print. */
  pausedUntilClock: string | null;
  /** Open and not paused: the one answer the board and the shell both use. */
  takingOrders: boolean;
  /** True while a pause is being written to the server. */
  busySaving: boolean;
  /** The server's code when the pause could not be written. */
  busyError: string | null;
  days: DayHours[];
  /** Days the saved week holds more than one window for. */
  split: DayKey[];
  closures: ClosureRow[];
  loading: boolean;
  saving: boolean;
  busyClosureId: string | null;
  dirty: boolean;
  saved: boolean;
  error: HoursFailure | null;
  setDay: (key: DayKey, patch: Partial<DayHours>) => void;
  save: () => Promise<void>;
  addClosure: (draft: ClosureDraft) => Promise<boolean>;
  removeClosure: (id: string) => Promise<void>;
  closeNow: () => Promise<boolean>;
  reopenNow: () => Promise<void>;
  pause: (choice: PauseChoice) => void;
  resume: () => void;
}

const BranchStatusContext = createContext<BranchStatusValue | null>(null);

/** How often the open/closed answer is recomputed while the dashboard is open. */
const CLOCK_TICK_MS = 30_000;
/** The longest pause the server accepts, in minutes (0057). */
const MAX_PAUSE_MINUTES = 1440;

export function BranchStatusProvider({ children }: { children: ReactNode }) {
  // The signed-in vendor's branch, from the vendor session. Empty on screens
  // with no vendor (admin); the editor reads nothing then.
  const { vendor } = useVendorIdentity();
  const editor = useHoursEditor(vendor?.branchId ?? '');
  const vendorId = vendor?.id ?? '';
  // The pause is the server's, not this tab's: it survives a reload and shows
  // the same on every device the vendor signs in on.
  const [busy, setBusy] = useState<BusyState | null>(null);
  const [busySaving, setBusySaving] = useState(false);
  const [busyError, setBusyError] = useState<string | null>(null);
  const [now, setNow] = useState<number | null>(null);

  // The clock starts after mount, so the prerendered HTML and the first client
  // render agree; before that the branch shows as open, as it always has.
  useEffect(() => {
    setNow(Date.now());
    const id = window.setInterval(() => setNow(Date.now()), CLOCK_TICK_MS);
    return () => window.clearInterval(id);
  }, []);

  useEffect(() => {
    if (!vendorId) return undefined;
    let alive = true;
    busyRepository
      .read(vendorId)
      .then((state) => {
        if (alive) setBusy(state);
      })
      .catch((error) => {
        if (alive) setBusyError(error instanceof BusyError ? error.code : 'unknown');
      });
    return () => {
      alive = false;
    };
  }, [vendorId]);

  const writeBusy = useCallback(
    async (nextBusy: boolean, minutes: number | null) => {
      if (!vendorId) return;
      setBusySaving(true);
      setBusyError(null);
      try {
        setBusy(await busyRepository.set(vendorId, nextBusy, minutes));
      } catch (error) {
        setBusyError(error instanceof BusyError ? error.code : 'unknown');
      } finally {
        setBusySaving(false);
      }
    },
    [vendorId],
  );

  const isOpen = useMemo(
    () => (now === null ? true : isOpenAt(editor.days, editor.closures, now)),
    [editor.days, editor.closures, now],
  );

  const closedByClosure = useMemo(
    () => (now === null ? false : closureCovers(editor.closures, now)),
    [editor.closures, now],
  );

  const pause = useCallback(
    (choice: PauseChoice) => {
      const nowMs = Date.now();
      // A pause that runs to the end of the day is the close instant the week
      // already gives us; the server takes minutes, so it is one number.
      const minutes =
        choice.minutes > 0
          ? choice.minutes
          : Math.max(
              1,
              Math.min(
                MAX_PAUSE_MINUTES,
                Math.ceil((pauseEndAt(0, nowMs, editor.days) - nowMs) / 60_000),
              ),
            );
      void writeBusy(true, minutes);
    },
    [editor.days, writeBusy],
  );

  const resume = useCallback(() => void writeBusy(false, null), [writeBusy]);

  const pausedUntil = useMemo(() => {
    if (!busy?.isBusy || !busy.untilIso) return null;
    const at = Date.parse(busy.untilIso);
    return Number.isNaN(at) ? null : at;
  }, [busy]);

  const paused = busy?.isBusy === true;

  // A pause with an end time ends by itself. The server computes the same
  // answer on the next read; this only stops the screen from showing a pause
  // that has already run out.
  useEffect(() => {
    if (!paused || pausedUntil === null) return undefined;
    const check = () => {
      if (Date.now() >= pausedUntil) setBusy({ isBusy: false, untilIso: null });
    };
    check();
    const id = window.setInterval(check, 15_000);
    return () => window.clearInterval(id);
  }, [paused, pausedUntil]);

  const value = useMemo<BranchStatusValue>(
    () => ({
      isOpen,
      closedByClosure,
      paused,
      pausedUntil,
      pausedUntilClock: pausedUntil === null ? null : branchClock(new Date(pausedUntil)),
      takingOrders: isOpen && !paused,
      busySaving,
      busyError,
      days: editor.days,
      split: editor.split,
      closures: editor.closures,
      loading: editor.loading,
      saving: editor.saving,
      busyClosureId: editor.busyClosureId,
      dirty: editor.dirty,
      saved: editor.saved,
      error: editor.error,
      setDay: editor.setDay,
      save: editor.save,
      addClosure: editor.addClosure,
      removeClosure: editor.removeClosure,
      closeNow: editor.closeNow,
      reopenNow: editor.reopenNow,
      pause,
      resume,
    }),
    [isOpen, closedByClosure, paused, pausedUntil, busySaving, busyError, editor, pause, resume],
  );

  return <BranchStatusContext.Provider value={value}>{children}</BranchStatusContext.Provider>;
}

export function useBranchStatus(): BranchStatusValue {
  const value = useContext(BranchStatusContext);
  if (!value) throw new Error('useBranchStatus must be used inside BranchStatusProvider');
  return value;
}
