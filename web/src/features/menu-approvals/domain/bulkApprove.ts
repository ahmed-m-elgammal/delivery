// Approving many proposals at once.
//
// This file decides nothing about approval. It builds the list of targets a
// bulk action would send and runs the same per-item call the single button
// makes, one after another. The server's rules stay exactly where they are:
// approve_item_edit and approve_category_edit, called with one edit id each, so
// a bulk action can never approve something the single button could not.
//
// Three consequences that are choices, not accidents:
//
//   * a proposal whose choices cannot be read is skipped, because the single
//     button is disabled for it (ApprovalsView, `open.optionsProblem`);
//   * a row with no store id is skipped and cannot be ticked. An empty id is not
//     a store: two rows without one would otherwise look like one shop's queue;
//   * a failure halfway does not undo what already landed. There is no
//     transaction across separate calls, and inventing one would mean a new
//     approval path, which is the thing this must not add. So the run reports
//     what was approved, what was not, and what it never sent.
import type { ApprovalFailure, PendingEdit } from './approvals.ts';
import type { ApprovalTarget } from '../data/menu-approvals-repository.ts';

export interface BulkOutcome {
  /** Edit ids the server accepted, in the order they were sent. */
  approved: string[];
  /** Edit ids the server refused, with the reason it gave. */
  failed: Array<{ id: string; code: ApprovalFailure }>;
  /** Selected ids that were never sent: unreadable choices, or no store id. */
  skipped: string[];
  /** Targets the run did not reach, because it was stopped before them. */
  notSent: string[];
}

export interface BulkPlan {
  /** One target per selected row that may be approved, in the queue's order. */
  targets: ApprovalTarget[];
  /** Selected rows left alone because the single button would refuse them too. */
  skipped: string[];
  /** Set when the selection spans two stores: nothing is sent, and why. */
  refused: 'twoStores' | null;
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
 * than merged, and so is a row with no store id: a bulk action is always one
 * store's queue, and a selection that quietly grew to two stores is the mistake
 * this prevents.
 */
export function toggleOne(edits: PendingEdit[], ids: ReadonlySet<string>, id: string): Set<string> {
  const next = new Set(ids);
  if (next.has(id)) {
    next.delete(id);
    return next;
  }
  const edit = edits.find((row) => row.id === id);
  if (!edit || edit.vendorId === '') return next;
  const vendor = selectionVendor(edits, next);
  if (vendor !== null && vendor !== edit.vendorId) return next;
  next.add(id);
  return next;
}

/**
 * Select every row of one store that the screen is actually showing.
 *
 * It takes the shown ids, not the whole queue: an admin who typed a search or
 * picked a filter and then pressed select-all must not get the rows the filter
 * was hiding. Ticking what you can see is the only reading of "select all" that
 * cannot approve a row nobody looked at.
 */
export function selectShown(shownIds: string[]): Set<string> {
  return new Set(shownIds);
}

/** What a bulk approve would send, and what it would leave behind. */
export function targetsFor(edits: PendingEdit[], ids: ReadonlySet<string>): BulkPlan {
  const targets: ApprovalTarget[] = [];
  const skipped: string[] = [];
  const selected = edits.filter((edit) => ids.has(edit.id));
  // a selection with rows from two stores, or with no store id on them, is not
  // a store's queue and nothing is sent from it
  const vendors = new Set(selected.map((edit) => edit.vendorId));
  if (selected.length > 0 && (vendors.size > 1 || vendors.has(''))) {
    return { targets: [], skipped: selected.map((edit) => edit.id), refused: 'twoStores' };
  }
  for (const edit of selected) {
    if (edit.optionsProblem) {
      skipped.push(edit.id);
      continue;
    }
    targets.push({ id: edit.id, kind: edit.kind });
  }
  return { targets, skipped, refused: null };
}

/**
 * What the bar shows while a run is going, built from the same outcome the final
 * line prints. It exists as a function so the two numbers cannot be counted from
 * somewhere else: on 1 Jan 2027 the bar counted the calls the run made, and
 * 3,700 refusals read as "3,700 of 3,919" approved.
 */
export function progressOf(
  outcome: BulkOutcome,
  total: number,
): { approved: number; failed: number; total: number } {
  return { approved: outcome.approved.length, failed: outcome.failed.length, total };
}

/**
 * Approve one target at a time and keep the honest count.
 *
 * A refusal is recorded and the run carries on: stopping at the first refusal
 * would leave the rest of a 3,000-row selection untouched with no way to tell
 * how far it got. `onProgress` fires after each decision so a long run shows
 * where it is, and `shouldStop` is read before each one so a run can be called
 * off - what it already approved stays approved, and the outcome says so.
 */
export async function runBulkApproval(
  approve: (target: ApprovalTarget) => Promise<void>,
  targets: ApprovalTarget[],
  hooks: {
    onProgress?: (done: number, total: number, outcome: BulkOutcome) => void
    shouldStop?: () => boolean
  } = {},
): Promise<BulkOutcome> {
  const outcome: BulkOutcome = { approved: [], failed: [], skipped: [], notSent: [] };
  const total = targets.length;
  for (const target of targets) {
    if (hooks.shouldStop?.()) break;
    try {
      await approve(target);
      outcome.approved.push(target.id);
    } catch (caught) {
      const code = (caught as { code?: ApprovalFailure }).code ?? 'failed';
      outcome.failed.push({ id: target.id, code });
    }
    hooks.onProgress?.(outcome.approved.length + outcome.failed.length, total, outcome);
  }
  // a stopped run leaves the rest unsent, and the outcome has to say so: a count
  // that reads "40 approved" after a cancel at 40 of 100 is a lie by omission
  const reached = new Set([...outcome.approved, ...outcome.failed.map((failure) => failure.id)]);
  outcome.notSent = targets.filter((target) => !reached.has(target.id)).map((target) => target.id);
  return outcome;
}
