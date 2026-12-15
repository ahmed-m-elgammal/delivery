// The browser's only way to the branding route (workers/menu-photos). It sends
// the picture with the vendor's own sign-in and gets back the key to save; the
// gateway holds every secret.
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
}

const BY_ERROR: Record<string, BrandingFailure> = {
  unauthorized: 'noSession',
  no_vendor: 'noVendor',
  many_vendors: 'manyVendors',
  image_too_large: 'tooLarge',
  unsupported_image_type: 'badType',
  empty_body: 'badType',
};

export function createBrandingGateway(
  baseUrl: string,
  accessToken: () => Promise<string | null>,
  send: typeof fetch = fetch,
): BrandingGateway {
  const base = baseUrl.replace(/\/+$/, '');
  return {
    async upload(kind, picture) {
      const token = await accessToken();
      if (!token) throw new BrandingGatewayError('noSession');
      const response = await send(`${base}/branding?kind=${kind}`, {
        method: 'POST',
        headers: { authorization: `Bearer ${token}`, 'content-type': picture.type },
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
  };
}
