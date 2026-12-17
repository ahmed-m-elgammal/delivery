// What the app is allowed to see: four provider-neutral fields.
//
// Every upstream is reduced to this shape here, so adding or removing a
// provider cannot change what the address form receives.

export interface Place {
  road: string | null;
  houseNumber: string | null;
  area: string | null;
  city: string | null;
}

export const EMPTY: Place = { road: null, houseNumber: null, area: null, city: null };

const text = (value: unknown): string | null =>
  typeof value === "string" && value.trim() !== "" ? value.trim() : null;

/** The point, or null when the numbers are not a real point on earth. */
export function pointFrom(url: URL): { lat: number; lon: number } | null {
  // Absent is not zero. Number(null) and Number("") are both 0, so a request
  // with only ?lon= used to become the point (0, 33.8): a real place in the
  // Gulf of Guinea, one upstream call, and a seven-day cached empty answer
  // there. Both parameters have to be present and non-empty to be a point.
  const rawLat = url.searchParams.get("lat");
  const rawLon = url.searchParams.get("lon");
  if (rawLat === null || rawLon === null) return null;
  if (rawLat.trim() === "" || rawLon.trim() === "") return null;
  const lat = Number(rawLat);
  const lon = Number(rawLon);
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  // the (0, 0) a device reports before it has a fix
  if (lat === 0 && lon === 0) return null;
  return { lat, lon };
}

export function languageFrom(url: URL): "ar" | "en" {
  return url.searchParams.get("lang") === "ar" ? "ar" : "en";
}

/**
 * ~10 m: finer than a street, coarse enough that a street shares one entry.
 * This is what makes a hundred customers on one street cost one upstream call.
 */
export function gridOf(point: { lat: number; lon: number }): string {
  return `${point.lat.toFixed(4)},${point.lon.toFixed(4)}`;
}

/** Nominatim jsonv2, reduced to the four things the app can use. */
export function placeFrom(body: unknown): Place {
  if (!body || typeof body !== "object") return EMPTY;
  const address = (body as { address?: unknown }).address;
  if (!address || typeof address !== "object") return EMPTY;
  const a = address as Record<string, unknown>;
  return {
    road: text(a.road) ?? text(a.pedestrian) ?? text(a.footway),
    houseNumber: text(a.house_number),
    area: text(a.neighbourhood) ?? text(a.suburb) ?? text(a.city_district) ?? text(a.quarter),
    city: text(a.city) ?? text(a.town) ?? text(a.village) ?? text(a.municipality),
  };
}

/** Photon's GeoJSON, reduced to the same four fields. */
export function placeFromPhoton(body: unknown): Place {
  if (!body || typeof body !== "object") return EMPTY;
  const features = (body as { features?: unknown }).features;
  if (!Array.isArray(features) || features.length === 0) return EMPTY;
  const props = (features[0] as { properties?: unknown }).properties;
  if (!props || typeof props !== "object") return EMPTY;
  const p = props as Record<string, unknown>;
  const road = text(p.street) ?? (p.osm_key === "highway" ? text(p.name) : null);
  return {
    road,
    houseNumber: text(p.housenumber),
    area: text(p.district) ?? text(p.locality),
    city: text(p.city) ?? text(p.town) ?? text(p.village),
  };
}

/** Geoapify's reverse GeoJSON, reduced to the same four fields. */
export function placeFromGeoapify(body: unknown): Place {
  if (!body || typeof body !== "object") return EMPTY;
  const features = (body as { features?: unknown }).features;
  if (!Array.isArray(features) || features.length === 0) return EMPTY;
  const props = (features[0] as { properties?: unknown }).properties;
  if (!props || typeof props !== "object") return EMPTY;
  const p = props as Record<string, unknown>;
  return {
    road: text(p.street),
    houseNumber: text(p.housenumber),
    area: text(p.suburb) ?? text(p.district) ?? text(p.neighbourhood),
    city: text(p.city) ?? text(p.town) ?? text(p.village),
  };
}

/** True when the provider answered with nothing named at this point. */
export function isEmpty(place: Place): boolean {
  return place.road === null && place.houseNumber === null && place.area === null && place.city === null;
}
