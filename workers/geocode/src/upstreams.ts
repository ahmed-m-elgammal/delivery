// The providers behind the one endpoint, and how each answer is judged.
//
// Adding a provider is one entry in ORDER, one branch in buildUpstream, one
// parser in place.ts and one cap in CAPS_JSON. Nothing else in the Worker
// knows how many there are.

import type { Place } from "./place.ts";
import { isEmpty, placeFrom, placeFromGeoapify, placeFromPhoton } from "./place.ts";

export type UpstreamId = "nominatim" | "geoapify" | "photon";

/**
 * Preference order, and why it is this order.
 *
 * nominatim first: it is the reference OpenStreetMap geocoder, and our map
 * tiles are OpenStreetMap, so the street it names is the street the pin sits
 * on. geoapify second: an independent index with a published daily quota and
 * no card, so it can name a street OSM does not. photon third: a courtesy
 * service with no published quota, kept as the last resort rather than the
 * first thing we lean on.
 */
export const ORDER: UpstreamId[] = ["nominatim", "geoapify", "photon"];

export interface Caps {
  daily: number;
  monthly: number;
  rps: number;
}
export type CapsByUpstream = Record<string, Caps>;

/**
 * Caps we hold ourselves to, not the provider's published limit.
 *
 * The published numbers and where each was read are in DESIGN.md; every cap
 * here is that number minus headroom, so a retry, a probe or a clock skew
 * cannot put us over.
 */
export const DEFAULT_CAPS: CapsByUpstream = {
  // policy is an absolute maximum of 1 request per second, no published daily
  // number; 2,000 a day is a volume we can defend as "not heavy use"
  nominatim: { daily: 2000, monthly: 60000, rps: 1 },
  // free plan is 3,000 credits a day, 1 credit per reverse geocode, 5 rps
  geoapify: { daily: 2400, monthly: 72000, rps: 5 },
  // no published quota; this is our own courtesy ceiling
  photon: { daily: 1000, monthly: 30000, rps: 1 },
};

export function parseCaps(json: string | undefined): CapsByUpstream {
  if (!json) return DEFAULT_CAPS;
  try {
    const parsed = JSON.parse(json) as CapsByUpstream;
    if (!parsed || typeof parsed !== "object") return DEFAULT_CAPS;
    const out: CapsByUpstream = {};
    for (const id of ORDER) {
      const c = parsed[id] ?? DEFAULT_CAPS[id];
      out[id] = {
        daily: Number(c.daily) || 0,
        monthly: Number(c.monthly) || 0,
        rps: Number(c.rps) || 1,
      };
    }
    return out;
  } catch {
    return DEFAULT_CAPS;
  }
}

export interface Ctx {
  nominatimUrl: string;
  geoapifyUrl: string;
  photonUrl: string;
  userAgent: string;
  geoapifyKey?: string;
}

export interface Built {
  url: URL;
  headers: Record<string, string>;
}

/** True when we hold what this upstream needs to be asked at all. */
export function isConfigured(id: UpstreamId, ctx: Ctx): boolean {
  if (id === "geoapify") return typeof ctx.geoapifyKey === "string" && ctx.geoapifyKey !== "";
  if (id === "nominatim") return Boolean(ctx.nominatimUrl);
  if (id === "photon") return Boolean(ctx.photonUrl);
  return false;
}

/**
 * The language the street name is asked for: Arabic, always.
 *
 * The same point answers "شارع الساحه" to accept-language=ar and "Al Saha
 * Street" to en, and the line that gets stored is the one the rider reads at
 * the door. The app's own language decides what the customer reads on screen,
 * not what a rider has to match against a building, so it is not consulted
 * here. The `lang` query parameter the function still sends is accepted and
 * ignored: one answer per point is also one cache entry per point.
 */
export const ANSWER_LANGUAGE = "ar";

/** The request for one upstream, or null when it is not configured. */
export function buildUpstream(
  id: UpstreamId,
  ctx: Ctx,
  point: { lat: number; lon: number },
): Built | null {
  if (!isConfigured(id, ctx)) return null;

  if (id === "nominatim") {
    const url = new URL(ctx.nominatimUrl);
    url.searchParams.set("format", "jsonv2");
    url.searchParams.set("lat", String(point.lat));
    url.searchParams.set("lon", String(point.lon));
    url.searchParams.set("zoom", "18");
    url.searchParams.set("accept-language", ANSWER_LANGUAGE);
    // Nominatim's policy requires a real identifying agent with a contact.
    return { url, headers: { "User-Agent": ctx.userAgent, Accept: "application/json" } };
  }

  if (id === "geoapify") {
    const url = new URL(ctx.geoapifyUrl);
    url.searchParams.set("lat", String(point.lat));
    url.searchParams.set("lon", String(point.lon));
    url.searchParams.set("lang", ANSWER_LANGUAGE);
    url.searchParams.set("format", "geojson");
    url.searchParams.set("apiKey", ctx.geoapifyKey ?? "");
    return { url, headers: { Accept: "application/json" } };
  }

  const url = new URL(ctx.photonUrl);
  url.searchParams.set("lat", String(point.lat));
  url.searchParams.set("lon", String(point.lon));
  url.searchParams.set("limit", "1");
  url.searchParams.set("lang", ANSWER_LANGUAGE);
  return { url, headers: { Accept: "application/json" } };
}

export type Verdict =
  | { kind: "ok"; place: Place }
  | { kind: "empty" }
  | { kind: "blocked"; status: number }
  | { kind: "limited"; status: number }
  | { kind: "error"; status: number | string };

/**
 * What an upstream's answer means.
 *
 * The one that matters most: Nominatim answers 404 "Unable to geocode" for a
 * point with nothing near it. That is not a fault, it is the normal answer in
 * the desert, and treating it as one is why the single-provider worker turned
 * a quiet nothing into a 502.
 */
export function classify(id: UpstreamId, status: number | string, body: unknown): Verdict {
  if (typeof status === "string") return { kind: "error", status };
  if (status === 401 || status === 403 || status === 451) return { kind: "blocked", status };
  if (status === 429) return { kind: "limited", status };
  if (status === 404) {
    // Only Nominatim means "nothing near this point" by 404. For Geoapify and
    // Photon a 404 is a wrong path or a dead host: caching that as an empty
    // answer would store nothing for a week, never charge the budget, never
    // cool the upstream off, and let /health call it healthy.
    return id === "nominatim" ? { kind: "empty" } : { kind: "error", status };
  }
  if (status !== 200) return { kind: "error", status };

  const place =
    id === "nominatim" ? placeFrom(body) : id === "geoapify" ? placeFromGeoapify(body) : placeFromPhoton(body);
  return isEmpty(place) ? { kind: "empty" } : { kind: "ok", place };
}

/** How long an upstream is left alone after a bad answer. */
export function coolOffMs(kind: "blocked" | "limited" | "error"): number {
  if (kind === "blocked") return 6 * 60 * 60 * 1000;
  if (kind === "limited") return 60 * 60 * 1000;
  return 15 * 60 * 1000;
}
