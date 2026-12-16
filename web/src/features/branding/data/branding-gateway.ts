// The browser's only way to the branding route (workers/menu-photos). It sends
// the picture with the vendor's own sign-in and gets back the key to save; the
// gateway holds every secret.
import { actingStoreId } from '../../session/data/acting-store.ts';
import type { BrandingKind, BrandingFailure } from '../domain/branding.ts';

export class BrandingGatewayError extends Error {
  readonly code: BrandingFailure;
  constructor(code: BrandingFailure) {
    super(code);
    this.code = code;
  }
}

export interface BrandingGateway {
  /** Stores one picture and answers its key (brands/<vendor>/<uuid>.<ext>). */
  upload(kind: BrandingKind, picture: Blob): Promise<string>;
  /**
   * True when the key is really in the bucket. The worker is the only writer of
   * the bucket, so it is the only thing that can answer this, and the dashboard
   * asks before it writes a key to its row.
   */
  confirm(key: string): Promise<boolean>;
  /**
   * Best effort cleanup of a picture the row has stopped pointing at. A failure
   * is ignored: a leftover object costs storage, a key pointing at nothing
   * breaks the picture on every card.
   */
  discard(key: string): Promise<void>;
}

const BY_ERROR: Record<string, BrandingFailure> = {
  unauthorized: 'noSession',
  no_vendor: 'noVendor',
  vendor_required: 'chooseStore',
  not_your_vendor: 'notYourStore',
  image_too_large: 'tooLarge',
  unsupported_image_type: 'badType',
  empty_body: 'badType',
};

export function createBrandingGateway(
  baseUrl: string,
  accessToken: () => Promise<string | null>,
  send: typeof fetch = fetch,
  // the store the dashboard is acting for; the gateway checks it against this
  // login's own memberships
  storeId: () => string | null = actingStoreId,
): BrandingGateway {
  const base = baseUrl.replace(/\/+$/, '');
  /** The caller's own token plus the store the screens are showing, when it is known. */
  const storeHeaders = (token: string): Record<string, string> => {
    const store = storeId();
    return { authorization: `Bearer ${token}`, ...(store ? { 'x-vendor-id': store } : {}) };
  };

  return {
    async upload(kind, picture) {
      const token = await accessToken();
      if (!token) throw new BrandingGatewayError('noSession');
      const response = await send(`${base}/branding?kind=${kind}`, {
        method: 'POST',
        headers: { ...storeHeaders(token), 'content-type': picture.type },
        body: picture,
      }).catch(() => null);
      if (!response) throw new BrandingGatewayError('failed');
      const body = (await response.json().catch(() => null)) as Record<string, unknown> | null;
      if (!response.ok) {
        const code = typeof body?.error === 'string' ? body.error : '';
        throw new BrandingGatewayError(BY_ERROR[code] ?? 'failed');
      }
      if (typeof body?.key !== 'string' || body.key === '') throw new BrandingGatewayError('failed');
      return body.key;
    },
    // Both of these answer a store the same way the upload names one. A login
    // that runs more than one store is asked which, and a read that says nothing
    // is refused as vendor_required: the picture lands, the confirm then fails,
    // and the vendor reads "the picture did not arrive" after a successful
    // upload. Every store-scoped call carries the same store the screen shows.
    async confirm(key) {
      const token = await accessToken();
      if (!token) throw new BrandingGatewayError('noSession');
      const response = await send(`${base}/branding/${pathOf(key)}`, {
        headers: storeHeaders(token),
      }).catch(() => null);
      return response?.ok === true;
    },
    async discard(key) {
      const token = await accessToken();
      if (!token || key === '') return;
      await send(`${base}/branding/${pathOf(key)}`, {
        method: 'DELETE',
        headers: storeHeaders(token),
      }).catch(() => null);
    },
  };
}

/** The stored key without its prefix: the owner route re-adds 'brands/'. */
const pathOf = (key: string): string => (key.startsWith('brands/') ? key.slice('brands/'.length) : key);
