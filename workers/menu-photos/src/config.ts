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
