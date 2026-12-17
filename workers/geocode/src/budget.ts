// The hard budget: one ledger, in one Durable Object, read before every
// upstream call and never after it.
//
// Why a Durable Object and not Workers KV: KV allows 1,000 writes a day on the
// free plan, and a counter that is incremented per upstream call would cross
// that on the first busy morning. A Durable Object is single-threaded, so the
// check and the increment cannot race, and a hard cap that can be overshot
// under concurrency is not a hard cap.
//
// Why not the isolate: an isolate is per-colo and short-lived, so a counter
// kept there is neither shared nor durable, and the monthly number is the one
// that has to survive a deploy.

import type { CapsByUpstream, UpstreamId } from "./upstreams.ts";
import { ORDER, coolOffMs, isConfigured, parseCaps } from "./upstreams.ts";
import type { Ctx } from "./upstreams.ts";

export interface Spend {
  d: number;
  m: number;
}

export interface Ledger {
  /** UTC day the daily counters belong to, yyyy-mm-dd */
  day: string;
  /** UTC month the monthly counters belong to, yyyy-mm */
  month: string;
  spent: Record<string, Spend>;
  /** when each upstream was last asked, ms since epoch */
  last: Record<string, number>;
  /** until when each upstream is left alone, ms since epoch */
  down: Record<string, number>;
  /** why it was left alone, for /health */
  why: Record<string, string>;
}

const isoDay = (now: number): string => new Date(now).toISOString().slice(0, 10);
const isoMonth = (now: number): string => new Date(now).toISOString().slice(0, 7);

export function newLedger(now: number): Ledger {
  return { day: isoDay(now), month: isoMonth(now), spent: {}, last: {}, down: {}, why: {} };
}

/** A copy with the counters reset where the day or the month has turned. */
export function roll(ledger: Ledger, now: number): Ledger {
  const day = isoDay(now);
  const month = isoMonth(now);
  const spent: Record<string, Spend> = {};
  for (const [id, s] of Object.entries(ledger.spent)) {
    const keepMonth = ledger.month === month;
    const keepDay = ledger.day === day;
    spent[id] = { d: keepDay ? s.d : 0, m: keepMonth ? s.m : 0 };
  }
  return {
    day,
    month,
    spent,
    last: { ...ledger.last },
    down: { ...ledger.down },
    why: { ...ledger.why },
  };
}

export type Decision =
  | { allowed: true; upstream: UpstreamId; daily: number; monthly: number }
  | { allowed: false; reason: string; retryAfterMs?: number };

/**
 * Pick the first upstream that is configured, not cooling off, under both
 * budgets and past its own rate gap - then charge it, in the same breath.
 *
 * The returned ledger is what must be written back. Nothing else may decide
 * whether a call is affordable.
 */
export function reserve(
  ledger: Ledger,
  caps: CapsByUpstream,
  configured: Record<string, boolean>,
  now: number,
  order: UpstreamId[] = ORDER,
): { ledger: Ledger; decision: Decision } {
  const next: Ledger = { ...ledger, spent: { ...ledger.spent }, last: { ...ledger.last }, down: { ...ledger.down }, why: { ...ledger.why } };

  let anyConfigured = false;
  let anyUnderBudget = false;
  let soonest = Number.POSITIVE_INFINITY;

  for (const id of order) {
    if (!configured[id]) continue;
    anyConfigured = true;

    const cap = caps[id];
    if (!cap) continue;

    const s = next.spent[id] ?? { d: 0, m: 0 };
    const downUntil = next.down[id] ?? 0;
    const lastAt = next.last[id] ?? 0;
    const gap = Math.ceil(1000 / Math.max(1, cap.rps));

    if (s.d >= cap.daily || s.m >= cap.monthly) continue;
    anyUnderBudget = true;

    if (downUntil > now) {
      soonest = Math.min(soonest, downUntil);
      continue;
    }
    if (now - lastAt < gap) {
      soonest = Math.min(soonest, lastAt + gap);
      continue;
    }

    next.spent[id] = { d: s.d + 1, m: s.m + 1 };
    next.last[id] = now;
    return {
      ledger: next,
      decision: { allowed: true, upstream: id, daily: s.d + 1, monthly: s.m + 1 },
    };
  }

  if (!anyConfigured) return { ledger: next, decision: { allowed: false, reason: "no_upstream_configured" } };
  if (!anyUnderBudget) return { ledger: next, decision: { allowed: false, reason: "budget_spent" } };
  return {
    ledger: next,
    decision: {
      allowed: false,
      reason: "cooling_off",
      retryAfterMs: Number.isFinite(soonest) ? Math.max(0, soonest - now) : undefined,
    },
  };
}

/** Record that an upstream answered badly, so the next call skips it. */
export function markDown(
  ledger: Ledger,
  id: UpstreamId,
  kind: "blocked" | "limited" | "error",
  now: number,
): Ledger {
  const ms = coolOffMs(kind);
  return {
    ...ledger,
    down: { ...ledger.down, [id]: now + ms },
    why: { ...ledger.why, [id]: `${kind} at ${new Date(now).toISOString()}` },
  };
}

export interface BudgetEnv {
  CAPS_JSON?: string;
  NOMINATIM_URL: string;
  GEOAPIFY_URL: string;
  PHOTON_URL: string;
  GEOAPIFY_KEY?: string;
}

function ctxOf(env: BudgetEnv): Ctx {
  return {
    nominatimUrl: env.NOMINATIM_URL,
    geoapifyUrl: env.GEOAPIFY_URL,
    photonUrl: env.PHOTON_URL,
    userAgent: "",
    geoapifyKey: env.GEOAPIFY_KEY,
  };
}

const KEY = "ledger";

/**
 * One object, named "budget". Every reserve and every report goes through it,
 * which is what makes the cap hard rather than approximate.
 */
export class Budget {
  state: DurableObjectState;
  env: BudgetEnv;

  constructor(state: DurableObjectState, env: BudgetEnv) {
    this.state = state;
    this.env = env;
  }

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    const now = Date.now();
    const caps = parseCaps(this.env.CAPS_JSON);
    const stored = (await this.state.storage.get<Ledger>(KEY)) ?? newLedger(now);
    let ledger = roll(stored, now);

    if (url.pathname === "/reserve") {
      const ctx = ctxOf(this.env);
      const configured: Record<string, boolean> = {};
      for (const id of ORDER) configured[id] = isConfigured(id, ctx);
      const result = reserve(ledger, caps, configured, now);
      ledger = result.ledger;
      await this.state.storage.put(KEY, ledger);
      return Response.json({ ...result.decision, caps });
    }

    if (url.pathname === "/report") {
      const body = (await request.json().catch(() => ({}))) as {
        upstream?: UpstreamId;
        kind?: "blocked" | "limited" | "error";
      };
      if (body.upstream && body.kind) ledger = markDown(ledger, body.upstream, body.kind, now);
      await this.state.storage.put(KEY, ledger);
      return Response.json({ ok: true, down: ledger.down, why: ledger.why });
    }

    await this.state.storage.put(KEY, ledger);
    return Response.json({ ledger, caps });
  }
}
