import { DEFAULT_CENTER } from './mapConfig.ts';
import type { GeoPoint } from './geo.ts';

export interface DemoVendor extends GeoPoint {
  id: string;
  name: string;
}

const SPREAD_DEG = 0.06;
const SEED_MULTIPLIER = 1664525;
const SEED_INCREMENT = 1013904223;
const SEED_MODULUS = 2 ** 32;
const UNPINNED_EVERY = 25;

/**
 * Made-up vendors around the launch city for the preview and the performance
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
    const lat = DEFAULT_CENTER.lat + (next() - 0.5) * SPREAD_DEG;
    const lon = DEFAULT_CENTER.lon + (next() - 0.5) * SPREAD_DEG;
    const pinned = (index + 1) % UNPINNED_EVERY !== 0;
    return { id: `demo-${index + 1}`, name: `Vendor ${index + 1}`, lat: pinned ? lat : Number.NaN, lon: pinned ? lon : Number.NaN };
  });
}

export const DEFAULT_COUNT = 40;
const MAX_COUNT = 5000;

/** `?n=` sets how many made-up vendors to draw, for the performance check; bounded so a typo cannot freeze the tab. */
export function previewCount(search: string): number {
  const asked = Number(new URLSearchParams(search).get('n'));
  if (!Number.isInteger(asked) || asked < 1) return DEFAULT_COUNT;
  return Math.min(asked, MAX_COUNT);
}
