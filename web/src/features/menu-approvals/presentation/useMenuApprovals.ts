'use client';

import { useCallback, useEffect, useState } from 'react';
import { menuApprovalsRepository } from '../data';
import { ApprovalError, type ApprovalFailure, type PendingEdit } from '../domain/approvals';

export interface MenuApprovalsState {
  loading: boolean;
  edits: PendingEdit[];
  /** The edit being approved or rejected right now. */
  busyId: string | null;
  error: ApprovalFailure | null;
  approve: (id: string) => Promise<void>;
  reject: (id: string) => Promise<void>;
  reload: () => Promise<void>;
}

/** The admin's pending queue. A decision removes the row only after the server accepted it. */
export function useMenuApprovals(): MenuApprovalsState {
  const [loading, setLoading] = useState(true);
  const [edits, setEdits] = useState<PendingEdit[]>([]);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [error, setError] = useState<ApprovalFailure | null>(null);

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
    async (id: string, action: 'approve' | 'reject') => {
      if (busyId) return;
      setBusyId(id);
      setError(null);
      try {
        await menuApprovalsRepository[action](id);
        setEdits((current) => current.filter((edit) => edit.id !== id));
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

  return {
    loading,
    edits,
    busyId,
    error,
    approve: (id) => decide(id, 'approve'),
    reject: (id) => decide(id, 'reject'),
    reload,
  };
}
