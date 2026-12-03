'use client';

import { useCallback, useMemo, useState } from 'react';
import type { Locale } from '@/i18n';
import { BRANCH, clampPrepTime, type Branch } from '../domain/branch';

export interface BranchState {
  /** What the form holds now, including edits that are not saved yet. */
  draft: Branch;
  /** True when the form differs from the row the screen started from. */
  dirty: boolean;
  /** True after Save, until the next edit. */
  saved: boolean;
  setName: (value: string, locale: Locale) => void;
  setAddress: (value: string, locale: Locale) => void;
  setPrepTime: (minutes: number) => void;
  save: () => void;
}

const same = (a: Branch, b: Branch) =>
  a.nameAr === b.nameAr
  && a.nameEn === b.nameEn
  && a.addressAr === b.addressAr
  && a.addressEn === b.addressEn
  && a.prepTimeMin === b.prepTimeMin;

export function useBranch(): BranchState {
  const [draft, setDraft] = useState<Branch>(BRANCH);
  const [saved, setSaved] = useState(false);

  const edit = useCallback((change: (current: Branch) => Branch) => {
    setDraft(change);
    setSaved(false);
  }, []);

  // Each language edits its own field: typing the English name never rewrites
  // the Arabic one the vendor typed.
  const setName = useCallback(
    (value: string, locale: Locale) =>
      edit((current) =>
        locale === 'ar' ? { ...current, nameAr: value } : { ...current, nameEn: value },
      ),
    [edit],
  );

  const setAddress = useCallback(
    (value: string, locale: Locale) =>
      edit((current) =>
        locale === 'ar' ? { ...current, addressAr: value } : { ...current, addressEn: value },
      ),
    [edit],
  );

  const setPrepTime = useCallback(
    (minutes: number) =>
      edit((current) => ({ ...current, prepTimeMin: clampPrepTime(minutes) })),
    [edit],
  );

  const save = useCallback(() => setSaved(true), []);

  const dirty = useMemo(() => !same(draft, BRANCH), [draft]);

  return { draft, dirty, saved, setName, setAddress, setPrepTime, save };
}
