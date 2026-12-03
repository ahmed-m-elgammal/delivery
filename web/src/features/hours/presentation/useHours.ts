'use client';

import { useCallback, useMemo, useState } from 'react';
import { pauseEndsAt, WEEK_DAYS, type DayHours, type PauseChoice } from '../domain/hours';

/** Index into WEEK_DAYS (which starts on Saturday) for a calendar date. */
function todayIndex(date: Date): number {
  return (date.getDay() + 1) % 7;
}

export interface HoursState {
  days: DayHours[];
  savedDays: DayHours[];
  dirty: boolean;
  isOpen: boolean;
  pausedUntil: string | null;
  pausedLabelKey: string | null;
  setDay: (key: DayHours['key'], patch: Partial<DayHours>) => void;
  toggleOpen: () => void;
  pause: (choice: PauseChoice) => void;
  resume: () => void;
  save: () => void;
}

/**
 * Hours screen state. Opening hours and the open switch will be settings rows
 * and a branch flag written through the API; here they are local state so the
 * review build can show every state, and Save reports what would be written.
 */
export function useHours(): HoursState {
  const [days, setDays] = useState<DayHours[]>(WEEK_DAYS);
  const [savedDays, setSavedDays] = useState<DayHours[]>(WEEK_DAYS);
  const [isOpen, setIsOpen] = useState(true);
  const [pauseEnd, setPauseEnd] = useState<string | null>(null);
  const [pausedLabelKey, setPausedLabelKey] = useState<string | null>(null);

  const setDay = useCallback((key: DayHours['key'], patch: Partial<DayHours>) => {
    setDays((current) => current.map((day) => (day.key === key ? { ...day, ...patch } : day)));
  }, []);

  const toggleOpen = useCallback(() => setIsOpen((value) => !value), []);

  const pause = useCallback((choice: PauseChoice) => {
    const today = WEEK_DAYS[todayIndex(new Date())];
    setPauseEnd(pauseEndsAt(choice.minutes, Date.now(), today));
    setPausedLabelKey(choice.labelKey);
  }, []);

  const resume = useCallback(() => {
    setPauseEnd(null);
    setPausedLabelKey(null);
  }, []);

  const save = useCallback(() => setSavedDays(days), [days]);

  const dirty = useMemo(
    () => JSON.stringify(days) !== JSON.stringify(savedDays),
    [days, savedDays],
  );

  return {
    days,
    savedDays,
    dirty,
    isOpen,
    pausedUntil: pauseEnd,
    pausedLabelKey,
    setDay,
    toggleOpen,
    pause,
    resume,
    save,
  };
}
