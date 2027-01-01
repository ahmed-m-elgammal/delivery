// A picture on a menu row is a key to a photo this system already stores, and
// nothing else.
//
// The approve step checks the field: 0373's approve_item_edit refuses any
// photo_ref that menu_photo_key_of_vendor does not accept (22023, "photo_ref
// must be a stored menu photo key"). So a proposal carrying the sheet's own
// file name - "images/94475.webp" - is queued happily and then refused one row
// at a time, with nothing on screen saying why. That is how 3,918 pharmacy rows
// were lost on 1 Jan 2027: the import wrote the picture path, every approve was
// refused, and the only item that went live was the one row with no picture.
//
// The shape is the one the photo gateway writes (workers/menu-photos/src/
// config.ts KEY_PATTERN, and 0168's menu_photo_key_ok):
//   menus/<shop uuid>/<photo uuid>.<jpg|png|webp>
// A spreadsheet cannot carry one, so the import refuses the row up front
// instead of queueing it. The one flow that can is the menu reader: it uploads
// the picture first and passes back the key it was given.

/** The server's own shape, character for character: 0168 menu_photo_key_ok. */
const STORED_PHOTO_KEY = /^menus\/[0-9a-f-]{36}\/[0-9a-f-]{36}\.(jpg|png|webp)$/;

/** True when the value is a photo key this system stored, as the server reads it. */
export function isStoredMenuPhotoKey(value: string): boolean {
  return STORED_PHOTO_KEY.test(value);
}

/** The shop a stored key belongs to, or null when the value is not a stored key. */
export function photoKeyShop(value: string): string | null {
  if (!isStoredMenuPhotoKey(value)) return null;
  return value.split('/')[1] ?? null;
}

/**
 * True when the key is a stored photo in this shop's own folder. The server
 * checks the same thing (0168 menu_photo_key_of_vendor), so a key from another
 * shop is refused here rather than by a row that fails at approval.
 */
export function isPhotoKeyForShop(value: string, shopId: string): boolean {
  return photoKeyShop(value) === shopId;
}
