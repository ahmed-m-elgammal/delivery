// The queue as rows: what kind of proposal each one is, which filter shows it,
// and the words its "what changes" cell prints. Pure, so the wording and the
// counting are tested without a browser.
import type { PendingEdit } from '../domain/approvals.ts';

export type ApprovalKind = 'new' | 'change' | 'broken';
export type ApprovalFilter = 'all' | ApprovalKind;

export const APPROVAL_FILTERS: ApprovalFilter[] = ['all', 'new', 'change', 'broken'];

/**
 * A proposal whose choices cannot be read is its own kind, not a change: it
 * cannot be approved at all, so it has to be findable on its own.
 */
export function approvalKind(edit: PendingEdit): ApprovalKind {
  if (edit.optionsProblem) return 'broken';
  // a catalog rename is a change: it changes something already live, and it is
  // not a new item. The row says which kind of change it is.
  return edit.kind === 'new' ? 'new' : 'change';
}

export function countKinds(edits: PendingEdit[]): Record<ApprovalFilter, number> {
  const counts: Record<ApprovalFilter, number> = { all: edits.length, new: 0, change: 0, broken: 0 };
  for (const edit of edits) counts[approvalKind(edit)] += 1;
  return counts;
}

export function filterApprovals(edits: PendingEdit[], filter: ApprovalFilter): PendingEdit[] {
  if (filter === 'all') return edits;
  return edits.filter((edit) => approvalKind(edit) === filter);
}

/**
 * The parts of a proposal that change, as keys the table prints in the reader's
 * language. A live edit can carry several at once, which is exactly what the
 * one-word kinds used to hide.
 */
export function changeKeys(edit: PendingEdit): string[] {
  if (edit.kind === 'removal') return ['approvals.row.categoryRemove'];
  if (edit.kind === 'catalog') return ['approvals.row.categoryRename'];
  if (edit.kind === 'new') return ['approvals.row.newItem'];
  const keys: string[] = [];
  if (edit.archive) keys.push('approvals.row.remove');
  if (edit.changes.some((change) => change.newPricePiasters !== null)) keys.push('approvals.row.price');
  if (edit.changes.some((change) => change.newPricePiasters === null && change.available !== null)) {
    keys.push('approvals.row.stock');
  }
  if (edit.renameTo) keys.push('approvals.row.rename');
  if (edit.moveToCategory) keys.push('approvals.row.move');
  if (edit.preparation !== null) keys.push('approvals.row.preparation');
  // a proposal whose choices cannot be read has no groups to count, and it is
  // still a choices proposal: the row has to say so rather than read as an edit
  if (edit.optionsProblem) keys.push('approvals.row.choicesBroken');
  else if (edit.optionGroups !== null) keys.push('approvals.row.choices');
  // an edit that touches nothing this screen reads still has to say something
  return keys.length === 0 ? ['approvals.row.change'] : keys;
}

/** The item's own name in the reader's language, for the sheet's title. */
export function sheetTitle(edit: PendingEdit, name: string): string {
  return name === '' ? edit.id : name;
}
