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
  /** Back to the whole list: text and the flagged chip cleared in one move. */
  clearSearch: () => void;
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
  // what the page on screen was actually fetched with: while it is stale the
  // controls show that, not a filter whose result never arrived
  const shownQuery = useRef({ search: '', flaggedOnly: false });
  pageShown.current = page !== null;

  useEffect(() => {
    let cancelled = false;
    if (!pageShown.current) setStatus('loading');
    customersRepository
      .list({ search, flaggedOnly, limit: PAGE_SIZE, offset })
      .then((result) => {
        if (cancelled) return;
        setPage(result);
        shownQuery.current = { search, flaggedOnly };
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

  const clearSearch = useCallback(() => {
    setDraft('');
    setOffset(0);
    setSearch('');
    setFlagged(false);
  }, []);

  return {
    status,
    stale,
    page,
    draft,
    // the banner covers the data, not the controls: a pressed chip is a claim
    // about the list below it, so while the list is old the chip shows what
    // that list was filtered by
    search: stale ? shownQuery.current.search : search,
    flaggedOnly: stale ? shownQuery.current.flaggedOnly : flaggedOnly,
    setDraft,
    submitSearch,
    clearSearch,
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
