'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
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
  const [baseline, setBaseline] = useState<Branch>(BRANCH);
  const [draft, setDraft] = useState<Branch>(BRANCH);
  const [saved, setSaved] = useState(false);

  // The review build can hide the fixture's holidays so the empty state is
  // reachable. This is read after mount, so the first client render matches the
  // prerendered HTML and React does not report a hydration mismatch.
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    if (params.get('closures') !== 'none') return;
    const withoutClosures: Branch = { ...BRANCH, closures: [] };
    setBaseline(withoutClosures);
    setDraft(withoutClosures);
  }, []);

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

  // Save moves the baseline up to the form, so the unsaved line clears and the
  // button goes back to disabled instead of staying live against a fixture.
  const save = useCallback(() => {
    setBaseline(draft);
    setSaved(true);
  }, [draft]);

  const dirty = useMemo(() => !same(draft, baseline), [draft, baseline]);

  return { draft, dirty, saved, setName, setAddress, setPrepTime, save };
}
