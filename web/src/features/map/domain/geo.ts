// Straight-line geometry for the map (docs/hosting-free-tiers-v1.1.md, step 2):
// distances are as the crow flies, vendors sort nearest first. Road distance
// and the x1.3 road factor stay on the server's fee engine.

export interface GeoPoint {
  lat: number;
  lon: number;
}

const EARTH_RADIUS_KM = 6371.0088;
const DEGREES_TO_RADIANS = Math.PI / 180;
const MAX_LAT = 90;
const MAX_LON = 180;

/** Great-circle distance in kilometres (haversine). */
export function haversineKm(a: GeoPoint, b: GeoPoint): number {
  const dLat = (b.lat - a.lat) * DEGREES_TO_RADIANS;
  const dLon = (b.lon - a.lon) * DEGREES_TO_RADIANS;
  const h =
    Math.sin(dLat / 2) ** 2
    + Math.cos(a.lat * DEGREES_TO_RADIANS) * Math.cos(b.lat * DEGREES_TO_RADIANS) * Math.sin(dLon / 2) ** 2;
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.min(1, Math.sqrt(h)));
}

/**
 * A pin the server would accept (same guard as add_address, migration 0037):
 * finite numbers in range, and never (0, 0), which a device reports before it
 * has a fix.
 */
export function isUsablePin(point: GeoPoint | null | undefined): point is GeoPoint {
  if (!point) return false;
  const { lat, lon } = point;
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return false;
  if (Math.abs(lat) > MAX_LAT || Math.abs(lon) > MAX_LON) return false;
  return !(lat === 0 && lon === 0);
}

export interface WithDistance<T> {
  item: T;
  /** Null when the item has no usable pin, so it sorts after every pinned item. */
  distanceKm: number | null;
}

/**
 * Nearest first. Items without a usable pin keep their original order at the
 * end. Ties keep the original order, so the list never reshuffles between
 * renders. Runs in O(n log n) with one distance computed per item.
 */
export function sortNearest<T>(
  items: readonly T[],
  origin: GeoPoint | null,
  pointOf: (item: T) => GeoPoint | null | undefined,
): WithDistance<T>[] {
  const rows = items.map((item, index) => {
    const point = pointOf(item);
    const distanceKm = origin && isUsablePin(origin) && isUsablePin(point) ? haversineKm(origin, point) : null;
    return { item, distanceKm, index };
  });
  rows.sort((a, b) => {
    if (a.distanceKm === null && b.distanceKm === null) return a.index - b.index;
    if (a.distanceKm === null) return 1;
    if (b.distanceKm === null) return -1;
    return a.distanceKm - b.distanceKm || a.index - b.index;
  });
  return rows.map(({ item, distanceKm }) => ({ item, distanceKm }));
}

/** The box around a set of points as [west, south, east, north], or null for none. */
export function boundsOf(points: readonly GeoPoint[]): [number, number, number, number] | null {
  const usable = points.filter(isUsablePin);
  if (usable.length === 0) return null;
  const lons = usable.map((p) => p.lon);
  const lats = usable.map((p) => p.lat);
  return [Math.min(...lons), Math.min(...lats), Math.max(...lons), Math.max(...lats)];
}
