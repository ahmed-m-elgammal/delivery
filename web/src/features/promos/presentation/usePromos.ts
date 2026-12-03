'use client';

import { useCallback, useMemo, useState } from 'react';
import { PROMOS, activeCount, type Promo } from '../domain/promos';

export interface PromosState {
  promos: Promo[];
  active: number;
  toggle: (id: string) => void;
}

/**
 * Promo screen state. Turning a code on or off writes the promo row through the
 * API; here it flips local state so the review build shows both states.
 */
export function usePromos(): PromosState {
  const [promos, setPromos] = useState<Promo[]>(PROMOS);

  const toggle = useCallback((id: string) => {
    setPromos((current) =>
      current.map((promo) => (promo.id === id ? { ...promo, active: !promo.active } : promo)),
    );
  }, []);

  return { promos, active: useMemo(() => activeCount(promos), [promos]), toggle };
}
