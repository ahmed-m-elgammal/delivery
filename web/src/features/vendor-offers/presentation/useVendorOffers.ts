'use client';

import { useCallback, useEffect, useState } from 'react';
import { VendorOffersError, vendorOffersRepository } from '../data';
import {
  isoFromLocal,
  offerProblem,
  type VendorOffer,
  type VendorOfferFailure,
} from '../domain/vendor-offer';

export interface VendorOffersState {
  loading: boolean;
  /** True while a claim is on its way to the server. */
  saving: boolean;
  /** This shop's offers, newest first, every status. */
  offers: VendorOffer[];
  error: VendorOfferFailure | null;
  /** True after the server took a claim, until the next one. */
  sent: boolean;
  submit: (input: {
    labelEn: string;
    labelAr: string;
    startsAt: string;
    endsAt: string;
  }) => Promise<boolean>;
  reload: () => Promise<void>;
}

/**
 * The shop's own offers. Nothing here can publish one: the repository calls
 * submit_vendor_offer, which writes a pending row, and an admin's review is what
 * puts it in front of a customer (0341).
 */
export function useVendorOffers(vendorId: string): VendorOffersState {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [offers, setOffers] = useState<VendorOffer[]>([]);
  const [error, setError] = useState<VendorOfferFailure | null>(null);
  const [sent, setSent] = useState(false);

  const load = useCallback(async () => {
    if (!vendorId) {
      setLoading(false);
      return;
    }
    setLoading(true);
    try {
      setOffers(await vendorOffersRepository.listMine(vendorId));
      setError(null);
    } catch (failure) {
      setError(failure instanceof VendorOffersError ? failure.code : 'failed');
    } finally {
      setLoading(false);
    }
  }, [vendorId]);

  useEffect(() => {
    void load();
  }, [load]);

  const submit = useCallback(
    async (input: {
      labelEn: string;
      labelAr: string;
      startsAt: string;
      endsAt: string;
    }) => {
      setSent(false);
      // an empty start means "from now": the row needs an instant, and the
      // vendor who did not care about the start meant exactly that
      const startIso = input.startsAt
        ? isoFromLocal(input.startsAt)
        : new Date().toISOString();
      const endIso = isoFromLocal(input.endsAt);
      const problem = offerProblem(
        { ...input, startsAt: startIso, endsAt: endIso },
        new Date(),
      );
      if (problem) {
        setError(problem);
        return false;
      }
      setSaving(true);
      setError(null);
      try {
        await vendorOffersRepository.submit({
          vendorId,
          labelEn: input.labelEn,
          labelAr: input.labelAr,
          startsAt: startIso,
          endsAt: endIso,
        });
        await load();
        setSent(true);
        return true;
      } catch (failure) {
        setError(failure instanceof VendorOffersError ? failure.code : 'failed');
        return false;
      } finally {
        setSaving(false);
      }
    },
    [vendorId, load],
  );

  return { loading, saving, offers, error, sent, submit, reload: load };
}
