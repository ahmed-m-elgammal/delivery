'use client';

// The branch list and its point writes for one vendor, as the manage sheet
// needs them: the rows, which one has its picker open, and the last failure.
//
// Kept apart from the vendors list because it is a second read with a second
// write (0235), and a failure on one must not blank the other: a vendor whose
// branches cannot be read still shows its status and its owner.
import { useCallback, useEffect, useState } from 'react';
import type { GeoPoint } from '@/features/map/domain/geo';
import { adminVendorsRepository } from '../data';
import {
  BranchLocationError,
  roundPoint,
  validateBranchPoint,
  type AdminBranch,
  type BranchLocationFailure,
} from '../domain/branch-location';

export interface AdminBranchLocationState {
  status: 'loading' | 'error' | 'ready';
  branches: AdminBranch[];
  /** The branch whose picker is open, by id. Null when none is. */
  editing: string | null;
  edit: (branchId: string | null) => void;
  failure: BranchLocationFailure | null;
  saving: boolean;
  /** Saves a point, or clears it when the point is null. Answers whether it saved. */
  save: (branchId: string, point: GeoPoint | null) => Promise<boolean>;
}

export function useAdminBranchLocation(vendorId: string): AdminBranchLocationState {
  const [branches, setBranches] = useState<AdminBranch[]>([]);
  const [status, setStatus] = useState<AdminBranchLocationState['status']>('loading');
  const [editing, setEditing] = useState<string | null>(null);
  const [failure, setFailure] = useState<BranchLocationFailure | null>(null);
  const [saving, setSaving] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    let cancelled = false;
    adminVendorsRepository
      .branches(vendorId)
      .then((rows) => {
        if (cancelled) return;
        setBranches(rows);
        setStatus('ready');
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        setFailure(error instanceof BranchLocationError ? error.code : 'failed');
        setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [vendorId, reloadKey]);

  const edit = useCallback((branchId: string | null) => {
    setFailure(null);
    setEditing(branchId);
  }, []);

  const save = useCallback(
    async (branchId: string, point: GeoPoint | null) => {
      const invalid = validateBranchPoint(point);
      if (invalid) {
        setFailure(invalid);
        return false;
      }
      setSaving(true);
      setFailure(null);
      try {
        await adminVendorsRepository.setBranchLocation(branchId, point === null ? null : roundPoint(point));
        setEditing(null);
        setReloadKey((key) => key + 1);
        return true;
      } catch (error) {
        setFailure(error instanceof BranchLocationError ? error.code : 'failed');
        return false;
      } finally {
        setSaving(false);
      }
    },
    [],
  );

  return { status, branches, editing, edit, failure, saving, save };
}
