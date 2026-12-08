'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { VendorPromosError, vendorPromosRepository } from '../data';
import {
  emptyNewPromo,
  filterPromos,
  liveCount,
  newPromoFields,
  switchDirection,
  validateNewPromo,
  type NewPromo,
  type Promo,
  type PromoFilter,
  type VendorPromoFailure,
} from '../domain/promos';

export interface PromosState {
  status: 'loading' | 'error' | 'ready';
  promos: Promo[];
  visible: Promo[];
  active: number;
  filter: PromoFilter;
  setFilter: (filter: PromoFilter) => void;
  /** The new-code form's content, or null while it is closed. */
  draft: NewPromo | null;
  startNew: () => void;
  change: (patch: Partial<NewPromo>) => void;
  cancel: () => void;
  save: () => Promise<void>;
  /** Submits a draft for approval, or switches a live code off. */
  toggle: (id: string) => Promise<void>;
  canToggle: (promo: Promo) => boolean;
  /** A write is in flight: the switches and the form wait rather than sending twice. */
  busy: boolean;
  /** The last refusal, already localized by the screen. */
  failure: VendorPromoFailure | null;
  reload: () => void;
}

/**
 * The branch's promos, read from vendor_promos_list and written back through
 * vendor_create_promo and vendor_set_promo_active. A write reloads from the
 * server instead of trusting what it just sent, because approval is the
 * server's decision: the vendor asks, Marketak answers.
 */
export function usePromos(branchId: string): PromosState {
  const [promos, setPromos] = useState<Promo[]>([]);
  const [status, setStatus] = useState<PromosState['status']>('loading');
  const [filter, setFilter] = useState<PromoFilter>('all');
  const [draft, setDraft] = useState<NewPromo | null>(null);
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<VendorPromoFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    if (!branchId) return undefined;
    let alive = true;
    setStatus('loading');
    vendorPromosRepository
      .list(branchId)
      .then((rows) => {
        if (!alive) return;
        setPromos(rows);
        setStatus('ready');
      })
      .catch(() => {
        if (alive) setStatus('error');
      });
    return () => {
      alive = false;
    };
  }, [branchId, reloadKey]);

  const canToggle = useCallback((promo: Promo) => switchDirection(promo) !== null, []);

  // every write shows busy, clears the last refusal and reloads from the server
  const run = useCallback(
    async (action: () => Promise<void>): Promise<boolean> => {
      setBusy(true);
      setFailure(null);
      try {
        await action();
        setPromos(await vendorPromosRepository.list(branchId));
        return true;
      } catch (error) {
        setFailure(error instanceof VendorPromosError ? error.code : 'failed');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [branchId],
  );

  const toggle = useCallback(
    async (id: string) => {
      const promo = promos.find((one) => one.id === id);
      const active = promo ? switchDirection(promo) : null;
      if (!promo || active === null) return;
      await run(() => vendorPromosRepository.setActive(promo.id, active));
    },
    [promos, run],
  );

  const startNew = useCallback(() => {
    setFailure(null);
    setDraft(emptyNewPromo());
  }, []);
  const change = useCallback((patch: Partial<NewPromo>) => {
    setDraft((current) => (current ? { ...current, ...patch } : current));
  }, []);
  const cancel = useCallback(() => {
    setFailure(null);
    setDraft(null);
  }, []);

  const save = useCallback(async () => {
    if (!draft) return;
    const problem = validateNewPromo(draft);
    if (problem) {
      setFailure(problem);
      return;
    }
    if (await run(() => vendorPromosRepository.create(branchId, newPromoFields(draft)))) {
      setDraft(null);
    }
  }, [branchId, draft, run]);

  return {
    status,
    promos,
    visible: useMemo(() => filterPromos(promos, filter), [promos, filter]),
    active: useMemo(() => liveCount(promos), [promos]),
    filter,
    setFilter,
    draft,
    startNew,
    change,
    cancel,
    save,
    toggle,
    canToggle,
    busy,
    failure,
    reload,
  };
}
