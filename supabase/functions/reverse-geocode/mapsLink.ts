// maps-link: a pasted Google Maps link in, the pin it carries out.
//
// Why this lives on the server at all: a maps.app.goo.gl link is a redirect and
// Google sends no CORS header, so the dashboard's own page cannot see where it
// points. This function follows the redirect and reads the final address. It
// never fetches the page behind the link, so there is no HTML to parse, no
// scraping to keep up with, and no way for a stray number in a page to become a
// shop's location.
//
// It is served from this function rather than a new one because the function is
// the door the dashboards already have and the workflow that deploys it already
// exists; the route is /functions/v1/reverse-geocode/maps-link. It is not an
// open proxy: the first host must be one of GOOGLE_HOSTS, no other host is ever
// requested, and only POST is answered.
//
// What a link can carry, in the order it is read - the order the maps app itself
// writes them in:
//   1. !3d<lat>!4d<lng>   the pin inside a place or directions link
//   2. /maps/@<lat>,<lng> a dropped pin, and only when the path is exactly that:
//                         the @ in a /place/ or /search/ address is wherever the
//                         camera was, which for a link shared from a machine
//                         with no location is a default viewport in Oregon
//   3. ?q=, ll=, center=, destination=, daddr=, saddr=, sll=  a pair, never a name
//   4. a plus code, decoded offline. A code names a grid cell, so the answer is
//      marked approximate and the screen says so.
// Anything else - a search, a list, a place name with an id - is refused. A pin
// guessed from a name is a rider knocking on the wrong door.

export interface Point {
  lat: number;
  lon: number;
}

export interface LinkAnswer {
  lat: number;
  lon: number;
  /** True for a decoded plus code: the block, not the door. */
  approximate: boolean;
}

export type LinkRefusal = "no_pin" | "needs_reference" | "not_a_maps_link" | "unreachable";

const GOOGLE_HOSTS = new Set([
  "maps.app.goo.gl",
  "goo.gl",
  "maps.google.com",
  "www.google.com",
  "google.com",
  "maps.google.co.uk",
  "www.google.co.uk",
]);

const MAX_HOPS = 5;
const HOP_TIMEOUT_MS = 4000;
/** A desktop browser, because a bare client is what Google answers with a stub. */
const USER_AGENT =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36";

const ALPHABET = "23456789CFGHJMPQRVWX";
const SEPARATOR = "+";
const PAIR = 20;
const DEGREES_TO_KM = 111.32;

const DATA_PIN = /!3d(-?\d{1,3}(?:\.\d+)?)!4d(-?\d{1,3}(?:\.\d+)?)/;
const AT_PIN = /^\/maps\/@(-?\d{1,3}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)/;
const PAIR_TEXT = /(-?\d{1,3}(?:\.\d+)?)\s*[, ]\s*(-?\d{1,3}(?:\.\d+)?)/;
const PLUS_CODE = /\b([23456789CFGHJMPQRVWX]{2,8}\+[23456789CFGHJMPQRVWX]{2,3})\b/i;
const POINT_PARAMS = ["q", "ll", "center", "destination", "daddr", "saddr", "sll", "query"];

function usable(lat: number, lon: number): Point | null {
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (Math.abs(lat) > 90 || Math.abs(lon) > 180) return null;
  // (0, 0) is what a device reports before it has a fix, never a shop.
  if (lat === 0 && lon === 0) return null;
  return { lat, lon };
}

/** The long code of a point, so a short code can borrow its head. */
export function encodePoint(point: Point, digits = 11): string {
  let lat = Math.min(90, Math.max(-90, point.lat)) + 90;
  let lon = (((point.lon + 180) % 360) + 360) % 360;
  let latRes = 400;
  let lonRes = 400;
  let out = "";
  for (let i = 0; i < digits; i += 1) {
    if (i % 2 === 0) {
      latRes /= PAIR;
      const d = Math.floor(lat / latRes);
      out += ALPHABET[d];
      lat -= d * latRes;
    } else {
      lonRes /= PAIR;
      const d = Math.floor(lon / lonRes);
      out += ALPHABET[d];
      lon -= d * lonRes;
    }
  }
  return out;
}

