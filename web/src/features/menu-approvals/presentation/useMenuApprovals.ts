'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { menuApprovalsRepository } from '../data';
import { ApprovalError, type ApprovalFailure, type PendingEdit } from '../domain/approvals';
import { progressOf, runBulkApproval, type BulkOutcome, type BulkPlan } from '../domain/bulkApprove';

/**
 * How far a bulk approve has got, so a 3,000-row run is not a frozen screen.
 *
 * The two numbers are what the server answered, not what the run attempted:
 * `approved` is the same array the outcome line at the end prints, and `failed`
 * is the same list of refusals. On 1 Jan 2027 this line read "3,700 of 3,919"
 * while every one of those 3,700 had been refused - the count was of the calls
 * made, and Ali read it as 3,700 items live. A run that is refusing rows must
 * say so while it is running, not only when it stops.
 */
export interface BulkProgress {
  /** Rows the server accepted. */
  approved: number;
  /** Rows the server refused, with a reason in the outcome. */
  failed: number;
  /** Rows the run was given. */
  total: number;
}

export interface MenuApprovalsState {
  loading: boolean;
  edits: PendingEdit[];
  /** The edit being approved or rejected right now. */
  busyId: string | null;
  error: ApprovalFailure | null;
  /** True while a bulk approve is running: every single decision is held meanwhile. */
  bulkRunning: boolean;
  /** What the last bulk approve did, or null before one has run or after a reload. */
  bulkOutcome: BulkOutcome | null;
  /** Where the running bulk approve has got to, or null when none is running. */
  bulkProgress: BulkProgress | null;
  approve: (edit: PendingEdit) => Promise<void>;
  reject: (edit: PendingEdit) => Promise<void>;
  approveMany: (plan: BulkPlan) => Promise<void>;
  /** Ask the running bulk approve to stop. What it already approved stays approved. */
  cancelBulk: () => void;
  clearBulkOutcome: () => void;
  reload: () => Promise<void>;
}

/** How often a long run touches state: often enough to move, not once per row. */
const FLUSH_EVERY = 20;

/** The admin's pending queue. A decision removes the row only after the server accepted it. */
export function useMenuApprovals(): MenuApprovalsState {
  const [loading, setLoading] = useState(true);
  const [edits, setEdits] = useState<PendingEdit[]>([]);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [error, setError] = useState<ApprovalFailure | null>(null);
  const [bulkRunning, setBulkRunning] = useState(false);
  const [bulkOutcome, setBulkOutcome] = useState<BulkOutcome | null>(null);
  const [bulkProgress, setBulkProgress] = useState<BulkProgress | null>(null);
  const stopRef = useRef(false);

  const reload = useCallback(async () => {
    setLoading(true);
    // the outcome described the queue as it was; after a reload it would describe
    // rows that are no longer there
    setBulkOutcome(null);
    setBulkProgress(null);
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
      // a bulk run owns the queue while it is going: two decisions on one row
      // would interleave
      if (busyId || bulkRunning) return;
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
    [busyId, bulkRunning, reload],
  );

  /**
   * Approve a selection one row at a time, through the same call the single
   * button makes. A refusal does not stop the run and does not undo what landed.
   *
   * The outcome carries four numbers that have to add up to the selection: what
   * was approved, what the server refused, what was skipped before the run, and
   * what a stop left unsent. The rows that failed stay ticked in the queue, so a
   * count that does not reconcile is visible rather than papered over.
   */
  const approveMany = useCallback(
    async (plan: BulkPlan) => {
      if (bulkRunning || busyId !== null || plan.targets.length === 0) return;
      stopRef.current = false;
      setBulkRunning(true);
      setError(null);
      setBulkOutcome(null);
      setBulkProgress({ approved: 0, failed: 0, total: plan.targets.length });
      const approved: string[] = [];
      const flushed = new Set<string>();
      const flush = () => {
        if (approved.length === 0) return;
        for (const id of approved) flushed.add(id);
        const gone = new Set(approved);
        setEdits((current) => current.filter((row) => !gone.has(row.id)));
        approved.length = 0;
      };
      try {
        const outcome = await runBulkApproval(
          (target) => menuApprovalsRepository.approve(target),
          plan.targets,
          {
            onProgress: (done, total, running) => {
              approved.length = 0;
              for (const id of running.approved) if (!flushed.has(id)) approved.push(id);
              // the first decision lands on screen at once: flushing every
              // FLUSH_EVERY rows leaves a 60-row run reading "0 of 60 approved"
              // while rows are visibly being decided (QA, 1 Jan 2027)
              if (done === 1 || done % FLUSH_EVERY === 0 || done === total) {
                flush();
                // read off the outcome, exactly as the final line does: a count
                // of attempts is what made this bar lie
                setBulkProgress(progressOf(running, total));
              }
            },
            shouldStop: () => stopRef.current,
          },
        );
        flush();
        const final: BulkOutcome = { ...outcome, skipped: plan.skipped };
        setBulkOutcome(final);
        setBulkProgress(progressOf(outcome, plan.targets.length));
        // a row decided by someone else means the list is stale, exactly as it
        // does on the single path
        if (outcome.failed.some((failure) => failure.code === 'gone')) void reload();
        // a refusal of the whole queue, not of one row, is the only thing the
        // banner above the table should shout about
        if (outcome.approved.length === 0 && outcome.failed.length > 0) {
          setError(outcome.failed[0].code);
        }
      } finally {
        setBulkRunning(false);
        setBulkProgress(null);
      }
    },
    [bulkRunning, busyId, reload],
  );

  const cancelBulk = useCallback(() => {
    stopRef.current = true;
  }, []);

  return {
    loading,
    edits,
    busyId,
    error,
    bulkRunning,
    bulkOutcome,
    bulkProgress,
    approve: (edit) => decide(edit, 'approve'),
    reject: (edit) => decide(edit, 'reject'),
    approveMany,
    cancelBulk,
    clearBulkOutcome: () => setBulkOutcome(null),
    reload,
  };
}
