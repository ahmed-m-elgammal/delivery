// POST /extract: one menu photo in, one draft menu out. Nothing here publishes,
// writes or approves anything: the draft is what a vendor reads on the import
// screen before it becomes a pending item_edits row (README.md, "The queue").
//
// Two ways in, one of them wired today:
//   image/*  body        the uploaded photo itself (works today)
//   JSON {object_key}    a reference to a stored object (R2 next; 501 today)
//
// The photo is checked against our own limit before the model is called, so an
// oversized image is a clear 413 here, never a model failure.

import { AiFailure, extractMenu, type ExtractInput } from './ai.ts';
import { IMAGE_TYPES, LIMITS } from './config.ts';
import { buildDraft } from './draft.ts';
import { fail, json, readJson, type Env } from './http.ts';
import { statusFor } from './translate.ts';
import { draftVerdict, failureMessage } from './verdict.ts';

async function inputFor(request: Request): Promise<ExtractInput | Response> {
  const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';

  if (type.includes('json')) {
    const body = await readJson(request);
    const key = typeof body?.object_key === 'string' ? body.object_key.trim() : '';
    if (key === '') return fail('object_key_required', 400);
    return { kind: 'object', key };
  }

  if (!(IMAGE_TYPES as readonly string[]).includes(type)) {
    return fail('unsupported_image_type', 415, { accepted: [...IMAGE_TYPES, 'application/json'] });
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
  return { kind: 'bytes', bytes, mimeType: type };
}

export async function extract(request: Request, env: Env): Promise<Response> {
  const input = await inputFor(request);
  if (input instanceof Response) return input;

  try {
    const reply = await extractMenu(input, env);
    const draft = buildDraft(reply.json ?? {});
    if (reply.partial) {
      draft.partial = true;
      const lost = (reply.chunks ?? []).filter((chunk) => chunk.failed !== undefined).map((chunk) => chunk.chunk);
      draft.warnings.push(
        lost.length > 0
          ? `part ${lost.join(', ')} of the page could not be read in this attempt: the rows it holds are missing from the draft`
          : 'part of the page stopped early: the rows that were not finished are missing from the draft',
      );
    }
    const source = input.kind === 'bytes' ? { mime_type: input.mimeType, bytes: input.bytes.length } : { object_key: input.key };
    // A page that did not read is never dressed up as a menu: no rows at all is a
    // failed draft with the instruction to type them in, and a page that stopped
    // early is a partial one. The dashboard shows status, needs_manual_entry and
    // message; the rows are still there for a partial page, so nothing is hidden.
    const verdict = draftVerdict(draft.counts, reply.partial === true);
    return json({
      status: verdict.status,
      needs_manual_entry: verdict.needs_manual_entry,
      message: verdict.message,
      published: false,
      provider: reply.provider,
      model: reply.model,
      attempts: reply.attempts,
      // What the model itself said this page cost, for the gateway's ledger.
      usage: reply.usage,
      chunks: reply.chunks,
      currency: 'EGP',
      source,
      ...draft,
    });
  } catch (error) {
    if (error instanceof AiFailure) {
      return fail(error.kind, statusFor(error.kind), { detail: error.message, message: failureMessage(error.kind) });
    }
    throw error;
  }
}
