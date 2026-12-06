// A vendor's Workers AI allowance, reserved before the model is called.
//
// The free allowance is 10,000 neurons a day for the whole account and one dense
// menu page costs about 360 of them, so a loop on one vendor's account can spend
// everyone's day. The gate is reserve-then-refine against the Postgres ledger in
// 0117_menu_ai_usage.sql, never check-then-spend: the reservation is one
// statement that takes the row lock, so two requests in the same second cannot
// both see room and both pass. A refusal therefore happens before anything is
// spent, and a refinement that never runs leaves the worst case standing.
//
// It runs on the vendor's own token, so the database decides whose row it is:
// the functions check the account against auth.uid() and there is no service key
// in this worker.

import { supabaseUrl } from './auth.ts';
import { DEFAULT_DAILY_NEURON_BUDGET, DEFAULT_OPERATION_CEILING, NEURONS } from './config.ts';
import type { Env } from './http.ts';

export type Usage = { input: number; output: number } | null;

export type Reservation =
  | { kind: 'reserved'; neurons: number; day: string }
  | { kind: 'refused'; used: number; ceiling: number }
  | { kind: 'unavailable'; status: number };

const numberOr = (value: string | undefined, fallback: number): number => {
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
};

/** The UTC day, because the allowance is a UTC day. */
export const utcDay = (): string => new Date().toISOString().slice(0, 10);

/** The token counts a reply carries, or null. Null is a missing count, not a
 * free call: the reservation stands rather than billing zero. */
export function countedUsage(value: unknown): Usage {
  if (typeof value !== 'object' || value === null) return null;
  const usage = value as Record<string, unknown>;
  if (typeof usage.input !== 'number' || typeof usage.output !== 'number') return null;
  if (!Number.isFinite(usage.input) || !Number.isFinite(usage.output)) return null;
  if (usage.input < 0 || usage.output < 0) return null;
  return { input: usage.input, output: usage.output };
}

/** What a call cost, from the provider's own token counts. Null when it reported
 * none: that is a missing count, not a free call, and the reservation stands. */
export function neuronsFor(usage: Usage): number | null {
  if (usage === null) return null;
  const cost = usage.input * NEURONS.input + usage.output * NEURONS.output;
  return Math.round(cost * 1000) / 1000;
}

async function rpc(env: Env, token: string, name: string, body: Record<string, unknown>): Promise<{ ok: boolean; status: number; data: unknown }> {
  const response = await fetch(`${supabaseUrl(env)}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: {
      apikey: env.SUPABASE_ANON_KEY.trim(),
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
    },
    body: JSON.stringify(body),
  }).catch(() => null);
  if (!response) return { ok: false, status: 0, data: null };
  const data = await response.json().catch(() => null);
  return { ok: response.ok, status: response.status, data };
}

/** Reserve the worst case for one operation. Anything but a clear yes is not a yes. */
export async function reserve(env: Env, token: string, accountId: string, worstCase: number): Promise<Reservation> {
  const day = utcDay();
  const ceiling = numberOr(env.DAILY_NEURON_BUDGET, DEFAULT_DAILY_NEURON_BUDGET);
  const perOperation = numberOr(env.OPERATION_NEURON_CEILING, DEFAULT_OPERATION_CEILING);
  const worst = Math.min(worstCase, perOperation);

  const answer = await rpc(env, token, 'menu_ai_reserve', {
    p_account: accountId,
    p_day: day,
    p_worst_neurons: worst,
    p_ceiling_neurons: ceiling,
  });
  if (!answer.ok) return { kind: 'unavailable', status: answer.status };

  // The function returns table (allowed, reserved): one row, both fields.
  const row = Array.isArray(answer.data) ? (answer.data[0] as Record<string, unknown> | undefined) : undefined;
  if (row === undefined || typeof row.allowed !== 'boolean') return { kind: 'unavailable', status: answer.status };
  const used = typeof row.reserved === 'number' ? row.reserved : Number(row.reserved ?? 0);
  if (!row.allowed) return { kind: 'refused', used: Number.isFinite(used) ? used : 0, ceiling };
  return { kind: 'reserved', neurons: worst, day };
}

/**
 * Replace a reservation with what the call actually cost. Best effort on
 * purpose: if this fails the worst case stands, which over-counts one vendor
 * rather than handing out free work, and it is never allowed to fail an upload
 * that already produced a draft.
 */
export async function refine(env: Env, token: string, accountId: string, day: string, reserved: number, cost: number): Promise<boolean> {
  const answer = await rpc(env, token, 'menu_ai_refine', {
    p_account: accountId,
    p_day: day,
    p_reserved_neurons: reserved,
    p_actual_neurons: cost,
  });
  return answer.ok;
}
