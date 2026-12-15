'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure, isNotAllowed } from '@/components/ui/stale-state';
import { adminAdminsRepository } from '../data';
import {
  AdminsError,
  validateInvite,
  type AdminFailure,
  type AdminRow,
} from '../domain/admins';
import type { InviteResult } from '../domain/admins-repository';

export interface AdminAdminsState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while the list is on screen. */
  stale: boolean;
  admins: AdminRow[];
  reload: () => void;
  /** The last action's failure, or null. */
  failure: AdminFailure | null;
  working: boolean;
  /** The last invite that landed, so the screen can say what happened. */
  invited: InviteResult | null;
  invite: (email: string) => Promise<boolean>;
}

/** All admins-screen logic; the view renders it. */
export function useAdminAdmins(): AdminAdminsState {
  const [admins, setAdmins] = useState<AdminRow[]>([]);
  const [status, setStatus] = useState<AdminAdminsState['status']>('loading');
  const [reloadKey, setReloadKey] = useState(0);
  const [failure, setFailure] = useState<AdminFailure | null>(null);
  const [invited, setInvited] = useState<InviteResult | null>(null);
  const [stale, setStale] = useState(false);
  const [working, setWorking] = useState(false);
  const listShown = useRef(false);
  listShown.current = admins.length > 0;
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    if (!listShown.current) setStatus('loading');
    adminAdminsRepository
      .list()
      .then((rows) => {
        if (cancelled) return;
        setAdmins(rows);
        setStatus('ready');
        setStale(false);
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        const next = afterFailure(listShown.current, isNotAllowed(error) ? 'notAllowed' : 'failed');
        setStatus(next.status);
        setStale(next.stale);
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const invite = useCallback(async (email: string) => {
    // a new attempt clears the last answer, so a refusal never sits under a
    // sentence about the invite that landed before it
    setInvited(null);
    const invalid = validateInvite(email);
    if (invalid) {
      setFailure(invalid);
      return false;
    }
    setWorking(true);
    setFailure(null);
    try {
      const result = await adminAdminsRepository.invite(email);
      setInvited(result);
      // the list is the proof: reload it so the new admin is on the screen
      setReloadKey((key) => key + 1);
      return true;
    } catch (error) {
      setFailure(error instanceof AdminsError ? error.code : 'failed');
      return false;
    } finally {
      setWorking(false);
    }
  }, []);

  return { status, stale, admins, reload, failure, working, invited, invite };
}
