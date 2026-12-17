// Reverse geocode: a point in, the street at it out.
//
// Why this exists on Cloudflare rather than in the Supabase function: Nominatim
// and Photon are both behind Cloudflare, and both answer 403 to Supabase's
// function egress while api.github.com, httpbin.org and google.com answer
// normally from the same runtime. Cloudflare does not refuse its own network.
//
// It is deliberately not a proxy. The only inputs are lat, lon and lang; there
// is no URL parameter, no header passthrough and no other host is reachable from
// here. Nominatim's policy asks for an identifying User-Agent, a contact and no
// hammering, which is why every answer is cached at the edge for a day keyed on
// a ~10 m grid - a hundred customers on one street cost one lookup.

export interface Env {
  NOMINATIM_URL: string;
  USER_AGENT: string;
  ALLOWED_ORIGIN: string;
}

export interface Place {
  road: string | null;
  houseNumber: string | null;
  area: string | null;
  city: string | null;
}

const EMPTY: Place = { road: null, houseNumber: null, area: null, city: null };

function cors(env: Env): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": env.ALLOWED_ORIGIN || "*",
    "Access-Control-Allow-Methods": "GET, OPTIONS",
    "Access-Control-Allow-Headers": "content-type, authorization",
  };
}

function reply(status: number, body: unknown, env: Env, maxAge = 0): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": maxAge > 0 ? `public, max-age=${maxAge}` : "no-store",
      ...cors(env),
    },
  });
}

/** The point, or null when the numbers are not a real point on earth. */
export function pointFrom(url: URL): { lat: number; lon: number } | null {
  const lat = Number(url.searchParams.get("lat"));
  const lon = Number(url.searchParams.get("lon"));
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  // the (0, 0) a device reports before it has a fix
  if (lat === 0 && lon === 0) return null;
  return { lat, lon };
}

export function languageFrom(url: URL): "ar" | "en" {
  return url.searchParams.get("lang") === "ar" ? "ar" : "en";
}

/** Nominatim's answer, reduced to the four things the app can use. */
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
    area: text(a.neighbourhood) ?? text(a.suburb) ?? text(a.city_district) ?? text(a.quarter),
    city: text(a.city) ?? text(a.town) ?? text(a.village) ?? text(a.municipality),
  };
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors(env) });
    }
    if (request.method !== "GET") return reply(405, { error: "method_not_allowed" }, env);

    const point = pointFrom(url);
    if (!point) return reply(400, { error: "invalid_point" }, env);
    const lang = languageFrom(url);

    // ~10 m: finer than a street, coarse enough that a street shares one entry
    const grid = `${point.lat.toFixed(4)},${point.lon.toFixed(4)}`;
    const cache = caches.default;
    const key = new Request(`https://geocode.cache/${grid}?lang=${lang}`, { method: "GET" });
    const hit = await cache.match(key);
    if (hit) {
      const body = (await hit.json()) as Place;
      return reply(200, body, env, 86400);
    }

    const target = new URL(env.NOMINATIM_URL);
    target.searchParams.set("format", "jsonv2");
    target.searchParams.set("lat", String(point.lat));
    target.searchParams.set("lon", String(point.lon));
    target.searchParams.set("zoom", "18");
    target.searchParams.set("accept-language", lang);

    let response: Response;
    try {
      response = await fetch(target, {
        headers: { "User-Agent": env.USER_AGENT, Accept: "application/json" },
      });
    } catch (e) {
      return reply(502, { error: "upstream_unreachable", detail: (e as Error).message.slice(0, 80) }, env);
    }
    if (!response.ok) {
      return reply(502, { error: "upstream_failed", status: response.status }, env);
    }

    const place = placeFrom(await response.json().catch(() => null));
    // Cache even the empty answer: "nothing named here" is a real answer and
    // asking again tomorrow will not change it.
    ctx.waitUntil(
      cache.put(
        key,
        new Response(JSON.stringify(place), {
          headers: { "Content-Type": "application/json", "Cache-Control": "public, max-age=86400" },
        }),
      ),
    );
    return reply(200, place, env, 86400);
  },
};
