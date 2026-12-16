// An item's own picture: where a customer's phone reads it, and what a picker
// may hand over.
//
// The picture is stored by the menu photo gateway (workers/menu-photos) under
// menus/<vendor>/<file>, the same prefix a photographed menu page uses, so the
// customer app's own address builder (menuPhotoUrl in packages/catalog) reads
// it with no change: /menu/<vendor>/<file> on the gateway.
//
// One picture per item, set by hand from the item (Ali, 15 Dec 2026: each item
// has its own photo, and the vendor sets them one by one). The reader is not
// involved: it reads a printed menu into names and prices, and nothing else.

/** The types the gateway stores. Anything else is refused before it is sent. */
export const ITEM_PHOTO_TYPES = ['image/jpeg', 'image/png', 'image/webp'];

/**
 * The most the gateway takes in one upload. The picture is shrunk in the browser
 * first, so this is the budget the shrunk copy has to fit, not the size of the
 * file the vendor picked.
 */
export const MAX_ITEM_PHOTO_BYTES = 2 * 1024 * 1024;

/**
 * The largest file the picker will read at all. A phone camera picture is
 * several megabytes and is shrunk before it is sent; past this the file is not a
 * picture anyone meant to put on one dish.
 */
export const MAX_PICKED_PHOTO_BYTES = 12 * 1024 * 1024;

export type PhotoProblem = 'badType' | 'tooLarge';

/** Checks the picked file before it is read; null when it is worth reading. */
export function photoProblem(picture: { type: string; size: number }): PhotoProblem | null {
  if (!ITEM_PHOTO_TYPES.includes(picture.type) || picture.size === 0) return 'badType';
  if (picture.size > MAX_PICKED_PHOTO_BYTES) return 'tooLarge';
  return null;
}

/**
 * The address a customer's phone reads the picture from, or null when there is
 * nothing to show: no key, or a build with no gateway address.
 *
 * The stored key is menus/<vendor>/<file> and the public route re-adds 'menus/',
 * the way the app's menuPhotoUrl builds it.
 */
/**
 * The address of the 256 px thumbnail that sits beside a stored picture.
 *
 * The gateway stores it under the photo's own key with `.thumb` before the
 * extension, so the address needs nothing from the database: the item keeps
 * pointing at one key and both sizes are reachable from it. A thumbnail that has
 * not been written yet answers with the full picture rather than a broken tile
 * (see readPublic in workers/menu-photos), so a slot can always ask for it.
 */
export function itemPhotoThumbUrl(key: string, base: string): string | null {
  const full = itemPhotoUrl(key, base);
  if (full === null) return null;
  return full.replace(/\.(jpg|jpeg|png|webp)$/i, '.thumb.jpg');
}

export function itemPhotoUrl(key: string, base: string): string | null {
  const stored = key.trim();
  const address = base.trim().replace(/\/+$/, '');
  if (stored === '' || address === '') return null;
  const path = stored.startsWith('menus/') ? stored.slice('menus/'.length) : stored;
  return `${address}/menu/${path}`;
}
