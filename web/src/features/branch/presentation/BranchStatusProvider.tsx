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
  WEEK_DAYS,
  branchClock,
  pauseEndAt,
  type DayHours,
  type PauseChoice,
} from '../domain/branch-status';

export interface BranchStatusValue {
  /** The branch takes orders at all (the Open/Closed switch). */
  isOpen: boolean;
  /** Epoch instant the current pause ends at, or null when not paused. */
  pausedUntil: number | null;
  /** That instant as a Cairo clock time, ready to print. */
  pausedUntilClock: string | null;
  /** Open and not paused: the one answer the board and the shell both use. */
  takingOrders: boolean;
  days: DayHours[];
  dirty: boolean;
  toggleOpen: () => void;
  pause: (choice: PauseChoice) => void;
  resume: () => void;
  setDay: (key: DayHours['key'], patch: Partial<DayHours>) => void;
  save: () => void;
}

const BranchStatusContext = createContext<BranchStatusValue | null>(null);

export function BranchStatusProvider({ children }: { children: ReactNode }) {
  const [isOpen, setIsOpen] = useState(true);
  const [pausedUntil, setPausedUntil] = useState<number | null>(null);
  const [days, setDays] = useState<DayHours[]>(WEEK_DAYS);
  const [savedDays, setSavedDays] = useState<DayHours[]>(WEEK_DAYS);

  const toggleOpen = useCallback(() => {
    setIsOpen((value) => {
      // Closing the branch ends any pause with it: a closed branch has nothing
      // to pause, and the Busy switch should not stay on behind a Closed pill.
      if (value) setPausedUntil(null);
      return !value;
    });
  }, []);

  const pause = useCallback(
    (choice: PauseChoice) => setPausedUntil(pauseEndAt(choice.minutes, Date.now(), days)),
    [days],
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

  const setDay = useCallback((key: DayHours['key'], patch: Partial<DayHours>) => {
    setDays((current) => current.map((day) => (day.key === key ? { ...day, ...patch } : day)));
  }, []);

  const save = useCallback(() => setSavedDays(days), [days]);

  const dirty = useMemo(
    () => JSON.stringify(days) !== JSON.stringify(savedDays),
    [days, savedDays],
  );

  const value = useMemo<BranchStatusValue>(
    () => ({
      isOpen,
      pausedUntil,
      pausedUntilClock: pausedUntil === null ? null : branchClock(new Date(pausedUntil)),
      takingOrders: isOpen && pausedUntil === null,
      days,
      dirty,
      toggleOpen,
      pause,
      resume,
      setDay,
      save,
    }),
    [isOpen, pausedUntil, days, dirty, toggleOpen, pause, resume, setDay, save],
  );

  return <BranchStatusContext.Provider value={value}>{children}</BranchStatusContext.Provider>;
}

export function useBranchStatus(): BranchStatusValue {
  const value = useContext(BranchStatusContext);
  if (!value) throw new Error('useBranchStatus must be used inside BranchStatusProvider');
  return value;
}

export { BUSY_PAUSE_CHOICE };
