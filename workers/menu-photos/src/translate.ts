// POST /translate: one menu line, the other language back, gated the same way a
// photo is.
//
// Translation is one model call per menu line, so a loop here spends the day's
// allowance exactly as a photo loop would, and a gate on photos alone would be a
// guard on one door. The reserve happens before the model is called, on the
// vendor's own token, and the refinement after it, so the ledger answers what a
// vendor's translation actually costs as well as stopping a runaway.

import { identify } from './auth.ts';
import { countedUsage, neuronsFor, refine, reserve } from './budget.ts';
import { LIMITS, WORST_TRANSLATE_NEURONS } from './config.ts';
import { fail, json, type Env } from './http.ts';

/**
 * What a vendor reads when the day's allowance is gone on the translate screen.
 * Deliberately not the photo sentence: nothing was photographed, and the work
 * left is typing rather than taking another photo. It is returned in the body so
 * the screen has words to show; the Arabic goes to Ali with the rest of the
 * copy, and until he has read it this stays English rather than shipping one
 * language alone.
 */
export const QUOTA_MESSAGE =
  'The menu reader has translated as much as it can today. Type the rest in by hand, or try again later.';

const forwardHeaders = (env: Env): Record<string, string> => {
  const headers: Record<string, string> = { 'content-type': 'application/json' };
  // The service binding is the only way in, so the secret is optional here: sent
  // when the worker holds one, left out when it does not.
  const secret = env.INTERNAL_SHARED_SECRET ?? '';
  if (secret !== '') headers['x-internal-secret'] = secret;
  return headers;
};

export async function translate(env: Env, request: Request): Promise<Response> {
  const caller = await identify(env, request);
  if (!caller.ok) return fail(env, caller.code, caller.status, caller.upstream ? { upstream_status: caller.upstream } : {});

  const body = (await request.json().catch(() => null)) as Record<string, unknown> | null;
  const text = typeof body?.text === 'string' ? body.text.trim() : '';
  if (text === '') return fail(env, 'text_required', 400);
  if (text.length > LIMITS.translate_chars) {
    return fail(env, 'text_too_long', 413, { limit_chars: LIMITS.translate_chars, chars: text.length });
  }
  const to = body?.to;
  if (to !== undefined && to !== 'ar' && to !== 'en') return fail(env, 'to_must_be_ar_or_en', 400);

  // Same account as a photo: the ledger checks auth.uid(), so this is the
  // signed-in user and not the restaurant (see the note in photos.ts).
  const reservation = await reserve(env, caller.token, caller.userId, WORST_TRANSLATE_NEURONS);
  if (reservation.kind === 'unavailable') return fail(env, 'budget_unavailable', 502);
  if (reservation.kind === 'refused') {
    return fail(env, 'quota', 429, {
      message: QUOTA_MESSAGE,
      used_neurons: Math.round(reservation.used * 1000) / 1000,
      ceiling_neurons: reservation.ceiling,
    });
  }

  const response = await env.MENU_AI
    .fetch(
      new Request('https://menu-ai/translate', {
        method: 'POST',
        headers: forwardHeaders(env),
        body: JSON.stringify(to === undefined ? { text } : { text, to }),
      }),
    )
    .catch(() => null);
  if (!response) return fail(env, 'translate_unreachable', 502);
  const reply = (await response.json().catch(() => null)) as Record<string, unknown> | null;
  if (!response.ok) {
    // The menu worker refusing the gateway is not the vendor's sign-in failing.
    if (response.status === 401 || response.status === 403) return fail(env, 'menu_worker_refused_gateway', 502);
    const code = typeof reply?.error === 'string' ? reply.error : 'translate_failed';
    return fail(env, code, response.status >= 500 ? 502 : response.status);
  }

  const cost = neuronsFor(countedUsage(reply?.usage));
  if (cost !== null) await refine(env, caller.token, caller.userId, reservation.day, reservation.neurons, cost);
  return json(env, { ...(reply ?? {}), usage_neurons: cost });
}
