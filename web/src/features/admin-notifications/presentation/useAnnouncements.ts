'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import type { AnnouncementsRepository } from '../data/announcements-repository.ts';
import { AnnouncementsError } from '../data/announcements-repository.ts';
import type {
  AnnouncementDraft,
  AnnouncementFailure,
  Reach,
  SendOutcome,
  SentAnnouncement,
} from '../domain/announcement.ts';

export interface AnnouncementsState {
  reach: Reach | null;
  sent: SentAnnouncement[];
  loading: boolean;
  busy: boolean;
  error: AnnouncementFailure | null;
  /** A call-back that came too late: the push had already gone. */
  notice: 'already_gone' | null;
  /** What the last send answered: written, refused, or waiting on a confirmation. */
  outcome: SendOutcome | null;
  reload: () => void;
  send: (draft: AnnouncementDraft, confirmed: boolean) => Promise<void>;
  cancel: (id: string) => Promise<void>;
  dismissOutcome: () => void;
}

/**
 * The composer's logic. Every number on the screen comes from the server: the
 * reach is asked for, never counted here, and a send is only ever the server's
 * answer. The screen renders this and forwards taps (rule 1).
 */
export function useAnnouncements(repository: AnnouncementsRepository | null): AnnouncementsState {
  const [reach, setReach] = useState<Reach | null>(null);
  const [sent, setSent] = useState<SentAnnouncement[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<AnnouncementFailure | null>(null);
  const [notice, setNotice] = useState<'already_gone' | null>(null);
  const [outcome, setOutcome] = useState<SendOutcome | null>(null);
  const [tick, setTick] = useState(0);

  const reload = useCallback(() => setTick((n) => n + 1), []);
  const dismissOutcome = useCallback(() => setOutcome(null), []);

  useEffect(() => {
    if (!repository) {
      setLoading(false);
      setError('failed');
      return;
    }
    let live = true;
    setLoading(true);
    Promise.all([repository.reach(), repository.sent()])
      .then(([nextReach, nextSent]) => {
        if (!live) return;
        setReach(nextReach);
        setSent(nextSent);
        setError(null);
      })
      .catch((e: unknown) => {
        if (!live) return;
        setError(e instanceof AnnouncementsError ? e.code : 'failed');
      })
      .finally(() => {
        if (live) setLoading(false);
      });
    return () => {
      live = false;
    };
  }, [repository, tick]);

  const send = useCallback(
    async (draft: AnnouncementDraft, confirmed: boolean) => {
      if (!repository) return;
      setBusy(true);
      setError(null);
      setNotice(null);
      try {
        const answer = await repository.send(draft, confirmed);
        setOutcome(answer);
        if (answer.announcementId || answer.refused) reload();
      } catch (e: unknown) {
        setError(e instanceof AnnouncementsError ? e.code : 'failed');
      } finally {
        setBusy(false);
      }
    },
    [repository, reload],
  );

  const cancel = useCallback(
    async (id: string) => {
      if (!repository) return;
      setBusy(true);
      try {
        const answer = await repository.cancel(id);
        setNotice(answer.canceled ? null : 'already_gone');
        reload();
      } catch (e: unknown) {
        setError(e instanceof AnnouncementsError ? e.code : 'failed');
      } finally {
        setBusy(false);
      }
    },
    [repository, reload],
  );

  return useMemo(
    () => ({
      reach, sent, loading, busy, error, notice, outcome, reload, send, cancel, dismissOutcome,
    }),
    [reach, sent, loading, busy, error, notice, outcome, reload, send, cancel, dismissOutcome],
  );
}
