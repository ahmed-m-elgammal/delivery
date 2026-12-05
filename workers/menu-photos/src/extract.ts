// Asks the menu worker (packages' contract: POST /extract with the image bytes
// and the shared secret header) for a draft. The draft is returned as is; this
// worker adds nothing to it and publishes nothing.

import type { Env } from './http.ts';

export type Extraction =
  | { ok: true; draft: unknown }
  // `message` is the menu worker's own sentence for a person, when it wrote one
  // (a spent neuron allowance, say). `code` is what the browser picks its words
  // from; `message` is what an API caller or an operator has to go on.
  | { ok: false; status: number; code: string; message?: string };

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
    const message = typeof body?.message === 'string' && body.message !== '' ? body.message : undefined;
    return { ok: false, status: response.status >= 500 ? 502 : response.status, code, ...(message ? { message } : {}) };
  }
  return { ok: true, draft: body };
}
