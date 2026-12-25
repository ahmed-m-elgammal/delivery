// Everything that changes in one place.

export const LIMITS = {
  /** Matches the menu worker's own cap, so a photo that passes here is never refused there. */
  image_bytes: 2 * 1024 * 1024,
  /** Matches the menu worker's own cap on one translation, so text that passes
   * here is never refused there. */
  translate_chars: 600,
  /**
   * A thumbnail is 256 px on its long side, which lands around 14 KB at quality
   * 80. 96 KB is room for a busy picture, not room for a second full photo.
   */
  thumb_bytes: 96 * 1024,
} as const;

export const IMAGE_TYPES: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

/** Object keys are menus/<vendor uuid>/<uuid>.<ext>; nothing else is ever read back. */
export const KEY_PATTERN =
  /^menus\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/([0-9a-f-]{36})\.(jpg|png|webp)$/;

/**
 * A vendor's logo or cover: brands/<vendor uuid>/<uuid>.<ext>, the same shape a
 * menu photo has under menus/. Kept apart from KEY_PATTERN because the two are
 * not interchangeable: /photos/<key> only ever answers a menu photo, and the
 * key a vendor writes to vendors.logo_key (0189) must be one of these.
 */
export const BRAND_KEY_PATTERN =
  /^brands\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/[0-9a-f-]{36}\.(jpg|png|webp)$/;

/**
 * A library product's picture: library/<product uuid>/<uuid>.webp, the key the
 * import writes (0326, tools/import_item_library.mjs). It is our picture of a
 * product and not a shop's picture of its menu, so it is neither a menu key nor
 * a brand key, and it is public for the same reason the other two are: every
 * vendor adds the same product with the same picture, and a product card on a
 * phone has to draw it before anyone signs in.
 */
export const LIBRARY_KEY_PATTERN =
  /^library\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/[0-9a-f-]{36}\.webp$/;

/**
 * The thumbnail that sits beside a stored photo: menus/<vendor>/<uuid>.thumb.jpg.
 *
 * Derived from the photo's own key rather than stored anywhere, so a slot that
 * wants a small picture needs no new column and no second pointer: the address
 * is the photo's address with `.thumb` before the extension. Only JPEG, because
 * that is what the dashboard's canvas writes.
 */
export const THUMB_PATTERN =
  /^menus\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/([0-9a-f-]{36})\.thumb\.jpg$/;

/**
 * The library key behind a path a client built on the menu route.
 *
 * A shop item added from the library (0331) stores the library's own key,
 * library/<product>/<uuid>.webp, and both apps build an item's address the only
 * way they know how: the menu route with the stored key after it, and for a tile
 * the same address with `.thumb` before the extension. That asked this gateway
 * for menus/library/<product>/<uuid>.webp, which is not a menu key, and the tile
 * was a broken picture - on every shop that adds from the library.
 *
 * A library picture has no thumbnail: it is stored once, at about 14 KB, which
 * is smaller than a menu thumbnail is allowed to be. So the thumbnail address
 * answers with the picture itself rather than a 404.
 */
export function libraryKeyOnMenuPath(rest: string): string | null {
  if (!rest.startsWith('library/')) return null;
  const key = rest.replace(/\.thumb\.jpg$/i, '.webp');
  return LIBRARY_KEY_PATTERN.test(key) ? key : null;
}

/** The thumbnail key for a stored photo's key, or null when the key is not one. */
export function thumbKeyOf(key: string): string | null {
  const match = KEY_PATTERN.exec(key);
  return match ? `menus/${match[1]}/${match[2]}.thumb.jpg` : null;
}

/**
 * True for a key this gateway could have written itself, which is all the two
 * public read routes serve: they carry no token, so the pattern is the fence.
 */
export function isPublicKey(key: string): boolean {
  return (
    KEY_PATTERN.test(key) ||
    BRAND_KEY_PATTERN.test(key) ||
    THUMB_PATTERN.test(key) ||
    LIBRARY_KEY_PATTERN.test(key)
  );
}

/**
 * Neurons per token, published by Cloudflare for mistral-small-3.1-24b-instruct:
 * 31,876 per million input tokens and 50,488 per million output tokens
 * (developers.cloudflare.com/workers-ai/platform/pricing/, read 2026-12-06).
 *
 * A vendor's ledger is charged at these rates times the token counts the model
 * itself reports, so it is a model of the bill and not the bill. The free
 * allowance is 10,000 neurons a day for the whole account.
 */
export const NEURONS = { input: 31876 / 1e6, output: 50488 / 1e6 } as const;

/** One dense page is three strip passes at about 120 neurons each, so this is
 * the worst case one photo can cost, and what a photo reserves up front. */
export const WORST_PHOTO_NEURONS = 360;

/** Ceilings live in wrangler.toml vars, not here, so they move when the first
 * real bill arrives. These are only the fallbacks if a var is missing. */
export const DEFAULT_DAILY_NEURON_BUDGET = 4000;
export const DEFAULT_OPERATION_CEILING = 500;

/**
 * One translation, worst case, from the measured numbers: the prompt plus a
 * 600 character menu line is about 198 input tokens, and the worker caps a reply
 * at 400 tokens. 198 x 31,876/M + 400 x 50,488/M = 26.5 neurons, so 27. A real
 * line costs about 6.5; the difference is the headroom a reservation needs.
 */
export const WORST_TRANSLATE_NEURONS = 27;