export function distanceKm(a: Point, b: Point): number {
  const dLat = (a.lat - b.lat) * DEGREES_TO_KM;
  const dLon = (a.lon - b.lon) * DEGREES_TO_KM * Math.cos((a.lat * Math.PI) / 180);
  return Math.sqrt(dLat * dLat + dLon * dLon);
}

/**
 * The point a plus code names. A short code (four digits before the plus) means
 * nothing without a reference: the reference decides which town it lands in, and
 * nothing in the code can second-guess that, which is why the screen calls the
 * answer approximate and keeps the numbers there to correct it.
 */
export function decodePlusCode(raw: string, near: Point | null): Point | null {
  const code = raw.trim().toUpperCase();
  const plus = code.indexOf(SEPARATOR);
  if (plus < 2) return null;
  const head = code.slice(0, plus);
  const tail = code.slice(plus + 1);
  if (![...head, ...tail].every((ch) => ALPHABET.includes(ch))) return null;
  if (tail.length < 2 || tail.length > 3) return null;

  const short = head.length + tail.length < 10;
  if (short && !near) return null;
  const digits = short
    ? encodePoint(near as Point, 11).slice(0, 8 - head.length) + head + tail
    : head + tail;

  let lat = -90;
  let lon = -180;
  let latRes = 400;
  let lonRes = 400;
  for (let i = 0; i < digits.length; i += 1) {
    const value = ALPHABET.indexOf(digits[i]);
    if (i % 2 === 0) {
      latRes /= PAIR;
      lat += value * latRes;
    } else {
      lonRes /= PAIR;
      lon += value * lonRes;
    }
  }
  const point = { lat: lat + latRes / 2, lon: lon + lonRes / 2 };
  return usable(point.lat, point.lon);
}

/** The pin a resolved Google Maps URL carries, or the reason it carries none. */
export function pointFromMapsUrl(
  raw: string,
  near: Point | null,
): { point: Point; approximate: boolean } | LinkRefusal {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return "no_pin";
  }

  const dataPin = DATA_PIN.exec(url.pathname + url.search + url.hash);
  if (dataPin) {
    const point = usable(Number(dataPin[1]), Number(dataPin[2]));
    if (point) return { point, approximate: false };
  }
  const atPin = AT_PIN.exec(url.pathname);
  if (atPin) {
    const point = usable(Number(atPin[1]), Number(atPin[2]));
    if (point) return { point, approximate: false };
  }
  for (const name of POINT_PARAMS) {
    const value = url.searchParams.get(name);
    if (!value) continue;
    const match = PAIR_TEXT.exec(value);
    if (!match) continue;
    const point = usable(Number(match[1]), Number(match[2]));
    if (point) return { point, approximate: false };
  }

  const plus = PLUS_CODE.exec(decodeURIComponent(url.pathname));
  if (plus) {
    const point = decodePlusCode(plus[1], near);
    if (point) return { point, approximate: true };
    // the code is there but cannot be placed: a short code with nothing to pair
    // it with. A refusal, not a reason to look for a name instead.
    return "needs_reference";
  }

  return "no_pin";
}

function hostAllowed(value: string): boolean {
  try {
    return GOOGLE_HOSTS.has(new URL(value).hostname.toLowerCase());
  } catch {
    return false;
  }
}

/** Follow the redirects and come back with the address the link points at. */
export async function expand(start: string, doFetch: typeof fetch = fetch): Promise<string | null> {
  let current = start;
  for (let hop = 0; hop < MAX_HOPS; hop += 1) {
    if (!hostAllowed(current)) return null;
    let response: Response;
    try {
      response = await doFetch(current, {
        method: "GET",
        redirect: "manual",
        headers: {
          "user-agent": USER_AGENT,
          accept: "text/html",
          "accept-language": "en-US,en;q=0.9",
        },
        signal: AbortSignal.timeout(HOP_TIMEOUT_MS),
      });
    } catch {
      return null;
    }
    const location = response.headers.get("location");
    // the body of a redirect is never read: this function does not download pages
    if (response.status >= 300 && response.status < 400 && location) {
      current = new URL(location, current).toString();
      continue;
    }
    return current;
  }
  return current;
}

