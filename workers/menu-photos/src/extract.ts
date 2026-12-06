// Asks the menu worker (packages' contract: POST /extract with the image bytes
// and the shared secret header) for a draft. The draft is returned as is; this
// worker adds nothing to it and publishes nothing.

import type { Env } from './http.ts';

export type Usage = { input: number; output: number } | null;

export type Extraction =
  | { ok: true; draft: unknown; usage: Usage }
  | { ok: false; status: number; code: string };

export async function extractDraft(env: Env, bytes: ArrayBuffer, mimeType: string): Promise<Extraction> {
  // The service binding is the only way into the menu worker, so the secret is
  // optional: sent when set, left out when not.
  const secret = env.INTERNAL_SHARED_SECRET ?? '';
  const headers: Record<string, string> = { 'content-type': mimeType };
  if (secret !== '') headers['x-internal-secret'] = secret;
  const response = await env.MENU_AI
    .fetch(
      new Request('https://menu-ai/extract', {
        method: 'POST',
        headers,
        body: bytes,
      }),
    )
    .catch(() => null);
  if (!response) return { ok: false, status: 502, code: 'extract_unreachable' };
  const body = (await response.json().catch(() => null)) as Record<string, unknown> | null;
  if (!response.ok) {
    const code = typeof body?.error === 'string' ? body.error : 'extract_failed';
    // The menu worker refusing the gateway is not the vendor's sign-in failing: say so.
    if (response.status === 401 || response.status === 403) {
      return { ok: false, status: 502, code: 'menu_worker_refused_gateway' };
    }
    return { ok: false, status: response.status >= 500 ? 502 : response.status, code };
  }
  // The token counts the model itself reported, if the draft carries them. A
  // draft without them leaves the reservation standing rather than billing zero.
  const usage = body?.usage;
  const counted =
    typeof usage === 'object' && usage !== null &&
    typeof (usage as Record<string, unknown>).input === 'number' &&
    typeof (usage as Record<string, unknown>).output === 'number'
      ? { input: (usage as { input: number }).input, output: (usage as { output: number }).output }
      : null;
  return { ok: true, draft: body, usage: counted };
}
