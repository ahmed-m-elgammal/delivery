// Resolve a pasted Google Maps link to the pin it carries.
//
// Why this is a worker at all: a short maps.app.goo.gl link is a redirect, and
// the browser cannot follow it from the dashboard's own page because Google
// sends no CORS header, so the page never sees the address the link points at.
// One hop from the edge fixes that, and the hop is all it does: follow up to
// MAX_HOPS redirects and read the final URL. The page is never fetched, so
// there is no HTML to parse and nothing to keep up with.
//
// It is not an open proxy. The first host must be one of ALLOWED_HOSTS, no
// other host is ever requested, only GET and HEAD are answered, and the reply
// is one of three things: a point, "no pin in this link", or "this code needs a
// reference". A link that points somewhere else entirely is refused before any
// request leaves the worker.
//
// Cost: Workers free plan, 100,000 requests a day, and one request per pasted
// link. Nothing here is billed.
import { pointFromMapsUrl, type LinkFailure, type LinkPoint } from './link.ts';
import type { Point } from './plusCode.ts';

export interface Env {
  ALLOWED_ORIGIN?: string;
  SHARED_SECRET?: string;
}

const ALLOWED_HOSTS = new Set([
  'maps.app.goo.gl',
  'goo.gl',
  'maps.google.com',
  'www.google.com',
  'google.com',
  'maps.google.co.uk',
  'www.google.co.uk',
]);

const MAX_HOPS = 5;
const HOP_TIMEOUT_MS = 4000;
/** A browser user agent, because a bare client is what Google answers with a stub. */
const USER_AGENT =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36';

type Resolved =
  | { ok: true; point: Point; source: LinkPoint['source']; approximate: boolean; url: string }
  | { ok: false; reason: LinkFailure | 'not_a_maps_link' | 'unreachable'; url: string | null };

function allowed(value: string): boolean {
  try {
    return ALLOWED_HOSTS.has(new URL(value).hostname.toLowerCase());
  } catch {
    return false;
  }
}

/** Follow the redirects and come back with the address the link points at. */
async function expand(start: string): Promise<string | null> {
  let current = start;
  for (let hop = 0; hop < MAX_HOPS; hop += 1) {
    if (!allowed(current)) return null;
    let response: Response;
    try {
      response = await fetch(current, {
        method: 'GET',
        redirect: 'manual',
        headers: { 'user-agent': USER_AGENT, accept: 'text/html', 'accept-language': 'en-US,en;q=0.9' },
        signal: AbortSignal.timeout(HOP_TIMEOUT_MS),
      });
    } catch {
      return null;
    }
    const location = response.headers.get('location');
    // the body of a redirect is never read: this worker does not download pages
    if (response.status >= 300 && response.status < 400 && location) {
      current = new URL(location, current).toString();
      continue;
    }
    return current;
  }
  return current;
}

export async function resolveLink(link: string, near: Point | null): Promise<Resolved> {
  let start: URL;
  try {
    start = new URL(link);
  } catch {
    return { ok: false, reason: 'not_a_maps_link', url: null };
  }
  if (start.protocol !== 'https:' && start.protocol !== 'http:') {
    return { ok: false, reason: 'not_a_maps_link', url: null };
  }
  if (!allowed(start.toString())) return { ok: false, reason: 'not_a_maps_link', url: null };

  // A long link already says where it points, and following it would only cost
  // a request: read it as it is.
  const direct = pointFromMapsUrl(start.toString(), near);
  if (typeof direct === 'object') {
    return { ok: true, point: direct.point, source: direct.source, approximate: direct.approximate, url: start.toString() };
  }

  const expanded = await expand(start.toString());
  if (!expanded) return { ok: false, reason: 'unreachable', url: null };
  if (!allowed(expanded)) return { ok: false, reason: 'not_a_maps_link', url: expanded };
  const result = pointFromMapsUrl(expanded, near);
  if (typeof result === 'object') {
    return { ok: true, point: result.point, source: result.source, approximate: result.approximate, url: expanded };
  }
  return { ok: false, reason: result, url: expanded };
}

function cors(env: Env): Record<string, string> {
  return {
    'access-control-allow-origin': env.ALLOWED_ORIGIN || '*',
    'access-control-allow-methods': 'GET, OPTIONS',
    'access-control-allow-headers': 'content-type, x-maps-link-key',
  };
}

function json(body: unknown, status: number, env: Env): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', ...cors(env) },
  });
}

/** "31.1316,33.7984", the reference a short plus code is paired with. */
function nearFrom(params: URLSearchParams): Point | null {
  const raw = params.get('near');
  if (!raw) return null;
  const [lat, lon] = raw.split(',').map(Number);
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
  if (Math.abs(lat) > 90 || Math.abs(lon) > 180) return null;
  return { lat, lon };
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors(env) });
    if (request.method !== 'GET') return json({ error: 'method' }, 405, env);
    if (url.pathname === '/health') return json({ ok: true }, 200, env);
    if (url.pathname !== '/resolve') return json({ error: 'not_found' }, 404, env);

    if (env.SHARED_SECRET && request.headers.get('x-maps-link-key') !== env.SHARED_SECRET) {
      return json({ error: 'not_allowed' }, 403, env);
    }

    const link = url.searchParams.get('url');
    if (!link) return json({ error: 'not_a_maps_link' }, 400, env);
    const result = await resolveLink(link, nearFrom(url.searchParams));
    if (!result.ok) return json({ error: result.reason }, 422, env);
    return json(
      {
        lat: result.point.lat,
        lon: result.point.lon,
        source: result.source,
        approximate: result.approximate,
        url: result.url,
      },
      200,
      env,
    );
  },
};
