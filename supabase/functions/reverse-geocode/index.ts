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

const PHOTON = "https://photon.komoot.io/reverse";

/** Photon's GeoJSON answer, reduced to the same four fields. */
export function placeFromPhoton(body: unknown): Place {
  if (!body || typeof body !== "object") return EMPTY;
  const features = (body as { features?: unknown }).features;
  if (!Array.isArray(features) || features.length === 0) return EMPTY;
  const props = (features[0] as { properties?: unknown }).properties;
  if (!props || typeof props !== "object") return EMPTY;
  const p = props as Record<string, unknown>;
  const text = (value: unknown): string | null =>
    typeof value === "string" && value.trim() !== "" ? value.trim() : null;
  const road = text(p.street) ?? (p.osm_key === "highway" ? text(p.name) : null);
  return {
    road,
    houseNumber: text(p.housenumber),
    area: text(p.district) ?? text(p.locality),
    city: text(p.city) ?? text(p.town) ?? text(p.village),
  };
}

/** What a fetch answered, or the exception's message when it never got there. */
async function attempt(
  url: URL,
  headers: Record<string, string> = {},
): Promise<{ status: number | string; body: unknown }> {
  try {
    const response = await fetch(url, { headers });
    if (!response.ok) return { status: response.status, body: null };
    return { status: response.status, body: await response.json().catch(() => null) };
  } catch (e) {
    return { status: (e as Error).message.slice(0, 80), body: null };
  }
}

Deno.serve(async (req) => {
  if (req.method !== "GET") return reply(405, { error: "method_not_allowed" });
  const url = new URL(req.url);
  const point = pointFrom(url);
  if (!point) return reply(400, { error: "invalid_point" });
  const lang = languageFrom(url);

  const key = `${point.lat.toFixed(4)},${point.lon.toFixed(4)},${lang}`;
  const hit = cache.get(key);
  if (hit) return reply(200, hit);

  // Photon first: free, no key, and it answers cloud egress where Nominatim's
  // usage policy refuses it. Nominatim is still tried when Photon names nothing
  // rather than only when it errors, because Photon's Arabic is thinner.
  const photon = new URL(PHOTON);
  photon.searchParams.set("lat", String(point.lat));
  photon.searchParams.set("lon", String(point.lon));
  photon.searchParams.set("limit", "1");
  const first = await attempt(photon, { Accept: "application/json" });
  const fromPhoton = placeFromPhoton(first.body);
  if (fromPhoton.road || fromPhoton.city) {
    if (cache.size < 5000) cache.set(key, fromPhoton);
    return reply(200, { ...fromPhoton, provider: "photon" });
  }

  const target = new URL(NOMINATIM);
  target.searchParams.set("format", "jsonv2");
  target.searchParams.set("lat", String(point.lat));
  target.searchParams.set("lon", String(point.lon));
  target.searchParams.set("zoom", "18");
  target.searchParams.set("accept-language", lang);
  const second = await attempt(target, {
    "User-Agent": USER_AGENT,
    Accept: "application/json",
  });
  const fromNominatim = placeFrom(second.body);
  if (fromNominatim.road || fromNominatim.city) {
    if (cache.size < 5000) cache.set(key, fromNominatim);
    return reply(200, { ...fromNominatim, provider: "nominatim" });
  }

  // Neither named anything. If neither even answered, that is a different fault
  // from a provider answering "nothing here", so say which, and whether outbound
  // fetch works at all from this runtime.
  if (first.status === 200 && second.status === 200) {
    if (cache.size < 5000) cache.set(key, EMPTY);
    return reply(200, { ...EMPTY, provider: "none" });
  }
  // Is the egress broken, or is it Cloudflare refusing these two hosts? The
  // providers above are both behind Cloudflare; these three are not, and one of
  // them answering is the difference between "this project has no egress" and
  // "these two hosts will not talk to us".
  const [github, httpbin, google] = await Promise.all([
    attempt(new URL("https://api.github.com/zen")),
    attempt(new URL("https://httpbin.org/get")),
    attempt(new URL("https://www.google.com/generate_204")),
  ]);
  return reply(502, {
    error: "upstream_failed",
    photon: first.status,
    nominatim: second.status,
    outbound_ok: [github, httpbin, google].some((r) => r.status === 200 || r.status === 204),
    probe_github: github.status,
    probe_httpbin: httpbin.status,
    probe_google: google.status,
  });
});
