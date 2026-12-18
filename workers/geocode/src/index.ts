// Reverse geocode: a point in, the street at it out.
//
// One endpoint in front of several providers. Why it exists on Cloudflare
// rather than in the Supabase function: Nominatim and Photon are both behind
// Cloudflare, and both answer 403 to Supabase's function egress while
// api.github.com, httpbin.org and google.com answer normally from the same
// runtime. Cloudflare does not refuse its own network.
//
// It is deliberately not a proxy. The only inputs are lat and lon; there is no
// URL parameter, no header passthrough and no other host is reachable from
// here. The function sends no language at all - it is not a parameter here -
// and the street name is always asked for in Arabic (see ANSWER_LANGUAGE in
// upstreams.ts), because the line stored on an address is the one the rider
// reads at the door.
//
// Three things sit between the app and a provider:
//   1. the edge cache, keyed on a ~10 m grid, so a street costs one lookup
//   2. the budget, a Durable Object that charges an upstream before it is
//      called and refuses when the day or the month is spent
//   3. the rotation, which skips an upstream that is cooling off and asks the
//      next one instead
// When all three come up empty the app gets the same quiet nothing it gets for
// a desert point, not an error it has to explain to a customer.

import type { Place } from "./place.ts";
import { EMPTY, gridOf, pointFrom } from "./place.ts";
import type { UpstreamId, Verdict } from "./upstreams.ts";
import { ORDER, buildUpstream, classify, isConfigured } from "./upstreams.ts";
import { Budget } from "./budget.ts";

export { Budget };
export { pointFrom, placeFrom, placeFromPhoton, placeFromGeoapify } from "./place.ts";

export interface Env {
  NOMINATIM_URL: string;
  GEOAPIFY_URL: string;
  PHOTON_URL: string;
  USER_AGENT: string;
  ALLOWED_ORIGIN: string;
  GEOAPIFY_KEY?: string;
  SHARED_SECRET?: string;
  CAPS_JSON?: string;
  BUDGET: DurableObjectNamespace;
}

/** Two providers per request. More than that is latency the form does not have. */
const MAX_ATTEMPTS = 2;

/**
 * How long one upstream gets, and the first rung of one ladder.
 *
 * The rungs used to disagree: an upstream got 4000 ms here, two of them could
 * be asked, and the function waited 4000 ms for this worker while the app
 * waited 4000 ms for the function - so a two-upstream miss was cut off twice
 * before the worker could finish, and the customer waited four seconds for an
 * answer that was never going to arrive. Now: 1800 ms x 2 attempts = 3.6 s
 * here, 4.5 s in the function (WORKER_TIMEOUT_MS in geocode.ts), 5 s in the
 * app (AppDuration.geocodeWait). Each rung is longer than the one below it, so
 * a slow answer fails here, where it can be logged, rather than on the phone.
 *
 * Nominatim answers well inside 1800 ms at the 1 rps its policy allows; a
 * cold upstream that cannot is a request the form does not need to wait for.
 */
const UPSTREAM_TIMEOUT_MS = 1800;

/** A named answer does not change today; an empty one does not change this week. */
const TTL_NAMED = 86400;
const TTL_EMPTY = 7 * 86400;

function cors(env: Env): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": env.ALLOWED_ORIGIN || "*",
    "Access-Control-Allow-Methods": "GET, OPTIONS",
    "Access-Control-Allow-Headers": "content-type, authorization, x-geocode-key",
  };
}

function reply(status: number, body: unknown, env: Env, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...cors(env),
      ...extra,
    },
  });
}

/**
 * One line per degraded answer, so a fault leaves a trace.
 *
 * Deliberately carries no coordinate and no language: the outcome and which
 * upstream answered are enough to tell an outage from a desert point, and a
 * grid cell in a log is a location record per request that nobody needs.
 */
function log(fields: Record<string, unknown>): void {
  console.log(JSON.stringify(fields));
}

