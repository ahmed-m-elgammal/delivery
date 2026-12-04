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
  /** Epoch instant the current pause ends at, or null when not paused. */
  pausedUntil: number | null;
  /** That instant as a Cairo clock time, ready to print. */
  pausedUntilClock: string | null;
  /** Open and not paused: the one answer the board and the shell both use. */
  takingOrders: boolean;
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

export function BranchStatusProvider({ children }: { children: ReactNode }) {
  // The signed-in vendor's branch, from the vendor session. Empty on screens
  // with no vendor (admin); the editor reads nothing then.
  const { vendor } = useVendorIdentity();
  const editor = useHoursEditor(vendor?.branchId ?? '');
  const [pausedUntil, setPausedUntil] = useState<number | null>(null);
  const [now, setNow] = useState<number | null>(null);

  // The clock starts after mount, so the prerendered HTML and the first client
  // render agree; before that the branch shows as open, as it always has.
  useEffect(() => {
    setNow(Date.now());
    const id = window.setInterval(() => setNow(Date.now()), CLOCK_TICK_MS);
    return () => window.clearInterval(id);
  }, []);

  const isOpen = useMemo(
    () => (now === null ? true : isOpenAt(editor.days, editor.closures, now)),
    [editor.days, editor.closures, now],
  );

  const closedByClosure = useMemo(
    () => (now === null ? false : closureCovers(editor.closures, now)),
    [editor.closures, now],
  );

  const pause = useCallback(
    (choice: PauseChoice) => setPausedUntil(pauseEndAt(choice.minutes, Date.now(), editor.days)),
    [editor.days],
  );

  const resume = useCallback(() => setPausedUntil(null), []);

  // A pause ends on its own: check the clock while one is running and clear it
  // when the instant passes, so the board starts taking orders again.
  useEffect(() => {
    if (pausedUntil === null) return undefined;
    const check = () => {
      if (Date.now() >= pausedUntil) setPausedUntil(null);
    };
    check();
    const id = window.setInterval(check, 15_000);
    return () => window.clearInterval(id);
  }, [pausedUntil]);

  const value = useMemo<BranchStatusValue>(
    () => ({
      isOpen,
      closedByClosure,
      pausedUntil,
      pausedUntilClock: pausedUntil === null ? null : branchClock(new Date(pausedUntil)),
      takingOrders: isOpen && pausedUntil === null,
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
    [isOpen, closedByClosure, pausedUntil, editor, pause, resume],
  );

  return <BranchStatusContext.Provider value={value}>{children}</BranchStatusContext.Provider>;
}

export function useBranchStatus(): BranchStatusValue {
  const value = useContext(BranchStatusContext);
  if (!value) throw new Error('useBranchStatus must be used inside BranchStatusProvider');
  return value;
}
