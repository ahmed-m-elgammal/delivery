'use client';

import { useCallback, useEffect, useState } from 'react';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { westernDigits } from '@/lib/format';
import { OffersError, offersRepository } from '../data';
import {
  emptyDraft,
  offerToDraft,
  validateDraft,
  type Offer,
  type OfferDraft,
  type OfferFailure,
} from '../domain/offers';

export interface AdminOffersState {
  status: 'loading' | 'error' | 'ready';
  offers: Offer[];
  /** The form's content, or null while the form is closed. */
  draft: OfferDraft | null;
  failure: OfferFailure | null;
  busy: boolean;
  /** Epoch ms the states were read at, so a row does not flip while it renders. */
  nowMs: number;
  startNew: () => void;
  edit: (offer: Offer) => void;
  change: (patch: Partial<OfferDraft>) => void;
  cancel: () => void;
  save: () => Promise<void>;
  toggle: (offer: Offer) => Promise<void>;
  remove: (offer: Offer) => Promise<void>;
  reload: () => void;
}

function failureOf(error: unknown): OfferFailure {
  return error instanceof OffersError ? error.code : 'failed';
}

/** All offers-screen logic; the view renders it. */
export function useAdminOffers(): AdminOffersState {
  const [offers, setOffers] = useState<Offer[]>([]);
  const [status, setStatus] = useState<AdminOffersState['status']>('loading');
  const [draft, setDraft] = useState<OfferDraft | null>(null);
  const [failure, setFailure] = useState<OfferFailure | null>(null);
  const [busy, setBusy] = useState(false);
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    setStatus('loading');
    offersRepository
      .list()
      .then((rows) => {
        if (cancelled) return;
        setOffers(rows);
        setNowMs(Date.now());
        setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const refresh = useCallback(async () => {
    setOffers(await offersRepository.list());
    setNowMs(Date.now());
  }, []);

  const startNew = useCallback(() => {
    setFailure(null);
    setDraft(emptyDraft(cairoDayIso(Date.now())));
  }, []);
  const edit = useCallback((offer: Offer) => {
    setFailure(null);
    setDraft(offerToDraft(offer));
  }, []);
  const change = useCallback((patch: Partial<OfferDraft>) => {
    // title and text take Western digits as they are typed, so the form
    // shows what will be stored
    const text = (value: string | undefined) => (value === undefined ? undefined : westernDigits(value));
    const clean = { ...patch };
    for (const key of ['titleAr', 'titleEn', 'bodyAr', 'bodyEn'] as const) {
      const value = text(patch[key]);
      if (value !== undefined) clean[key] = value;
    }
    setDraft((current) => (current ? { ...current, ...clean } : current));
  }, []);
  const cancel = useCallback(() => {
    setFailure(null);
    setDraft(null);
  }, []);

  // one wrapper so every write clears the last failure, shows busy, and
  // reloads from the server instead of trusting what it just sent
  const run = useCallback(
    async (action: () => Promise<void>): Promise<boolean> => {
      setBusy(true);
      setFailure(null);
      try {
        await action();
        await refresh();
        return true;
      } catch (error) {
        setFailure(failureOf(error));
        return false;
      } finally {
        setBusy(false);
      }
    },
    [refresh],
  );

  const save = useCallback(async () => {
    if (!draft) return;
    const problem = validateDraft(draft);
    if (problem) {
      setFailure(problem);
      return;
    }
    const done = await run(async () => {
      await offersRepository.save(draft);
    });
    if (done) setDraft(null);
  }, [draft, run]);

  const toggle = useCallback(
    async (offer: Offer) => {
      await run(() => offersRepository.setActive(offer.id, !offer.isActive));
    },
    [run],
  );
  const remove = useCallback(
    async (offer: Offer) => {
      await run(() => offersRepository.remove(offer.id));
    },
    [run],
  );

  return { status, offers, draft, failure, busy, nowMs, startNew, edit, change, cancel, save, toggle, remove, reload };
}
