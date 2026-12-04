'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { PromosError, promosRepository } from '../data';
import {
  emptyDraft,
  filterPromos,
  liveCount,
  promoToDraft,
  validateDraft,
  type Promo,
  type PromoDraft,
  type PromoFailure,
  type PromoFilter,
} from '../domain/promos';

export interface AdminPromosState {
  status: 'loading' | 'error' | 'ready';
  promos: Promo[];
  visible: Promo[];
  live: number;
  filter: PromoFilter;
  /** The form's content, or null while the form is closed. */
  draft: PromoDraft | null;
  failure: PromoFailure | null;
  busy: boolean;
  setFilter: (filter: PromoFilter) => void;
  startNew: () => void;
  edit: (promo: Promo) => void;
  change: (patch: Partial<PromoDraft>) => void;
  cancel: () => void;
  save: () => Promise<void>;
  toggle: (promo: Promo) => Promise<void>;
  reload: () => void;
}

function failureOf(error: unknown): PromoFailure {
  return error instanceof PromosError ? error.code : 'failed';
}

/** All promo-screen logic; the view renders it. */
export function useAdminPromos(): AdminPromosState {
  const [promos, setPromos] = useState<Promo[]>([]);
  const [status, setStatus] = useState<AdminPromosState['status']>('loading');
  const [filter, setFilter] = useState<PromoFilter>('all');
  const [draft, setDraft] = useState<PromoDraft | null>(null);
  const [failure, setFailure] = useState<PromoFailure | null>(null);
  const [busy, setBusy] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    setStatus('loading');
    promosRepository
      .list()
      .then((rows) => {
        if (cancelled) return;
        setPromos(rows);
        setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const startNew = useCallback(() => {
    setFailure(null);
    setDraft(emptyDraft(cairoDayIso(Date.now())));
  }, []);
  const edit = useCallback((promo: Promo) => {
    setFailure(null);
    setDraft(promoToDraft(promo));
  }, []);
  const change = useCallback((patch: Partial<PromoDraft>) => {
    setDraft((current) => (current ? { ...current, ...patch } : current));
  }, []);
  const cancel = useCallback(() => {
    setFailure(null);
    setDraft(null);
  }, []);

  // every write shows busy, clears the last failure and reloads from the
  // server instead of trusting what it just sent
  const run = useCallback(async (action: () => Promise<void>): Promise<boolean> => {
    setBusy(true);
    setFailure(null);
    try {
      await action();
      setPromos(await promosRepository.list());
      return true;
    } catch (error) {
      setFailure(failureOf(error));
      return false;
    } finally {
      setBusy(false);
    }
  }, []);

  const save = useCallback(async () => {
    if (!draft) return;
    const problem = validateDraft(draft);
    if (problem) {
      setFailure(problem);
      return;
    }
    if (await run(() => promosRepository.save(draft))) setDraft(null);
  }, [draft, run]);

  const toggle = useCallback(
    async (promo: Promo) => {
      await run(() => promosRepository.setActive(promo.id, promo.state === 'off'));
    },
    [run],
  );

  return {
    status,
    promos,
    visible: useMemo(() => filterPromos(promos, filter), [promos, filter]),
    live: useMemo(() => liveCount(promos), [promos]),
    filter,
    draft,
    failure,
    busy,
    setFilter,
    startNew,
    edit,
    change,
    cancel,
    save,
    toggle,
    reload,
  };
}
