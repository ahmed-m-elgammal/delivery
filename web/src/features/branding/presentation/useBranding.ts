'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { BrandingError, BrandingGatewayError, brandingGateway, brandingRepository } from '../data';
import { shrinkPicture } from '../data/shrink-picture';
import {
  MAX_PICTURE_BYTES,
  keyOf,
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
  /** Puts the slot back to the placeholder and removes the stored picture. */
  remove: (kind: BrandingKind) => Promise<void>;
  reload: () => Promise<void>;
}

/**
 * The signed-in vendor's logo and cover.
 *
 * The order matters and is the whole of the safety here: shrink, upload, ask the
 * worker whether the picture is really there, and only then write the key to the
 * vendor's row. A row therefore never points at a picture the bucket does not
 * hold, and the picture the row stopped pointing at is removed last, best
 * effort, once the row has moved.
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

  /** Writes one slot, then drops the picture it replaced. Answers whether it landed. */
  const store = useCallback(
    async (kind: BrandingKind, key: string | null): Promise<boolean> => {
      setSaving(kind);
      setSaved(false);
      setError(null);
      const previous = branding ? keyOf(branding, kind) : '';
      try {
        const stored = await brandingRepository.save(vendorId, kind, key);
        setBranding((current) => (current ? withKey(current, kind, stored) : current));
        setSaved(true);
        if (previous !== '' && previous !== stored) void brandingGateway?.discard(previous);
        return true;
      } catch (caught) {
        setError(caught instanceof BrandingError ? caught.code : 'failed');
        return false;
      } finally {
        setSaving(null);
      }
    },
    [branding, vendorId],
  );

  const choose = useCallback(
    async (kind: BrandingKind, file: File) => {
      const problem = pictureProblem(file);
      if (problem) {
        setError(problem);
        return;
      }
      const gateway = brandingGateway;
      if (!gateway) {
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
        const key = await gateway.upload(kind, picture);
        // the worker is the only writer of the bucket, so it is the only thing
        // that can say the picture landed; the key is written only after it does
        if (!(await gateway.confirm(key))) {
          setError('notStored');
          return;
        }
        await store(kind, key);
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
    [store],
  );

  const remove = useCallback(
    async (kind: BrandingKind) => {
      await store(kind, null);
    },
    [store],
  );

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
