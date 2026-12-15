'use client';

import { useCallback, useMemo, useState } from 'react';
import { ItemPhotoGatewayError, itemPhotoGateway, menuRepository, MenuError } from '@/features/menu/data';
import { shrinkItemPhoto } from '@/features/menu/data/shrink-item-photo';
import { MAX_ITEM_PHOTO_BYTES, photoProblem } from '@/features/menu/domain/item-photo';
import type { MenuItem } from '@/features/menu/domain/menu';

export type ItemPhotoError =
  | 'badType'
  | 'tooLarge'
  | 'noSession'
  | 'noVendor'
  | 'manyVendors'
  | 'quota'
  | 'notStored'
  | 'notConnected'
  | 'alreadyPending'
  | 'notAllowed'
  | 'gone'
  | 'failed';

export interface ItemPhotoState {
  /** False in a build with no gateway: the field says so instead of offering a button. */
  connected: boolean;
  busy: boolean;
  error: ItemPhotoError | null;
  /** The picture to show: the one a waiting proposal would set, else the live one. */
  shownKey: string;
  /** True when what is shown is waiting for an admin, not what customers see yet. */
  waiting: boolean;
  choose: (file: File) => Promise<void>;
  /** Queues taking the picture away; the placeholder comes back on approval. */
  remove: () => Promise<void>;
}

/**
 * One item's own picture, set by hand from the item.
 *
 * The order is the whole of the safety here, the same order the logo and cover
 * take (0189): shrink, upload, ask the worker whether the picture is really in
 * the bucket, and only then queue the key on the item. A queued proposal is all
 * the browser may do: a picture is a menu change, so it goes live when an admin
 * approves it (AGENTS.md rule 6), and nothing here writes a live row.
 */
export function useItemPhoto({
  vendorId,
  item,
  blocked,
  onQueued,
}: {
  vendorId: string | null;
  item: MenuItem;
  /** True when a change is already waiting for this item: the queue takes one. */
  blocked: boolean;
  /** Called after a proposal is queued, so the board reads the item again. */
  onQueued: () => void;
}): ItemPhotoState {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<ItemPhotoError | null>(null);

  const queue = useCallback(
    async (photoRef: string | null) => {
      if (!vendorId) {
        setError('failed');
        return;
      }
      try {
        await menuRepository.submitItemEdit(vendorId, { kind: 'photo', itemId: item.id, photoRef });
        setError(null);
        onQueued();
      } catch (caught) {
        // the insert's own refusals: a second proposal on the item, a store that
        // is not this vendor's, or a failure to reach the server. Anything else
        // (a choices-door code, a missing session) is a plain failure here.
        const code = caught instanceof MenuError ? caught.code : 'failed';
        setError(
          code === 'alreadyPending' || code === 'notAllowed' || code === 'gone' ? code : 'failed',
        );
      }
    },
    [item.id, onQueued, vendorId],
  );

  const choose = useCallback(
    async (file: File) => {
      if (blocked || busy) return;
      const problem = photoProblem(file);
      if (problem) {
        setError(problem);
        return;
      }
      const gateway = itemPhotoGateway;
      if (!gateway) {
        setError('notConnected');
        return;
      }
      setBusy(true);
      setError(null);
      try {
        const picture = await shrinkItemPhoto(file);
        if (picture.size > MAX_ITEM_PHOTO_BYTES) {
          setError('tooLarge');
          return;
        }
        const key = await gateway.upload(picture);
        // the worker is the only writer of the bucket, so it is the only thing
        // that can say the picture landed; the key is queued only after it does
        if (!(await gateway.confirm(key))) {
          setError('notStored');
          return;
        }
        await queue(key);
      } catch (caught) {
        setError(caught instanceof ItemPhotoGatewayError ? caught.code : 'failed');
      } finally {
        setBusy(false);
      }
    },
    [blocked, busy, queue],
  );

  const remove = useCallback(async () => {
    if (blocked || busy) return;
    setBusy(true);
    try {
      await queue(null);
    } finally {
      setBusy(false);
    }
  }, [blocked, busy, queue]);

  return useMemo(
    () => ({
      connected: itemPhotoGateway !== null,
      busy,
      error,
      shownKey: item.pendingPhotoKey !== '' ? item.pendingPhotoKey : item.imageKey,
      waiting: item.pendingPhotoKey !== '' || item.pendingPhotoRemoved,
      choose,
      remove,
    }),
    [busy, error, item.imageKey, item.pendingPhotoKey, item.pendingPhotoRemoved, choose, remove],
  );
}
