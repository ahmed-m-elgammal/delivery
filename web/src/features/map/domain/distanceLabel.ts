import type { Locale } from '../../../i18n/index.tsx';
import { formatCount, formatDecimal } from '../../../lib/format.ts';

const METRES_PER_KM = 1000;
const METRE_STEP = 10;
const KM_DECIMALS = 10;

export interface DistanceLabel {
  /** The i18n key: map.distance.m or map.distance.km. */
  key: 'map.distance.m' | 'map.distance.km';
  value: string;
}

/** Under a kilometre in tens of metres, above it to one decimal. Western digits (Ali's decision). */
export function distanceLabel(km: number, locale: Locale): DistanceLabel {
  if (km < 1) {
    const metres = Math.max(METRE_STEP, Math.round((km * METRES_PER_KM) / METRE_STEP) * METRE_STEP);
    return { key: 'map.distance.m', value: formatCount(metres, locale) };
  }
  return { key: 'map.distance.km', value: formatDecimal(Math.round(km * KM_DECIMALS) / KM_DECIMALS, locale) };
}
