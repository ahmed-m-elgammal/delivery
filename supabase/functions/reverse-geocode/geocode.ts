// reverse-geocode: names the street at a point, for the address form's
// "use my location".
//
// The provider work happens in workers/geocode on Cloudflare: Nominatim and
// Photon both answer 403 to this runtime's egress, and Cloudflare does not
// refuse its own network. This function is the app's authenticated door to that
// worker. It keeps the worker's shared key off the phone, and the platform's
// JWT check (left on for this function, see deploy-functions.yml) means only a
// signed-in customer can spend our provider quota.
//
// The app POSTs { lat, lon } and gets provider-neutral fields back:
// { road, houseNumber, area, city }. Nulls mean the provider names nothing
// there, which is the normal answer in a town whose streets are mostly unnamed
// in OpenStreetMap, and the app treats it as "nothing to fill" rather than as
// an error it has to explain to a customer.
//
// There is no language input. The worker asks every provider for the Arabic
// name of the street (ANSWER_LANGUAGE in workers/geocode), because the line
// stored on an address is the one the rider reads at the door, and the app's
// own language is about what the customer reads on screen.

export interface Place {
  road: string | null;
  houseNumber: string | null;
  area: string | null;
  city: string | null;
}

export const EMPTY: Place = { road: null, houseNumber: null, area: null, city: null };

/** Where the worker answers. Set as a function secret; empty means no geocoder. */
export const WORKER_URL_ENV = "GEOCODE_URL";

/** The worker's shared key, when it has one. Server-side only, never the app. */
export const WORKER_KEY_ENV = "GEOCODE_KEY";

/**
 * How long the worker gets, and the middle rung of one ladder.
 *
 * The worker bounds each upstream at 1800 ms and may ask two, so its own worst
 * case is 3.6 s: 4500 ms leaves room for that and for the two hops, and is
 * still shorter than the app's 5 s (AppDuration.geocodeWait). The three used to
 * be 4000 / 4000 / 4000, which meant a two-upstream miss was cut off by this
 * function and again by the phone before the worker could finish.
 */
export const WORKER_TIMEOUT_MS = 4500;

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      // a street name at a point does not change by the minute, and the worker
      // caches on a ~10 m grid behind this
      "Cache-Control": "public, max-age=86400",
    },
  });
}

/**
 * The point, or null when the numbers are not a real point on earth.
 *
 * A JSON body from the app, not a query string: the app calls this through its
 * own Supabase client, which sends a POST body and attaches the customer's
 * token, so there is one way in and one way to be refused.
 */
export function pointFrom(body: unknown): { lat: number; lon: number } | null {
  // Absent is not zero: Number(null) and Number("") are both 0, so a request
  // with only ?lon= would become the point (0, 33.8) and spend a worker call on
  // a place nobody asked about. Both parameters must be present and non-empty.
  if (!body || typeof body !== "object") return null;
  const b = body as Record<string, unknown>;
  const lat = Number(b.lat);
  const lon = Number(b.lon);
  // Absent is not zero: Number(null) and Number(undefined) are 0 and NaN, so a
  // body with only a longitude used to become the point (0, 33.8).
  if (b.lat === null || b.lat === undefined || b.lat === "") return null;
  if (b.lon === null || b.lon === undefined || b.lon === "") return null;
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  // the (0, 0) a device reports before it has a fix
  if (lat === 0 && lon === 0) return null;
  return { lat, lon };
}

const text = (value: unknown): string | null =>
  typeof value === "string" && value.trim() !== "" ? value.trim() : null;

/**
 * The worker's answer, reduced to the four fields the app can use.
 *
 * Only those four are copied. Whatever else the worker sends - which upstream
 * answered, whether it was a cache hit, what the budget has left - is not the
 * app's business and must never end up in an address line.
 */
export function placeFrom(body: unknown): Place {
  if (!body || typeof body !== "object") return EMPTY;
  const p = body as Record<string, unknown>;
  return {
    road: text(p.road),
    houseNumber: text(p.houseNumber),
    area: text(p.area),
    city: text(p.city),
  };
}

export interface WorkerConfig {
  url: string;
  key: string;
  timeout: number;
  fetch: typeof fetch;
}

export type GeocodeResult =
  | { ok: true; place: Place }
  | { ok: false; status: number; error: string; workerStatus?: number | string };

/**
 * One call to the worker: the four fields, or the reason there are none.
 *
 * The two failures are kept apart on purpose. No configured worker is our
 * configuration; a worker that answers badly is the worker. Both come back as a
 * result rather than an exception, because the caller has to answer a customer
 * either way.
 */
export async function geocode(
  point: { lat: number; lon: number },
  cfg: WorkerConfig,
): Promise<GeocodeResult> {
  if (!cfg.url) return { ok: false, status: 503, error: "geocoder_not_configured" };
  const target = new URL(cfg.url);
  target.searchParams.set("lat", String(point.lat));
  target.searchParams.set("lon", String(point.lon));
  const headers: Record<string, string> = { Accept: "application/json" };
  if (cfg.key) headers["x-geocode-key"] = cfg.key;

  let workerStatus: number | string;
  let body: unknown = null;
  try {
    const response = await cfg.fetch(target, {
      headers,
      signal: AbortSignal.timeout(cfg.timeout),
    });
    workerStatus = response.status;
    if (response.ok) body = await response.json().catch(() => null);
  } catch (e) {
    workerStatus = (e as Error).message.slice(0, 80);
  }
  if (workerStatus !== 200) {
    return { ok: false, status: 502, error: "upstream_failed", workerStatus };
  }
  return { ok: true, place: placeFrom(body) };
}

/**
 * The function, with the worker it asks passed in.
 *
 * Kept apart from [handle] so a test can exercise the method gate, the body
 * validation and the answer without a running server, a Deno environment or a
 * global fetch to stub. The deploy smoke is the only thing that used to touch
 * this code, which is how a POST-only gate and a GET client stayed green at the
 * same time.
 */
export async function handleWith(
  req: Request,
  cfg: WorkerConfig,
): Promise<Response> {
  // POST only. The app calls this through its own Supabase client, which sends
  // a body and carries the customer's token; a GET is not a shape anything here
  // answers, so it is refused rather than quietly supported.
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });
  let body: unknown = null;
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "invalid_body" });
  }
  const point = pointFrom(body);
  if (!point) return reply(400, { error: "invalid_point" });

  const result = await geocode(point, cfg);
  if (!result.ok) {
    // Which of the two failed is the difference between our configuration and
    // the worker, so it goes in the body instead of a log nobody reads.
    return reply(result.status, { error: result.error, worker: result.workerStatus ?? null });
  }
  return reply(200, result.place);
}

/** The function: one point in, four fields out, or the reason there are none. */
export function handle(req: Request): Promise<Response> {
  return handleWith(req, {
    url: Deno.env.get(WORKER_URL_ENV) ?? "",
    key: Deno.env.get(WORKER_KEY_ENV) ?? "",
    timeout: WORKER_TIMEOUT_MS,
    fetch,
  });
}
