// POST /extract: one menu photo in, one draft menu out. Nothing here publishes,
// writes or approves anything: the draft is what a vendor reads on the import
// screen before it becomes a pending item_edits row (README.md, "The queue").

import { EXTRACT_PROMPT, IMAGE_TYPES, LIMITS, VISION_MODEL } from './config.ts';
import { buildDraft } from './draft.ts';
import { fail, json, modelJson, preview, type Env } from './http.ts';

/** Vision models take the image as a plain array of bytes. */
function toBytes(bytes: Uint8Array): number[] {
  const out = new Array<number>(bytes.length);
  for (let i = 0; i < bytes.length; i += 1) out[i] = bytes[i] as number;
  return out;
}

export async function extract(request: Request, env: Env): Promise<Response> {
  const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  if (!(IMAGE_TYPES as readonly string[]).includes(type)) {
    return fail('unsupported_image_type', 415, { accepted: IMAGE_TYPES });
  }

  const bytes = new Uint8Array(await request.arrayBuffer());
  if (bytes.length === 0) return fail('empty_body', 400);
  if (bytes.length > LIMITS.image_bytes) {
    return fail('image_too_large', 413, { limit_bytes: LIMITS.image_bytes, bytes: bytes.length });
  }

  let result: unknown;
  try {
    result = await env.AI.run(VISION_MODEL, {
      image: toBytes(bytes),
      prompt: EXTRACT_PROMPT,
      max_tokens: LIMITS.max_tokens_extract,
      temperature: 0,
    });
  } catch (error) {
    return fail('model_failed', 502, {
      detail: String(error).slice(0, 300),
      hint: 'the vision licence may not be accepted for this account yet, see README.md',
    });
  }

  const parsed = modelJson(result);
  if (parsed === null) {
    return fail('model_output_unreadable', 502, { model: VISION_MODEL, preview: preview(result) });
  }

  const draft = buildDraft(parsed);
  return json({
    status: 'draft',
    published: false,
    model: VISION_MODEL,
    currency: 'EGP',
    source: { mime_type: type, bytes: bytes.length },
    ...draft,
  });
}
