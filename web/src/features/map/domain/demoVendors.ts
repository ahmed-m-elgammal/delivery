import type { GeoPoint } from './geo.ts';

export interface DemoVendor extends GeoPoint {
  id: string;
  name: string;
}

// A box that is all land: the Arish city blocks, north of the salt flats near 31.095 N
// and south of the shoreline near 31.15 N. Checked on the rendered map.
const LAT_MIN = 31.1;
const LAT_MAX = 31.135;
const LON_MIN = 33.77;
const LON_MAX = 33.83;
const SEED_MULTIPLIER = 1664525;
const SEED_INCREMENT = 1013904223;
const SEED_MODULUS = 2 ** 32;
const UNPINNED_EVERY = 25;

/**
 * Made-up vendors on land in the launch city for the preview and the performance
 * check. A fixed seed gives the same list every run, so two runs compare. Every
 * twenty-fifth has no pin, to show how the list treats a vendor without one.
 */
export function demoVendors(count: number): DemoVendor[] {
  let seed = 1;
  const next = () => {
    seed = (seed * SEED_MULTIPLIER + SEED_INCREMENT) % SEED_MODULUS;
    return seed / SEED_MODULUS;
  };
  return Array.from({ length: count }, (_, index) => {
    const lat = LAT_MIN + next() * (LAT_MAX - LAT_MIN);
    const lon = LON_MIN + next() * (LON_MAX - LON_MIN);
    const pinned = (index + 1) % UNPINNED_EVERY !== 0;
    return { id: `demo-${index + 1}`, name: `Vendor ${index + 1}`, lat: pinned ? lat : Number.NaN, lon: pinned ? lon : Number.NaN };
  });
}

export const DEFAULT_COUNT = 40;
const MAX_COUNT = 20000;

/** `?n=` sets how many made-up vendors to draw, for the performance check; bounded so a typo cannot freeze the tab. */
export function previewCount(search: string): number {
  const asked = Number(new URLSearchParams(search).get('n'));
  if (!Number.isInteger(asked) || asked < 1) return DEFAULT_COUNT;
  return Math.min(asked, MAX_COUNT);
}
