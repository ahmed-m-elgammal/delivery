'use client';

import { useCallback, useEffect, useState } from 'react';
import { menuApprovalsRepository } from '../data';
import { ApprovalError, type ApprovalFailure, type PendingEdit } from '../domain/approvals';
import { runBulkApproval, type BulkOutcome } from '../domain/bulkApprove';
import type { ApprovalTarget } from '../data/menu-approvals-repository';

export interface MenuApprovalsState {
  loading: boolean;
  edits: PendingEdit[];
  /** The edit being approved or rejected right now. */
  busyId: string | null;
  error: ApprovalFailure | null;
  /** True while a bulk approve is running: every decision is held meanwhile. */
  bulkRunning: boolean;
  /** What the last bulk approve did, or null before one has run. */
  bulkOutcome: BulkOutcome | null;
  approve: (edit: PendingEdit) => Promise<void>;
  reject: (edit: PendingEdit) => Promise<void>;
  approveMany: (targets: ApprovalTarget[]) => Promise<void>;
  clearBulkOutcome: () => void;
  reload: () => Promise<void>;
}

/** The admin's pending queue. A decision removes the row only after the server accepted it. */
export function useMenuApprovals(): MenuApprovalsState {
  const [loading, setLoading] = useState(true);
  const [edits, setEdits] = useState<PendingEdit[]>([]);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [error, setError] = useState<ApprovalFailure | null>(null);
  const [bulkRunning, setBulkRunning] = useState(false);
  const [bulkOutcome, setBulkOutcome] = useState<BulkOutcome | null>(null);

  const reload = useCallback(async () => {
    setLoading(true);
    try {
      setEdits(await menuApprovalsRepository.listPending());
      setError(null);
    } catch (caught) {
      setError(caught instanceof ApprovalError ? caught.code : 'failed');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void reload();
  }, [reload]);

  const decide = useCallback(
    async (edit: PendingEdit, action: 'approve' | 'reject') => {
      if (busyId) return;
      setBusyId(edit.id);
      setError(null);
      try {
        // the proposal itself: an item edit and a catalog rename are two
        // different functions on the server, and the row knows which it is
        await menuApprovalsRepository[action]({ id: edit.id, kind: edit.kind });
        setEdits((current) => current.filter((row) => row.id !== edit.id));
      } catch (caught) {
        const code = caught instanceof ApprovalError ? caught.code : 'failed';
        setError(code);
        // someone else decided it first: the list is stale, so refresh it
        if (code === 'gone') void reload();
      } finally {
        setBusyId(null);
      }
    },
    [busyId, reload],
  );

  /**
   * Approve a selection one row at a time, through the same call the single
   * button makes. A refusal does not stop the run and does not undo what landed:
   * what is true afterwards is what the outcome says, and the rows that failed
   * stay in the queue for a look one at a time.
   */
  const approveMany = useCallback(
    async (targets: ApprovalTarget[]) => {
      if (bulkRunning || busyId !== null || targets.length === 0) return;
      setBulkRunning(true);
      setError(null);
      setBulkOutcome(null);
      try {
        const outcome = await runBulkApproval((target) => menuApprovalsRepository.approve(target), targets);
        setBulkOutcome(outcome);
        if (outcome.approved.length > 0) {
          const approved = new Set(outcome.approved);
          setEdits((current) => current.filter((row) => !approved.has(row.id)));
        }
        // a refusal of the whole queue, not of one row, is the only thing the
        // banner above the table should shout about
        if (outcome.approved.length === 0 && outcome.failed.length > 0) {
          setError(outcome.failed[0].code);
        }
      } finally {
        setBulkRunning(false);
      }
    },
    [bulkRunning, busyId],
  );

  return {
    loading,
    edits,
    busyId,
    error,
    bulkRunning,
    bulkOutcome,
    approve: (edit) => decide(edit, 'approve'),
    reject: (edit) => decide(edit, 'reject'),
    approveMany,
    clearBulkOutcome: () => setBulkOutcome(null),
    reload,
  };
}
