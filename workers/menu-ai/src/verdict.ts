// What the vendor's screen says above the rows, and the one honest answer when
// the page did not read: a draft with holes in it, marked as such, or no draft at
// all and a plain instruction to type the items in. The model's own confidence
// never decides this: only what came back decides.
//
// Kept in its own file with no imports, so the contract can be tested without a
// model, a network or a Cloudflare account (test/status.test.ts).

export interface DraftVerdict {
  status: 'draft' | 'partial' | 'failed';
  needs_manual_entry: boolean;
  message: string;
}

const VERDICT_TEXT = {
  draft: 'Check every row before queueing: an admin approves the menu before it goes live.',
  partial:
    'Part of this page could not be read. Check the rows below and add the items that are missing before queueing.',
  failed:
    'We could not read any items from this photo. Add the items manually, or upload a sharper photo of the same page.',
} as const;

/** One row of a draft's counts, or anything else with an item total. */
export function draftVerdict(counts: { items: number }, partial: boolean): DraftVerdict {
  if (counts.items === 0) return { status: 'failed', needs_manual_entry: true, message: VERDICT_TEXT.failed };
  if (partial) return { status: 'partial', needs_manual_entry: true, message: VERDICT_TEXT.partial };
  return { status: 'draft', needs_manual_entry: false, message: VERDICT_TEXT.draft };
}

/**
 * What a caller is told when the model could not answer at all. The status code
 * already says whose fault it is; this says what the vendor should do next, so a
 * quota day does not read as a broken photo.
 */
export function failureMessage(kind: string): string {
  if (kind === 'quota') {
    return 'The menu reader is out of capacity right now. Add the items manually, or try this photo again later.';
  }
  if (kind === 'rate_limit') return 'The menu reader is busy. Wait a moment and try the same photo again.';
  if (kind === 'not_enabled') return 'Photo reading is switched off on this environment. Add the items manually.';
  return 'The menu reader did not answer. Try the same photo again, or add the items manually.';
}
