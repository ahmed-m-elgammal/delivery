// The browser's only way to the menu photo gateway (workers/menu-photos). It
// sends the photo with the vendor's own sign-in; the gateway holds every secret.
import { actingStoreId } from '../../session/data/acting-store.ts';

export type GatewayFailure =
  | 'notConnected'
  | 'noSession'
  | 'noVendor'
  | 'chooseStore'
  | 'notYourStore'
  | 'tooLarge'
  | 'badType'
  | 'unreadable'
  | 'quota'
  | 'failed';

export class GatewayError extends Error {
  readonly code: GatewayFailure;
  constructor(code: GatewayFailure) {
    super(code);
    this.code = code;
  }
}

export interface UploadedPhoto {
  photoKey: string;
  draft: unknown;
}

export interface PhotoGateway {
  upload(photo: Blob): Promise<UploadedPhoto>;
  /** The stored photo, for the owner or an admin. */
  download(photoKey: string): Promise<Blob>;
}

const BY_ERROR: Record<string, GatewayFailure> = {
  unauthorized: 'noSession',
  no_vendor: 'noVendor',
  vendor_required: 'chooseStore',
  not_your_vendor: 'notYourStore',
  image_too_large: 'tooLarge',
  unsupported_image_type: 'badType',
  // A spent Workers AI allowance. Without this line it falls through to
  // `failed`, and the vendor reads "nothing was sent, so you can try again" on
  // every retry until the allowance resets: an instruction that cannot work.
  quota: 'quota',
};

export function createPhotoGateway(
  baseUrl: string,
  accessToken: () => Promise<string | null>,
  send: typeof fetch = fetch,
  // the store the dashboard is acting for; the gateway checks it against this
  // login's own memberships
  storeId: () => string | null = actingStoreId,
): PhotoGateway {
  const base = baseUrl.replace(/\/+$/, '');
  return {
    async download(photoKey) {
      const token = await accessToken();
      if (!token) throw new GatewayError('noSession');
      const response = await send(`${base}/photos/${photoKey}`, {
        headers: { authorization: `Bearer ${token}` },
      }).catch(() => null);
      if (!response?.ok) throw new GatewayError('failed');
      return response.blob();
    },
    async upload(photo) {
      const token = await accessToken();
      if (!token) throw new GatewayError('noSession');
      const store = storeId();
      const response = await send(`${base}/photos`, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${token}`,
          'content-type': photo.type,
          ...(store ? { 'x-vendor-id': store } : {}),
        },
        body: photo,
      }).catch(() => null);
      if (!response) throw new GatewayError('failed');
      const body = (await response.json().catch(() => null)) as Record<string, unknown> | null;
      if (!response.ok) {
        const code = typeof body?.error === 'string' ? body.error : '';
        throw new GatewayError(BY_ERROR[code] ?? (response.status === 422 ? 'unreadable' : 'failed'));
      }
      if (typeof body?.photo_key !== 'string') throw new GatewayError('failed');
      return { photoKey: body.photo_key, draft: body.draft };
    },
  };
}
