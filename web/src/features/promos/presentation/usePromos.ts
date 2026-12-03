'use client';

import { useCallback, useMemo, useState } from 'react';
import {
  PROMOS,
  filterPromos,
  liveCount,
  type Promo,
  type PromoFilter,
} from '../domain/promos';

export interface PromosState {
  promos: Promo[];
  visible: Promo[];
  active: number;
  filter: PromoFilter;
  setFilter: (filter: PromoFilter) => void;
  toggle: (id: string) => void;
  canToggle: (promo: Promo) => boolean;
}

/**
 * Promo screen state.
 *
 * Turning a live code off takes it back to draft, and turning a draft on submits
 * it for approval: it becomes pending, never live. A pending, rejected or ended
 * code cannot be switched at all. Writes go through the promo API later; here
 * the change is local so the review build shows every state.
 */
export function usePromos(): PromosState {
  const [promos, setPromos] = useState<Promo[]>(PROMOS);
  const [filter, setFilter] = useState<PromoFilter>('all');

  const canToggle = useCallback(
    (promo: Promo) => promo.status === 'active' || promo.status === 'draft',
    [],
  );

  const toggle = useCallback((id: string) => {
    setPromos((current) =>
      current.map((promo) => {
        if (promo.id !== id) return promo;
        if (promo.status === 'active') {
          return { ...promo, status: 'draft', approvedBy: null };
        }
        if (promo.status === 'draft') {
          return { ...promo, status: 'pending' };
        }
        return promo;
      }),
    );
  }, []);

  return {
    promos,
    visible: useMemo(() => filterPromos(promos, filter), [promos, filter]),
    active: useMemo(() => liveCount(promos), [promos]),
    filter,
    setFilter,
    toggle,
    canToggle,
  };
}
