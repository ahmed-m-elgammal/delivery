'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { adminAuditRepository } from '../data';
import {
  AUDIT_PAGE_SIZE,
  AuditError,
  hasFilters,
  type AuditActor,
  type AuditEntry,
  type AuditFailure,
  type AuditQuery,
} from '../domain/audit';

export interface AdminAuditState {
  status: 'loading' | 'error' | 'ready';
  rows: AuditEntry[];
  /** Rows matching the filters in the database, not only the ones loaded so far. */
  total: number;
  hasMore: boolean;
  loadingMore: boolean;
  failure: AuditFailure | null;
  action: string;
  from: string;
  to: string;
  actor: AuditActor | null;
  actorQuery: string;
  actorMatches: AuditActor[];
  actorSearching: boolean;
  filtered: boolean;
  setAction: (action: string) => void;
  setFrom: (day: string) => void;
  setTo: (day: string) => void;
  setActorQuery: (text: string) => void;
  chooseActor: (actor: AuditActor) => void;
  clearActor: () => void;
  clearFilters: () => void;
  loadMore: () => void;
  reload: () => void;
}

/** All audit-log logic; the view only renders this state. */
export function useAdminAudit(): AdminAuditState {
  const [rows, setRows] = useState<AuditEntry[]>([]);
  const [total, setTotal] = useState(0);
  const [hasMore, setHasMore] = useState(false);
  const [status, setStatus] = useState<AdminAuditState['status']>('loading');
  const [failure, setFailure] = useState<AuditFailure | null>(null);
  const [loadingMore, setLoadingMore] = useState(false);
  const [action, setAction] = useState('');
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');
  const [actor, setActor] = useState<AuditActor | null>(null);
  const [actorQuery, setActorQueryState] = useState('');
  const [actorMatches, setActorMatches] = useState<AuditActor[]>([]);
  const [actorSearching, setActorSearching] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  /** Bumped on every first-page load, so a slow answer cannot overwrite a newer filter. */
  const generation = useRef(0);

  const queryFor = useCallback(
    (offset: number): AuditQuery => ({
      actorId: actor?.id ?? null,
      action,
      from,
      to,
      offset,
      limit: AUDIT_PAGE_SIZE,
    }),
    [actor, action, from, to],
  );

  useEffect(() => {
    const id = generation.current + 1;
    generation.current = id;
    setStatus('loading');
    setFailure(null);
    setLoadingMore(false);
    adminAuditRepository
      .list(queryFor(0))
      .then((page) => {
        if (id !== generation.current) return;
        setRows(page.rows);
        setTotal(page.total);
        setHasMore(page.hasMore);
        setStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        setFailure(error instanceof AuditError ? error.code : 'failed');
        setStatus('error');
      });
  }, [queryFor, reloadKey]);

  useEffect(() => {
    const term = actorQuery.trim();
    if (actor !== null || term.length < 2) {
      setActorMatches([]);
      setActorSearching(false);
      return;
    }
    let cancelled = false;
    setActorSearching(true);
    const handle = setTimeout(() => {
      adminAuditRepository
        .searchActors(term)
        .then((found) => {
          if (cancelled) return;
          setActorMatches(found);
          setActorSearching(false);
        })
        .catch(() => {
          if (cancelled) return;
          setActorMatches([]);
          setActorSearching(false);
        });
    }, 250);
    return () => {
      cancelled = true;
      clearTimeout(handle);
    };
  }, [actorQuery, actor]);

  const setActorQuery = useCallback((text: string) => {
    setActorQueryState(text);
    setActor(null);
  }, []);

  const chooseActor = useCallback((chosen: AuditActor) => {
    setActor(chosen);
    setActorQueryState(chosen.name);
    setActorMatches([]);
  }, []);

  const clearActor = useCallback(() => {
    setActor(null);
    setActorQueryState('');
    setActorMatches([]);
  }, []);

  const clearFilters = useCallback(() => {
    setAction('');
    setFrom('');
    setTo('');
    setActor(null);
    setActorQueryState('');
    setActorMatches([]);
  }, []);

  const loadMore = useCallback(() => {
    if (!hasMore || loadingMore || status !== 'ready') return;
    const id = generation.current;
    setLoadingMore(true);
    adminAuditRepository
      .list(queryFor(rows.length))
      .then((page) => {
        if (id !== generation.current) return;
        setRows((current) => [...current, ...page.rows]);
        setTotal(page.total);
        setHasMore(page.hasMore);
      })
      .catch((error: unknown) => {
        if (id !== generation.current) return;
        setFailure(error instanceof AuditError ? error.code : 'failed');
      })
      .finally(() => {
        if (id === generation.current) setLoadingMore(false);
      });
  }, [hasMore, loadingMore, queryFor, rows.length, status]);

  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  return {
    status,
    rows,
    total,
    hasMore,
    loadingMore,
    failure,
    action,
    from,
    to,
    actor,
    actorQuery,
    actorMatches,
    actorSearching,
    filtered: hasFilters({ actorId: actor?.id ?? null, action, from, to }),
    setAction,
    setFrom,
    setTo,
    setActorQuery,
    chooseActor,
    clearActor,
    clearFilters,
    loadMore,
    reload,
  };
}
