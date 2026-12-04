'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { adminVendorsRepository } from '../data/mock-vendors-repository';
import {
  countByStatus,
  filterVendors,
  type AdminVendor,
  type StatusFilter,
} from '../domain/vendors';

export interface AdminVendorsState {
  status: 'loading' | 'error' | 'ready';
  /** Vendors after the filter, in display order. */
  visible: AdminVendor[];
  counts: Record<StatusFilter, number>;
  statusFilter: StatusFilter;
  query: string;
  setStatusFilter: (status: StatusFilter) => void;
  setQuery: (query: string) => void;
  reload: () => void;
}

/** All vendors-list logic; the view renders it. */
export function useAdminVendors(): AdminVendorsState {
  const [vendors, setVendors] = useState<AdminVendor[]>([]);
  const [status, setStatus] = useState<AdminVendorsState['status']>('loading');
  const [statusFilter, setStatusFilter] = useState<StatusFilter>('all');
  const [query, setQuery] = useState('');
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    setStatus('loading');
    adminVendorsRepository
      .list()
      .then((rows) => {
        if (cancelled) return;
        setVendors(rows);
        setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const visible = useMemo(
    () => filterVendors(vendors, { status: statusFilter, query }),
    [vendors, statusFilter, query],
  );
  const counts = useMemo(() => countByStatus(vendors), [vendors]);

  return { status, visible, counts, statusFilter, query, setStatusFilter, setQuery, reload };
}
