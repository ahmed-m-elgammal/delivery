'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure, isNotAllowed } from '@/components/ui/stale-state';
import { adminAdminsRepository } from '../data';
import {
  AdminsError,
  validateInvite,
  type AdminFailure,
  type AdminRow,
  type InviteOutcome,
} from '../domain/admins';

/** The question the screen asks before it promotes an account that already exists. */
export type PendingConfirm = Extract<InviteOutcome, { kind: 'confirm' }>;

export interface AdminAdminsState {
  status: 'loading' | 'error' | 'ready';
  /** A refresh failed while the list is on screen. */
  stale: boolean;
  /** The list failed because this session is not an admin's: retrying cannot help. */
  refused: boolean;
  admins: AdminRow[];
  reload: () => void;
  /** The last action's failure, or null. */
  failure: AdminFailure | null;
  working: boolean;
  /** The last invite that landed, so the screen can say what happened. */
  invited: Extract<InviteOutcome, { kind: 'granted' }> | null;
  /** Set when the address already belongs to a login: nothing is written until Confirm. */
  confirm: PendingConfirm | null;
  invite: (email: string) => Promise<boolean>;
  confirmInvite: () => Promise<boolean>;
  cancelConfirm: () => void;
}

/**
 * All admins-screen logic; the view renders it. `enabled` is false in a build
 * whose project has no invite function: the screen then renders the demo list
 * instead, so there is nothing to read and nothing to write.
 */
export function useAdminAdmins(enabled = true): AdminAdminsState {
  const [admins, setAdmins] = useState<AdminRow[]>([]);
  const [status, setStatus] = useState<AdminAdminsState['status']>('loading');
  const [reloadKey, setReloadKey] = useState(0);
  const [failure, setFailure] = useState<AdminFailure | null>(null);
  const [invited, setInvited] = useState<AdminAdminsState['invited']>(null);
  const [confirm, setConfirm] = useState<PendingConfirm | null>(null);
  const [stale, setStale] = useState(false);
  const [refused, setRefused] = useState(false);
  const [working, setWorking] = useState(false);
  // one call at a time: a double tap on Send must not send two invites
  const inFlight = useRef(false);
  const listShown = useRef(false);
  listShown.current = admins.length > 0;
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    if (!enabled) return;
    let cancelled = false;
    if (!listShown.current) setStatus('loading');
    adminAdminsRepository
      .list()
      .then((rows) => {
        if (cancelled) return;
        setAdmins(rows);
        setStatus('ready');
        setStale(false);
        setRefused(false);
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        // the repository throws its own code, so ask that, not the raw one: a
        // revoked admin must not be told to check the connection and retry
        const refusedNow =
          isNotAllowed(error) || (error instanceof AdminsError && error.code === 'notAllowed');
        const next = afterFailure(listShown.current, refusedNow ? 'notAllowed' : 'failed');
        setStatus(next.status);
        setStale(next.stale);
        setRefused(refusedNow);
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey, enabled]);

  /** Run one write, then reload so the screen shows what the database holds. */
  const run = useCallback(
    async (email: string, confirmUserId?: string): Promise<boolean> => {
      if (inFlight.current) return false;
      inFlight.current = true;
      setInvited(null);
      setFailure(null);
      setWorking(true);
      try {
        const outcome = await adminAdminsRepository.invite(email, confirmUserId);
        if (outcome.kind === 'confirm') {
          setConfirm(outcome);
          return false;
        }
        setConfirm(null);
        setInvited(outcome);
        setReloadKey((key) => key + 1);
        return true;
      } catch (error) {
        const code = error instanceof AdminsError ? error.code : 'failed';
        setFailure(code);
        // a dead end: the account this question was about is gone or has moved,
        // so the question itself is stale
        if (code === 'changed' || code === 'noLogin' || code === 'neverSignedIn') {
          setConfirm(null);
        }
        return false;
      } finally {
        inFlight.current = false;
        setWorking(false);
      }
    },
    [],
  );

  const invite = useCallback(
    async (email: string) => {
      const invalid = validateInvite(email);
      if (invalid) {
        // a new attempt clears the last answer, so a refusal never sits under a
        // sentence about the invite that landed before it
        setInvited(null);
        setConfirm(null);
        setFailure(invalid);
        return false;
      }
      return run(email);
    },
    [run],
  );

  const confirmInvite = useCallback(async () => {
    if (!confirm) return false;
    return run(confirm.email, confirm.userId);
  }, [confirm, run]);

  const cancelConfirm = useCallback(() => {
    setConfirm(null);
    setFailure(null);
  }, []);

  return {
    status,
    stale,
    refused,
    admins,
    reload,
    failure,
    working,
    invited,
    confirm,
    invite,
    confirmInvite,
    cancelConfirm,
  };
}
