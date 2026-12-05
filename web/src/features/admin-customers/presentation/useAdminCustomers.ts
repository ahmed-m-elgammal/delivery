'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure, isNotAllowed } from '@/components/ui/stale-state';
import { customersRepository } from '../data';
import { PAGE_SIZE, hasNext, hasPrevious, type CustomersPage } from '../domain/customers';

export interface AdminCustomersState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while a page of customers is on screen. */
  stale: boolean;
  page: CustomersPage | null;
  /** What is in the box, not yet sent. */
  draft: string;
  /** What the shown page was searched with. */
  search: string;
  flaggedOnly: boolean;
  setDraft: (value: string) => void;
  submitSearch: () => void;
  setFlaggedOnly: (value: boolean) => void;
  next: () => void;
  previous: () => void;
  reload: () => void;
}

/**
 * All customers-screen logic. A search goes to the server when the admin sends
 * it, not on every key, so typing never costs a read. One page is in memory.
 */
export function useAdminCustomers(): AdminCustomersState {
  const [page, setPage] = useState<CustomersPage | null>(null);
  const [status, setStatus] = useState<AdminCustomersState['status']>('loading');
  const [draft, setDraft] = useState('');
  const [search, setSearch] = useState('');
  const [flaggedOnly, setFlagged] = useState(false);
  const [offset, setOffset] = useState(0);
  const [reloadKey, setReloadKey] = useState(0);
  const [stale, setStale] = useState(false);
  const pageShown = useRef(false);
  pageShown.current = page !== null;

  useEffect(() => {
    let cancelled = false;
    if (!pageShown.current) setStatus('loading');
    customersRepository
      .list({ search, flaggedOnly, limit: PAGE_SIZE, offset })
      .then((result) => {
        if (cancelled) return;
        setPage(result);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        const next = afterFailure(pageShown.current, isNotAllowed(error) ? 'notAllowed' : 'failed');
        setStatus(next.status);
        setStale(next.stale);
      });
    return () => {
      cancelled = true;
    };
  }, [search, flaggedOnly, offset, reloadKey]);

  const submitSearch = useCallback(() => {
    setOffset(0);
    setSearch(draft.trim());
  }, [draft]);

  const setFlaggedOnly = useCallback((value: boolean) => {
    setOffset(0);
    setFlagged(value);
  }, []);

  return {
    status,
    stale,
    page,
    draft,
    search,
    flaggedOnly,
    setDraft,
    submitSearch,
    setFlaggedOnly,
    next: () => {
      if (page && hasNext(page)) setOffset(page.offset + page.limit);
    },
    previous: () => {
      if (page && hasPrevious(page)) setOffset(Math.max(0, page.offset - page.limit));
    },
    reload: () => setReloadKey((key) => key + 1),
  };
}