/** Resolve one link, with the reference a short plus code is paired with. */
export async function resolveLink(
  link: string,
  near: Point | null,
  doFetch: typeof fetch = fetch,
): Promise<LinkAnswer | LinkRefusal> {
  let start: URL;
  try {
    start = new URL(link);
  } catch {
    return "not_a_maps_link";
  }
  if (start.protocol !== "https:" && start.protocol !== "http:") return "not_a_maps_link";
  if (!hostAllowed(start.toString())) return "not_a_maps_link";

  // A long link already says where it points; following it would only cost a
  // request.
  const direct = pointFromMapsUrl(start.toString(), near);
  if (typeof direct === "object") return { ...direct.point, approximate: direct.approximate };

  const expanded = await expand(start.toString(), doFetch);
  if (!expanded) return "unreachable";
  if (!hostAllowed(expanded)) return "not_a_maps_link";
  const result = pointFromMapsUrl(expanded, near);
  if (typeof result === "object") return { ...result.point, approximate: result.approximate };
  return result;
}

// ---- the HTTP door -------------------------------------------------------

/**
 * The two dashboards, and their preview deployments, and nothing else.
 *
 * A preview deployment is a subdomain of the project's own pages.dev address
 * (admin-some-branch.marketak-dashboard.pages.dev), which is where a pull
 * request's build lands; without it the feature could not be tried before it
 * merges. Any other site gets no CORS header at all.
 */
const DASHBOARD_ORIGINS = [
  "https://marketak-dashboard.pages.dev",
  "https://marketak-dashboard-prod.pages.dev",
];
const DASHBOARD_PREVIEWS = /^https:\/\/[a-z0-9-]+\.marketak-dashboard(-prod)?\.pages\.dev$/;

export function originAllowed(origin: string | null): boolean {
  if (!origin) return false;
  return DASHBOARD_ORIGINS.includes(origin) || DASHBOARD_PREVIEWS.test(origin);
}

function jsonResponse(status: number, body: unknown, origin: string | null): Response {
  const headers: Record<string, string> = {
    "Content-Type": "application/json; charset=utf-8",
    // a link's pin does not change; the browser may keep it for a day
    "Cache-Control": "private, max-age=86400",
    Vary: "Origin",
  };
  if (originAllowed(origin)) {
    headers["Access-Control-Allow-Origin"] = origin as string;
    headers["Access-Control-Allow-Methods"] = "POST, OPTIONS";
    headers["Access-Control-Allow-Headers"] = "authorization, apikey, content-type";
    headers["Access-Control-Max-Age"] = "86400";
  }
  // a 204 must carry no body: building one with a body is what made the
  // browser's preflight answer 500 and the dashboard's call fail before it left
  return new Response(body === null ? null : JSON.stringify(body), { status, headers });
}

function nearFrom(body: Record<string, unknown>): Point | null {
  const raw = body.near;
  if (typeof raw === "string") {
    const [lat, lon] = raw.split(",").map(Number);
    return usable(lat, lon);
  }
  if (raw && typeof raw === "object") {
    const pair = raw as { lat?: unknown; lon?: unknown };
    return usable(Number(pair.lat), Number(pair.lon));
  }
  return null;
}

/** POST { link, near? } in, a pair or a refusal out. */
export async function handleMapsLink(
  req: Request,
  doFetch: typeof fetch = fetch,
): Promise<Response> {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") return jsonResponse(204, null, origin);
  if (req.method !== "POST") return jsonResponse(405, { error: "method_not_allowed" }, origin);

  let body: unknown = null;
  try {
    body = await req.json();
  } catch {
    return jsonResponse(400, { error: "invalid_body" }, origin);
  }
  const record = (body ?? {}) as Record<string, unknown>;
  const link = typeof record.link === "string" ? record.link.trim() : "";
  if (!link) return jsonResponse(400, { error: "invalid_body" }, origin);

  const answer = await resolveLink(link, nearFrom(record), doFetch);
  if (typeof answer === "string") return jsonResponse(422, { error: answer }, origin);
  return jsonResponse(200, answer, origin);
}
