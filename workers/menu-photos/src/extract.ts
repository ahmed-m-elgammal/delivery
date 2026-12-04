// Asks the menu worker (packages' contract: POST /extract with the image bytes
// and the shared secret header) for a draft. The draft is returned as is; this
// worker adds nothing to it and publishes nothing.

import type { Env } from './http.ts';

export type Extraction = { ok: true; draft: unknown } | { ok: false; status: number; code: string };

export async function extractDraft(env: Env, bytes: ArrayBuffer, mimeType: string): Promise<Extraction> {
  const secret = env.INTERNAL_SHARED_SECRET ?? '';
  if (secret === '') return { ok: false, status: 500, code: 'not_configured' };
  const response = await env.MENU_AI
    .fetch(
      new Request('https://menu-ai/extract', {
        method: 'POST',
        headers: { 'x-internal-secret': secret, 'content-type': mimeType },
        body: bytes,
      }),
    )
    .catch(() => null);
  if (!response) return { ok: false, status: 502, code: 'extract_unreachable' };
  const body = (await response.json().catch(() => null)) as Record<string, unknown> | null;
  if (!response.ok) {
    const code = typeof body?.error === 'string' ? body.error : 'extract_failed';
    return { ok: false, status: response.status >= 500 ? 502 : response.status, code };
  }
  return { ok: true, draft: body };
}