function ctxOf(env: Env) {
  return {
    nominatimUrl: env.NOMINATIM_URL,
    geoapifyUrl: env.GEOAPIFY_URL,
    photonUrl: env.PHOTON_URL,
    userAgent: env.USER_AGENT,
    geoapifyKey: env.GEOAPIFY_KEY,
  };
}

function budgetStub(env: Env): DurableObjectStub {
  return env.BUDGET.get(env.BUDGET.idFromName("budget"));
}

async function callBudget(env: Env, path: string, body?: unknown): Promise<Record<string, unknown>> {
  const response = await budgetStub(env).fetch(`https://budget${path}`, {
    method: body === undefined ? "GET" : "POST",
    body: body === undefined ? undefined : JSON.stringify(body),
    headers: { "Content-Type": "application/json" },
  });
  return (await response.json()) as Record<string, unknown>;
}

/** One upstream, one answer, or the reason there is none. */
async function ask(
  id: UpstreamId,
  env: Env,
  point: { lat: number; lon: number },
): Promise<Verdict> {
  const built = buildUpstream(id, ctxOf(env), point);
  if (!built) return { kind: "error", status: "not_configured" };
  let status: number | string;
  let body: unknown = null;
  try {
    const response = await fetch(built.url, {
      headers: built.headers,
      signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
    });
    status = response.status;
    if (response.ok) body = await response.json().catch(() => null);
  } catch (e) {
    status = (e as Error).message.slice(0, 80);
  }
  return classify(id, status, body);
}

