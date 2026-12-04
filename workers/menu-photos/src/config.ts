// Everything that changes in one place.

export const LIMITS = {
  /** Matches the menu worker's own cap, so a photo that passes here is never refused there. */
  image_bytes: 2 * 1024 * 1024,
} as const;

export const IMAGE_TYPES: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

/** Object keys are menus/<vendor uuid>/<uuid>.<ext>; nothing else is ever read back. */
export const KEY_PATTERN =
  /^menus\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/[0-9a-f-]{36}\.(jpg|png|webp)$/;
