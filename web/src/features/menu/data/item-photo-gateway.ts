// The browser's only way to an item's picture (workers/menu-photos). It sends
// the picture with the vendor's own sign-in and gets back the key the dashboard
// then writes onto the item through set_item_photo, which is live at once; the
// gateway holds every secret and calls no model for this route.
import { actingStoreId } from '../../session/data/acting-store.ts';

export type ItemPhotoFailure =
  | 'noSession'
  | 'noVendor'
  // the login covers more than one store and the request named none: the
  // dashboard asks which store and sends the answer (x-vendor-id)
  | 'chooseStore'
  // the store it named is not one this login is staff of
  | 'notYourStore'
  | 'tooLarge'
  | 'badType'
  | 'quota'
  | 'notStored'
  | 'failed';

export class ItemPhotoGatewayError extends Error {
  readonly code: ItemPhotoFailure;
  constructor(code: ItemPhotoFailure) {
    super(code);
    this.code = code;
  }
}

export interface ItemPhotoGateway {
  /** Stores one picture and answers its key (menus/<vendor>/<uuid>.<ext>). */
  upload(picture: Blob): Promise<string>;
  /**
   * True when the key is really in the bucket. The worker is the only writer of
   * the bucket, so it is the only thing that can answer this, and the dashboard
   * asks before it writes the key onto the item.
   */
  confirm(key: string): Promise<boolean>;
}

const BY_ERROR: Record<string, ItemPhotoFailure> = {
  unauthorized: 'noSession',
  no_vendor: 'noVendor',
  vendor_required: 'chooseStore',
  not_your_vendor: 'notYourStore',
  image_too_large: 'tooLarge',
  unsupported_image_type: 'badType',
  empty_body: 'badType',
  // a spent day for this account. Without this line it falls through to
  // `failed`, and the vendor reads "try again" on every retry until tomorrow.
  item_photo_quota: 'quota',
};

export function createItemPhotoGateway(
  baseUrl: string,
  accessToken: () => Promise<string | null>,
  send: typeof fetch = fetch,
  // the store the dashboard is acting for. The gateway checks it against this
  // login's own memberships, so it is a choice and not a permission.
  storeId: () => string | null = actingStoreId,
): ItemPhotoGateway {
  const base = baseUrl.replace(/\/+$/, '');
  return {
    async upload(picture) {
      const token = await accessToken();
      if (!token) throw new ItemPhotoGatewayError('noSession');
      const store = storeId();
      const response = await send(`${base}/photos/item`, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${token}`,
          'content-type': picture.type,
          ...(store ? { 'x-vendor-id': store } : {}),
        },
        body: picture,
      }).catch(() => null);
      if (!response) throw new ItemPhotoGatewayError('failed');
      const body = (await response.json().catch(() => null)) as Record<string, unknown> | null;
      if (!response.ok) {
        const code = typeof body?.error === 'string' ? body.error : '';
        throw new ItemPhotoGatewayError(BY_ERROR[code] ?? 'failed');
      }
      if (typeof body?.key !== 'string' || body.key === '') throw new ItemPhotoGatewayError('failed');
      return body.key;
    },
    async confirm(key) {
      const token = await accessToken();
      if (!token) throw new ItemPhotoGatewayError('noSession');
      // the owner's own read: /photos/<key> where the key keeps its menus/ prefix
      const response = await send(`${base}/photos/${key}`, {
        headers: { authorization: `Bearer ${token}` },
      }).catch(() => null);
      return response?.ok === true;
    },
  };
}
