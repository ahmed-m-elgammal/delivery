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
  | 'chooseStore'
  | 'notYourStore'
  | 'quota'
  | 'notStored'
  | 'notConnected'
  | 'notAllowed'
  | 'gone'
  | 'invalid'
  | 'failed';

export interface ItemPhotoState {
  /** False in a build with no gateway: the field says so instead of offering a button. */
  connected: boolean;
  busy: boolean;
  error: ItemPhotoError | null;
  /** True once the server took the picture, until the next change. */
  saved: boolean;
  /** The picture to show: the item's own, or the one just written. */
  shownKey: string;
  choose: (file: File) => Promise<void>;
  /** Takes the picture away; the placeholder comes back at once. */
  remove: () => Promise<void>;
  /**
   * Points the item at a library product's picture instead of an upload. The
   * same door writes it (set_item_photo accepts a library key, 0326), so it is
   * live at once like any other picture, and the item keeps its name and price.
   */
  takeFromLibrary: (photoKey: string) => Promise<void>;
}

/**
 * One item's own picture, set by hand from the item and live at once.
 *
 * The order is the whole of the safety here, the same order the logo and cover
 * take (0189): shrink, upload, ask the worker whether the picture is really in
 * the bucket, and only then write the key to the item through set_item_photo
 * (0195). That function is the only writer of items.image_key, so an item never
 * points at a picture the bucket does not hold and never at another vendor's.
 *
 * Nothing here waits for an admin: Ali's answer (16 Dec 2026) is live straight
 * away, like the logo, because a picture is not a price.
 */
export function useItemPhoto({
  item,
  onSaved,
}: {
  item: MenuItem;
  /** Called after the server took a change, so the board reads the item again. */
  onSaved: () => void;
}): ItemPhotoState {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<ItemPhotoError | null>(null);
  const [saved, setSaved] = useState(false);
  const [writtenKey, setWrittenKey] = useState<string | null>(null);

  const write = useCallback(
    async (key: string | null) => {
      try {
        const stored = await menuRepository.setItemPhoto(item.id, key);
        setWrittenKey(stored);
        setSaved(true);
        setError(null);
        onSaved();
      } catch (caught) {
        // the door's own refusals: not this vendor's item, an archived item, or
        // a key it will not store. Anything else is a plain failure.
        const code = caught instanceof MenuError ? caught.code : 'failed';
        setError(
          code === 'noSession' || code === 'notAllowed' || code === 'gone' || code === 'invalid'
            ? code
            : 'failed',
        );
      }
    },
    [item.id, onSaved],
  );

  const choose = useCallback(
    async (file: File) => {
      if (busy) return;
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
      setSaved(false);
      try {
        const picture = await shrinkItemPhoto(file);
        if (picture.full.size > MAX_ITEM_PHOTO_BYTES) {
          setError('tooLarge');
          return;
        }
        // the picture and its thumbnail in one request: one upload, one day's
        // allowance, and the small one is what every slot in both apps draws
        const key = await gateway.upload(picture.full, picture.thumb);
        // the worker is the only writer of the bucket, so it is the only thing
        // that can say the picture landed; the item is pointed at it after that
        if (!(await gateway.confirm(key))) {
          setError('notStored');
          return;
        }
        await write(key);
      } catch (caught) {
        setError(caught instanceof ItemPhotoGatewayError ? caught.code : 'failed');
      } finally {
        setBusy(false);
      }
    },
    [busy, write],
  );

  const takeFromLibrary = useCallback(
    async (photoKey: string) => {
      if (busy) return;
      setBusy(true);
      setSaved(false);
      try {
        // no upload and no confirm: the picture is already in the bucket, and
        // the key is one the library itself holds
        await write(photoKey);
      } finally {
        setBusy(false);
      }
    },
    [busy, write],
  );

  const remove = useCallback(async () => {
    if (busy) return;
    setBusy(true);
    setSaved(false);
    try {
      await write(null);
    } finally {
      setBusy(false);
    }
  }, [busy, write]);

  return useMemo(
    () => ({
      connected: itemPhotoGateway !== null,
      busy,
      error,
      saved,
      shownKey: writtenKey ?? item.imageKey,
      choose,
      takeFromLibrary,
      remove,
    }),
    [busy, error, saved, writtenKey, item.imageKey, choose, remove],
  );
}