function verdictKind(v: Verdict): "blocked" | "limited" | "error" | null {
  if (v.kind === "blocked" || v.kind === "limited" || v.kind === "error") return v.kind;
  return null;
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors(env) });
    }
    if (request.method !== "GET") return reply(405, { error: "method_not_allowed" }, env);

    const secret = env.SHARED_SECRET ?? "";
    const given = request.headers.get("x-geocode-key") ?? url.searchParams.get("key") ?? "";

    // What the budget has spent, and - with ?probe=1 - whether each upstream
    // answers at all from this network. The probe costs quota, so it is behind
    // the secret and never on the path a customer waits on.
    if (url.pathname === "/health") {
      if (secret === "" || given !== secret) return reply(403, { error: "forbidden" }, env);
      const snapshot = await callBudget(env, "/");
      if (url.searchParams.get("probe") !== "1") return reply(200, snapshot, env);

      const point = { lat: 31.1316, lon: 33.7984 };
      const probes: Record<string, unknown> = {};
      for (const id of ORDER) {
        if (!isConfigured(id, ctxOf(env))) {
          probes[id] = { configured: false };
          continue;
        }
        const verdict = await ask(id, env, point);
        probes[id] = { kind: verdict.kind, ...(verdict.kind === "ok" ? { place: verdict.place } : {}) };
      }
      return reply(200, { ...snapshot, probes }, env);
    }

    if (secret !== "" && given !== secret) return reply(401, { error: "unauthorized" }, env);

    const point = pointFrom(url);
    if (!point) return reply(400, { error: "invalid_point" }, env);

    const grid = gridOf(point);
    const cache = caches.default;
    // v3: the answer no longer depends on the requested language, so a point
    // has one entry instead of one per language. The version in the key is what
    // keeps the v2 entries (half of them English) from being served.
    const cacheKey = new Request(`https://geocode.cache/v3/${grid}`, { method: "GET" });
    const hit = await cache.match(cacheKey);
    if (hit) {
      const cached = (await hit.json()) as Place;
      return reply(200, cached, env, {
        "Cache-Control": `public, max-age=${TTL_NAMED}`,
        "x-geocode-cache": "hit",
        "x-geocode-upstream": hit.headers.get("x-geocode-upstream") ?? "none",
        "x-geocode-budget": "ok",
      });
    }

    let said: { id: UpstreamId; place: Place } | null = null;
    // An upstream can name the city and not the street. That is not the answer
    // the form needs - the street line is what gets filled, and a city in it is
    // an address nobody chose - so it is kept as the fallback while the next
    // upstream is asked for a street.
    let cityOnly: { id: UpstreamId; place: Place } | null = null;
    let emptyFrom: UpstreamId | null = null;
    let budgetState = "ok";
    let attempts = 0;

    for (let i = 0; i < MAX_ATTEMPTS; i++) {
      let decision: Record<string, unknown>;
      try {
        decision = await callBudget(env, "/reserve", {});
      } catch {
        // The budget is the thing that keeps us under the limits. If it cannot
        // be read we do not spend: an unreadable cap is not a cap.
        budgetState = "unavailable";
        break;
      }
      if (decision.allowed !== true) {
        budgetState = typeof decision.reason === "string" ? decision.reason : "budget_spent";
        break;
      }

      const id = decision.upstream as UpstreamId;
      attempts += 1;
      const verdict = await ask(id, env, point);

      if (verdict.kind === "ok") {
        if (verdict.place.road) {
          said = { id, place: verdict.place };
          break;
        }
        cityOnly = cityOnly ?? { id, place: verdict.place };
        continue;
      }
      if (verdict.kind === "empty") {
        emptyFrom = emptyFrom ?? id;
        continue;
      }
      const kind = verdictKind(verdict);
      if (kind) {
        try {
          await callBudget(env, "/report", { upstream: id, kind });
        } catch {
          // a report that does not land only costs us a retry next time
        }
      }
    }

    const chosen = said ?? cityOnly;
    if (chosen) {
      ctx.waitUntil(
        cache.put(
          cacheKey,
          new Response(JSON.stringify(chosen.place), {
            headers: {
              "Content-Type": "application/json",
              "Cache-Control": `public, max-age=${TTL_NAMED}`,
              "x-geocode-upstream": chosen.id,
            },
          }),
        ),
      );
      if (!chosen.place.road) {
        // Nothing named a street at this point. That is the normal answer in a
        // town whose streets are mostly unnamed in OpenStreetMap, and the app
        // treats it as "nothing to fill" - but an operator has to be able to
        // tell it apart from an outage, so it is logged.
        log({ event: "geocode", outcome: "city_only", upstream: chosen.id, attempts });
      }
      return reply(200, chosen.place, env, {
        "Cache-Control": `public, max-age=${TTL_NAMED}`,
        "x-geocode-cache": "miss",
        "x-geocode-upstream": chosen.id,
        "x-geocode-budget": "ok",
        "x-geocode-attempts": String(attempts),
      });
    }

    if (emptyFrom) {
      log({ event: "geocode", outcome: "empty", upstream: emptyFrom, attempts });
      // A provider answered "nothing named here". That is a real answer and it
      // does not change this week, so it is cached like any other.
      ctx.waitUntil(
        cache.put(
          cacheKey,
          new Response(JSON.stringify(EMPTY), {
            headers: {
              "Content-Type": "application/json",
              "Cache-Control": `public, max-age=${TTL_EMPTY}`,
              "x-geocode-upstream": emptyFrom,
            },
          }),
        ),
      );
      return reply(200, EMPTY, env, {
        "Cache-Control": `public, max-age=${TTL_EMPTY}`,
        "x-geocode-cache": "miss",
        "x-geocode-upstream": emptyFrom,
        "x-geocode-budget": "ok",
        "x-geocode-attempts": String(attempts),
      });
    }

    // Nothing answered. The app sees what it sees for a desert point - four
    // nulls - so the form quietly asks the customer to type instead of showing
    // a failure. The headers are the operator's truth, and it is not cached.
    //
    // Logged, because "no upstream answered" and "an upstream said nothing is
    // here" are the same 200-with-nulls to the app, and only one of them is a
    // fault. Without this line an outage and a desert point look identical.
    log({ event: "geocode", outcome: "unavailable", budget: budgetState, attempts });
    return reply(200, EMPTY, env, {
      "Cache-Control": "no-store",
      "x-geocode-cache": "miss",
      "x-geocode-upstream": "none",
      "x-geocode-budget": budgetState,
      "x-geocode-attempts": String(attempts),
    });
  },
};
