'use client';

import { useMemo } from 'react';
import { sortNearest, type GeoPoint, type WithDistance } from '../domain/geo';

/** Vendors nearest first from the origin; the order is recomputed only when the pin or the list changes. */
export function useNearestVendors<T extends GeoPoint>(vendors: readonly T[], origin: GeoPoint | null): WithDistance<T>[] {
  return useMemo(() => sortNearest(vendors, origin, (vendor) => vendor), [vendors, origin]);
}
