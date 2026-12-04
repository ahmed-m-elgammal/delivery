// POST /extract: one menu photo in, one draft menu out. Nothing here publishes,
// writes or approves anything: the draft is what a vendor reads on the import
// screen before it becomes a pending item_edits row (README.md, "The queue").
//
// The photo is checked against our own limit before any provider is called, so
// an oversized image is a clear 413 here, never a provider failure.

import { IMAGE_TYPES, LIMITS } from './config.ts';
import { buildDraft } from './draft.ts';
import { fail, json, type Env } from './http.ts';
import { NoProviderAnswered, extractWithFallback, providerStatus } from './providers/index.ts';

export async function extract(request: Request, env: Env): Promise<Response> {
  const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  if (!(IMAGE_TYPES as readonly string[]).includes(type)) {
    return fail('unsupported_image_type', 415, { accepted: IMAGE_TYPES });
  }

  const bytes = new Uint8Array(await request.arrayBuffer());
  if (bytes.length === 0) return fail('empty_body', 400);
  if (bytes.length > LIMITS.image_bytes) {
    return fail('image_too_large', 413, {
      limit_bytes: LIMITS.image_bytes,
      bytes: bytes.length,
      hint: 'resize the photo before uploading; the dashboards target about 150 KB',
    });
  }

  try {
    const { reply, attempts } = await extractWithFallback({ image: { bytes, mimeType: type } }, env);
    const draft = buildDraft(reply.json ?? {});
    return json({
      status: 'draft',
      published: false,
      provider: reply.provider,
      model: reply.model,
      currency: 'EGP',
      source: { mime_type: type, bytes: bytes.length },
      ...draft,
      attempts,
    });
  } catch (error) {
    if (error instanceof NoProviderAnswered) {
      return fail('no_provider_answered', 502, { attempts: error.attempts, providers: providerStatus(env) });
    }
    throw error;
  }
}
