// The vendor's two pictures: the logo (home cards and the vendor page info
// card) and the cover (behind the vendor page header).
//
// The bytes live in the menu photo gateway's bucket (workers/menu-photos) under
// brands/<vendor>/<uuid>.<ext>, and are served to anybody at
// /brand/<vendor>/<file>, the same shape a menu photo is served at /menu/.
// What this dashboard holds is the key, on vendors.logo_key and
// vendors.cover_key, and only set_vendor_branding (0189) writes it: a vendor
// may never point its logo at another vendor's picture.

export type BrandingKind = 'logo' | 'cover';

export const BRANDING_KINDS: BrandingKind[] = ['logo', 'cover'];

/** The types the gateway stores. Anything else is refused before it is sent. */
export const PICTURE_TYPES = ['image/jpeg', 'image/png', 'image/webp'];

/**
 * The most the gateway takes in one upload. A picture is shrunk in the browser
 * first, so this is the budget the shrunk copy has to fit, not the size of the
 * file the vendor picked.
 */
export const MAX_PICTURE_BYTES = 2 * 1024 * 1024;

/**
 * The largest file the picker will read at all. A phone camera picture is
 * several megabytes and is shrunk before it is sent; past this the file is not
 * a picture anyone meant to upload here.
 */
export const MAX_PICKED_BYTES = 12 * 1024 * 1024;

export interface Branding {
  /** vendors.logo_key, or '' when the vendor has no logo yet. */
  logoKey: string;
  /** vendors.cover_key, or '' when the vendor has no cover yet. */
  coverKey: string;
}

export type BrandingFailure =
  | 'notSignedIn'
  | 'notAllowed'
  | 'invalidKey'
  | 'invalidKind'
  | 'notStored'
  | 'vendorNotFound'
  | 'notConnected'
  | 'noSession'
  | 'noVendor'
  | 'chooseStore'
  | 'notYourStore'
  | 'tooLarge'
  | 'badType'
  | 'failed';

/** The codes set_vendor_branding (0189) raises, as the screen names them. */
const FAILURE_BY_CODE: Record<string, BrandingFailure> = {
  not_signed_in: 'notSignedIn',
  not_your_vendor: 'notAllowed',
  invalid_key: 'invalidKey',
  invalid_kind: 'invalidKind',
};

/** 'vendor_branding:not_your_vendor' becomes a code the screen localizes. */
export function brandingFailureFor(message: string | undefined): BrandingFailure {
  const code = (message ?? '').split(':')[1]?.trim();
  return (code && FAILURE_BY_CODE[code]) || 'failed';
}

/** Checks the picked file before it is read; null when it is worth reading. */
export function pictureProblem(picture: { type: string; size: number }): BrandingFailure | null {
  if (!PICTURE_TYPES.includes(picture.type) || picture.size === 0) return 'badType';
  if (picture.size > MAX_PICKED_BYTES) return 'tooLarge';
  return null;
}

/** The key of the other slot, so one screen can speak about both the same way. */
export function keyOf(branding: Branding, kind: BrandingKind): string {
  return kind === 'logo' ? branding.logoKey : branding.coverKey;
}

/** The same [Branding] with one slot changed. */
export function withKey(branding: Branding, kind: BrandingKind, key: string): Branding {
  return kind === 'logo' ? { ...branding, logoKey: key } : { ...branding, coverKey: key };
}

/**
 * The address a customer's phone reads the picture from, or null when there is
 * nothing to show: no key, or a build with no gateway address.
 *
 * The stored key is brands/<vendor>/<file> and the public route re-adds
 * 'brands/', the way menuPhotoUrl builds the menu route.
 */
export function brandingUrl(key: string, base: string): string | null {
  const stored = key.trim();
  const address = base.trim().replace(/\/+$/, '');
  if (stored === '' || address === '') return null;
  const path = stored.startsWith('brands/') ? stored.slice('brands/'.length) : stored;
  return `${address}/brand/${path}`;
}
