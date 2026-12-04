'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import type { Locale } from '@/i18n';
import { BranchError, branchRepository } from '../data';
import {
  MAX_PHONES,
  clampPrepTime,
  isValidPhone,
  normalizePhone,
  validateBranch,
  type Branch,
  type BranchFailure,
} from '../domain/branch';

export interface BranchState {
  loading: boolean;
  saving: boolean;
  /** Null until the row has loaded. */
  draft: Branch | null;
  /** True when the form differs from the row the server holds. */
  dirty: boolean;
  /** True after a save the server accepted, until the next edit. */
  saved: boolean;
  error: BranchFailure | null;
  /** What is typed in the add-a-phone box. */
  phoneInput: string;
  /** The add-a-phone box holds something that cannot be added, or is full. */
  phoneBlocked: boolean;
  setName: (value: string, locale: Locale) => void;
  setAddress: (value: string, locale: Locale) => void;
  setPrepTime: (minutes: number) => void;
  setPhoneInput: (value: string) => void;
  addPhone: () => void;
  removePhone: (phone: string) => void;
  save: () => Promise<void>;
  reload: () => Promise<void>;
}

const same = (a: Branch, b: Branch) =>
  a.nameAr === b.nameAr
  && a.nameEn === b.nameEn
  && a.addressAr === b.addressAr
  && a.addressEn === b.addressEn
  && a.prepTimeMin === b.prepTimeMin
  && a.phones.join('|') === b.phones.join('|');

/**
 * The branch row of the signed-in vendor, read from and written to Supabase.
 * A save moves the baseline only after the server accepted it, so a refusal
 * leaves the unsaved line and the typed values in place.
 */
export function useBranch(branchId: string): BranchState {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [baseline, setBaseline] = useState<Branch | null>(null);
  const [draft, setDraft] = useState<Branch | null>(null);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState<BranchFailure | null>(null);
  const [phoneInput, setPhoneInput] = useState('');

  const load = useCallback(async () => {
    setLoading(true);
    try {
      // the gate keeps a person with no branch off this screen; an empty id is never queried
      if (branchId === '') throw new BranchError('branchNotFound');
      const branch = await branchRepository.load(branchId);
      setBaseline(branch);
      setDraft(branch);
      setError(null);
    } catch (caught) {
      setError(caught instanceof BranchError ? caught.code : 'failed');
    } finally {
      setLoading(false);
    }
  }, [branchId]);

  useEffect(() => {
    void load();
  }, [load]);

  const edit = useCallback((change: (current: Branch) => Branch) => {
    setDraft((current) => (current ? change(current) : current));
    setSaved(false);
    setError(null);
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

  const typed = normalizePhone(phoneInput);
  const phoneBlocked =
    draft === null
    || draft.phones.length >= MAX_PHONES
    || (typed !== '' && (!isValidPhone(typed) || draft.phones.includes(typed)));

  const addPhone = useCallback(() => {
    if (typed === '' || phoneBlocked) return;
    edit((current) => ({ ...current, phones: [...current.phones, typed] }));
    setPhoneInput('');
  }, [edit, phoneBlocked, typed]);

  const removePhone = useCallback(
    (phone: string) =>
      edit((current) => ({ ...current, phones: current.phones.filter((p) => p !== phone) })),
    [edit],
  );

  const save = useCallback(async () => {
    if (!draft || saving) return;
    const invalid = validateBranch(draft);
    if (invalid) {
      setError(invalid);
      return;
    }
    setSaving(true);
    setError(null);
    try {
      const branch = await branchRepository.save(branchId, draft);
      setBaseline(branch);
      setDraft(branch);
      setSaved(true);
    } catch (caught) {
      setError(caught instanceof BranchError ? caught.code : 'failed');
    } finally {
      setSaving(false);
    }
  }, [branchId, draft, saving]);

  const dirty = useMemo(
    () => (draft && baseline ? !same(draft, baseline) : false),
    [draft, baseline],
  );

  return {
    loading,
    saving,
    draft,
    dirty,
    saved,
    error,
    phoneInput,
    phoneBlocked,
    setName,
    setAddress,
    setPrepTime,
    setPhoneInput,
    addPhone,
    removePhone,
    save,
    reload: load,
  };
}
