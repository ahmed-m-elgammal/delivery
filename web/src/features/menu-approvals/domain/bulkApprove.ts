// Approving many proposals at once.
//
// This file decides nothing about approval. It builds the list of targets a
// bulk action would send and runs the same per-item call the single button
// makes, one after another. The server's rules stay exactly where they are:
// approve_item_edit and approve_category_edit, called with one edit id each, so
// a bulk action can never approve something the single button could not.
//
// Two consequences that are worth stating because they are choices, not
// accidents:
//
//   * a proposal whose choices cannot be read is skipped, because the single
//     button is disabled for it (ApprovalsView, `open.optionsProblem`).
//   * a failure halfway does not undo what already landed. There is no
//     transaction across separate calls, and inventing one would mean a new
//     approval path, which is the thing this must not add. So the run reports
//     what was approved and what was not, and the rows that failed stay in the
//     queue where they can be looked at one at a time.
import type { ApprovalFailure, PendingEdit } from './approvals.ts';
import type { ApprovalTarget } from '../data/menu-approvals-repository.ts';

export interface BulkOutcome {
  /** Edit ids the server accepted, in the order they were sent. */
  approved: string[];
  /** Edit ids the server refused, with the reason it gave. */
  failed: Array<{ id: string; code: ApprovalFailure }>;
}

export interface BulkPlan {
  /** One target per selected row that may be approved, in the queue's order. */
  targets: ApprovalTarget[];
  /** Selected rows left alone because the single button would refuse them too. */
  skipped: string[];
}

/** The store a selection belongs to, or null when it is empty or spans two. */
export function selectionVendor(edits: PendingEdit[], ids: ReadonlySet<string>): string | null {
  let vendor: string | null = null;
  for (const edit of edits) {
    if (!ids.has(edit.id)) continue;
    if (vendor === null) vendor = edit.vendorId;
    else if (vendor !== edit.vendorId) return null;
  }
  return vendor;
}

/**
 * Add or remove one row. A row belonging to another store is refused rather
 * than merged: a bulk action is always one store's queue, and a selection that
 * quietly grew to two stores is the mistake this prevents.
 */
export function toggleOne(edits: PendingEdit[], ids: ReadonlySet<string>, id: string): Set<string> {
  const next = new Set(ids);
  if (next.has(id)) {
    next.delete(id);
    return next;
  }
  const edit = edits.find((row) => row.id === id);
  if (!edit) return next;
  const vendor = selectionVendor(edits, next);
  if (vendor !== null && vendor !== edit.vendorId) return next;
  next.add(id);
  return next;
}

/** Every pending row for one store. The queue arrives oldest first, so this is too. */
export function selectVendor(edits: PendingEdit[], vendorId: string): Set<string> {
  return new Set(edits.filter((edit) => edit.vendorId === vendorId).map((edit) => edit.id));
}

/** What a bulk approve would send, and what it would leave behind. */
export function targetsFor(edits: PendingEdit[], ids: ReadonlySet<string>): BulkPlan {
  const targets: ApprovalTarget[] = [];
  const skipped: string[] = [];
  for (const edit of edits) {
    if (!ids.has(edit.id)) continue;
    if (edit.optionsProblem) {
      skipped.push(edit.id);
      continue;
    }
    targets.push({ id: edit.id, kind: edit.kind });
  }
  return { targets, skipped };
}

/**
 * Approve one target at a time and keep the honest count.
 *
 * A refusal is recorded and the run carries on: stopping at the first refusal
 * would leave the rest of a 3,000-row selection untouched with no way to tell
 * how far it got. What is true afterwards is what the two lists say.
 */
export async function runBulkApproval(
  approve: (target: ApprovalTarget) => Promise<void>,
  targets: ApprovalTarget[],
): Promise<BulkOutcome> {
  const outcome: BulkOutcome = { approved: [], failed: [] };
  for (const target of targets) {
    try {
      await approve(target);
      outcome.approved.push(target.id);
    } catch (caught) {
      const code = (caught as { code?: ApprovalFailure }).code ?? 'failed';
      outcome.failed.push({ id: target.id, code });
    }
  }
  return outcome;
}
