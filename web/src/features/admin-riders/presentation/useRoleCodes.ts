'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { failureFromUnknown, type MoneyFailure } from '../../admin-money/domain/money-error';
import { ridersRepository } from '../data';
import { createCodeProblem, expiryFromDays, type RoleCode } from '../domain/role-codes';

export interface RoleCodesState {
  status: 'loading' | 'error' | 'ready';
  codes: RoleCode[];
  /** The code being revoked right now; one change at a time. */
  busyId: string | null;
  creating: boolean;
  error: MoneyFailure | null;
  /** Null when the form was accepted; the field that is wrong otherwise. */
  create: (uses: string, days: string, note: string) => Promise<'uses' | 'days' | MoneyFailure | null>;
  revoke: (id: string) => Promise<void>;
  reload: () => void;
}

/** The access codes card's logic: read, make one, revoke one. */
export function useRoleCodes(): RoleCodesState {
  const [codes, setCodes] = useState<RoleCode[]>([]);
  const [status, setStatus] = useState<RoleCodesState['status']>('loading');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);
  const [error, setError] = useState<MoneyFailure | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);
  /** Whether the card holds rows, so a failed refresh keeps them instead of blanking. */
  const shown = useRef(false);
  shown.current = codes.length > 0;

  useEffect(() => {
    let cancelled = false;
    if (!shown.current) setStatus('loading');
    ridersRepository
      .codes()
      .then((list) => {
        if (cancelled) return;
        setCodes(list);
        setStatus('ready');
      })
      .catch(() => {
        if (cancelled) return;
        setStatus(afterFailure(shown.current, 'failed').status);
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const create = useCallback(
    async (uses: string, days: string, note: string) => {
      const problem = createCodeProblem(uses, days);
      if (problem) return problem;
      setCreating(true);
      setError(null);
      try {
        await ridersRepository.createCode(
          Number(uses.trim()),
          expiryFromDays(Number(days.trim()), new Date()),
          note,
        );
        setCreating(false);
        reload();
        return null;
      } catch (failure) {
        const reason = failureFromUnknown(failure);
        setError(reason);
        setCreating(false);
        return reason;
      }
    },
    [reload],
  );

  const revoke = useCallback(
    async (id: string) => {
      setBusyId(id);
      setError(null);
      try {
        await ridersRepository.revokeCode(id);
        reload();
      } catch (failure) {
        setError(failureFromUnknown(failure));
      }
      setBusyId(null);
    },
    [reload],
  );

  return { status, codes, busyId, creating, error, create, revoke, reload };
}
