'use client';

import {
  createContext,
  useCallback,
  useContext,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import {
  BUSY_PAUSE_CHOICE,
  WEEK_DAYS,
  pauseEndClock,
  type DayHours,
  type PauseChoice,
} from '../domain/branch-status';

export interface BranchStatusValue {
  /** The branch takes orders at all (the Open/Closed switch). */
  isOpen: boolean;
  /** Cairo clock time the current pause ends at, or null when not paused. */
  pausedUntil: string | null;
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
  const [pausedUntil, setPausedUntil] = useState<string | null>(null);
  const [days, setDays] = useState<DayHours[]>(WEEK_DAYS);
  const [savedDays, setSavedDays] = useState<DayHours[]>(WEEK_DAYS);

  const toggleOpen = useCallback(() => setIsOpen((value) => !value), []);

  const pause = useCallback(
    (choice: PauseChoice) => setPausedUntil(pauseEndClock(choice.minutes, Date.now(), days)),
    [days],
  );

  const resume = useCallback(() => setPausedUntil(null), []);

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
