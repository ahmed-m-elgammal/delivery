'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { BrandingError, BrandingGatewayError, brandingGateway, brandingRepository } from '../data';
import { shrinkPicture } from '../data/shrink-picture';
import {
  MAX_PICTURE_BYTES,
  pictureProblem,
  withKey,
  type Branding,
  type BrandingFailure,
  type BrandingKind,
} from '../domain/branding';

export interface BrandingState {
  loading: boolean;
  /** The slot being uploaded or cleared right now; null when nothing is in flight. */
  saving: BrandingKind | null;
  /** Null until the vendor's row has loaded. */
  branding: Branding | null;
  /** False in a build with no gateway: the screen says so instead of offering a button. */
  connected: boolean;
  error: BrandingFailure | null;
  /** True after the server accepted a change, until the next one. */
  saved: boolean;
  choose: (kind: BrandingKind, file: File) => Promise<void>;
  /** Puts the slot back to the placeholder. The stored bytes are left in the bucket. */
  remove: (kind: BrandingKind) => Promise<void>;
  reload: () => Promise<void>;
}

/**
 * The signed-in vendor's logo and cover. A picture is shrunk in the browser,
 * stored by the gateway and only then written to the vendor's own row, so a
 * failed upload never leaves a key pointing at nothing.
 */
export function useBranding(vendorId: string): BrandingState {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState<BrandingKind | null>(null);
  const [branding, setBranding] = useState<Branding | null>(null);
  const [error, setError] = useState<BrandingFailure | null>(null);
  const [saved, setSaved] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      // the gate keeps a person with no vendor off this screen; an empty id is never queried
      if (vendorId === '') throw new BrandingError('vendorNotFound');
      setBranding(await brandingRepository.load(vendorId));
      setError(null);
    } catch (caught) {
      setError(caught instanceof BrandingError ? caught.code : 'failed');
    } finally {
      setLoading(false);
    }
  }, [vendorId]);

  useEffect(() => {
    void load();
  }, [load]);

  const store = useCallback(
    async (kind: BrandingKind, key: string | null) => {
      setSaving(kind);
      setSaved(false);
      setError(null);
      try {
        const stored = await brandingRepository.save(vendorId, kind, key);
        setBranding((current) => (current ? withKey(current, kind, stored) : current));
        setSaved(true);
      } catch (caught) {
        setError(caught instanceof BrandingError ? caught.code : 'failed');
      } finally {
        setSaving(null);
      }
    },
    [vendorId],
  );

  const choose = useCallback(
    async (kind: BrandingKind, file: File) => {
      const problem = pictureProblem(file);
      if (problem) {
        setError(problem);
        return;
      }
      if (!brandingGateway) {
        setError('notConnected');
        return;
      }
      setSaving(kind);
      setSaved(false);
      setError(null);
      try {
        const picture = await shrinkPicture(file, kind);
        if (picture.size > MAX_PICTURE_BYTES) {
          setError('tooLarge');
          return;
        }
        const key = await brandingGateway.upload(kind, picture);
        // the key is written only after the picture is stored: a row never
        // points at a picture the bucket does not hold
        const stored = await brandingRepository.save(vendorId, kind, key);
        setBranding((current) => (current ? withKey(current, kind, stored) : current));
        setSaved(true);
      } catch (caught) {
        setError(
          caught instanceof BrandingError || caught instanceof BrandingGatewayError
            ? caught.code
            : 'failed',
        );
      } finally {
        setSaving(null);
      }
    },
    [vendorId],
  );

  const remove = useCallback((kind: BrandingKind) => store(kind, null), [store]);

  return useMemo(
    () => ({
      loading,
      saving,
      branding,
      connected: brandingGateway !== null,
      error,
      saved,
      choose,
      remove,
      reload: load,
    }),
    [loading, saving, branding, error, saved, choose, remove, load],
  );
}
