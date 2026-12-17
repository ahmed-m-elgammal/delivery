// reverse-geocode: names the street at a point, for the address form's
// "use my location".
//
// The app calls this with ?lat=&lon=&lang= and gets back provider-neutral
// fields: { road, houseNumber, area, city }. Nulls mean the provider has
// nothing there, which is the normal answer in a town whose streets are mostly
// unnamed in OpenStreetMap, and the app treats it as "nothing to fill".
//
// Why a proxy at all: the provider is a detail of this file. Swapping Nominatim
// for a paid provider is a change here and a deploy, not an app release. The
// app also never gets to hold a provider key, and the request carries the
// User-Agent OpenStreetMap's usage policy requires, which a phone app cannot
// reliably set.
//
// Nominatim's policy (https://operations.osmfoundation.org/policies/nominatim/):
// at most one request per second, an identifying User-Agent, and results must
// be cached on our side. The in-memory cache below is per instance and is what
// keeps a screen full of taps from turning into a burst; it is not shared
// between instances, so a real cache belongs in front of this if the volume
// ever justifies one.

const NOMINATIM = "https://nominatim.openstreetmap.org/reverse";
const USER_AGENT =
  "Marketak/1.0 (delivery address autofill; +https://marketak.app)";

interface Place {
  road: string | null;
  houseNumber: string | null;
  area: string | null;
  city: string | null;
}

const EMPTY: Place = { road: null, houseNumber: null, area: null, city: null };

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      // a street name at a point does not change by the minute, and caching is
      // a condition of using the provider at all
      "Cache-Control": "public, max-age=86400",
    },
  });
}

/** Reads the numbers out of the query string, or null when they are not real. */
export function pointFrom(url: URL): { lat: number; lon: number } | null {
  const lat = Number(url.searchParams.get("lat"));
  const lon = Number(url.searchParams.get("lon"));
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  // the (0, 0) a device reports before it has a fix
  if (lat === 0 && lon === 0) return null;
  return { lat, lon };
}

/** Two languages, because the app has two; anything else is English. */
export function languageFrom(url: URL): "ar" | "en" {
  return url.searchParams.get("lang") === "ar" ? "ar" : "en";
}

/**
 * Nominatim's answer, reduced to the four things the app can use.
 *
 * Only `road` and `house_number` become a street line; the city is carried
 * separately and never folded into it. A line that says just the city would
 * pass the app's own address rule and put a rider on a street nobody chose.
 */
export function placeFrom(body: unknown): Place {
  if (!body || typeof body !== "object") return EMPTY;
  const address = (body as { address?: unknown }).address;
  if (!address || typeof address !== "object") return EMPTY;
  const a = address as Record<string, unknown>;
  const text = (value: unknown): string | null =>
    typeof value === "string" && value.trim() !== "" ? value.trim() : null;
  return {
    road: text(a.road) ?? text(a.pedestrian) ?? text(a.footway),
    houseNumber: text(a.house_number),
    area: text(a.neighbourhood) ?? text(a.suburb) ?? text(a.city_district) ??
      text(a.quarter),
    city: text(a.city) ?? text(a.town) ?? text(a.village) ?? text(a.municipality),
  };
}

const cache = new Map<string, Place>();

Deno.serve(async (req) => {
  if (req.method !== "GET") return reply(405, { error: "method_not_allowed" });
  const url = new URL(req.url);
  const point = pointFrom(url);
  if (!point) return reply(400, { error: "invalid_point" });
  const lang = languageFrom(url);

  // ~10 m of precision: finer than a street, coarse enough to share a cache
  const key = `${point.lat.toFixed(4)},${point.lon.toFixed(4)},${lang}`;
  const hit = cache.get(key);
  if (hit) return reply(200, hit);

  const target = new URL(NOMINATIM);
  target.searchParams.set("format", "jsonv2");
  target.searchParams.set("lat", String(point.lat));
  target.searchParams.set("lon", String(point.lon));
  target.searchParams.set("zoom", "18");
  target.searchParams.set("accept-language", lang);

  try {
    const response = await fetch(target, {
      headers: { "User-Agent": USER_AGENT, Accept: "application/json" },
    });
    if (!response.ok) {
      console.error("reverse-geocode upstream:", response.status);
      return reply(502, { error: "upstream_failed" });
    }
    const place = placeFrom(await response.json().catch(() => null));
    if (cache.size < 5000) cache.set(key, place);
    return reply(200, place);
  } catch (e) {
    console.error("reverse-geocode failed:", (e as Error).message);
    return reply(502, { error: "upstream_failed" });
  }
});
