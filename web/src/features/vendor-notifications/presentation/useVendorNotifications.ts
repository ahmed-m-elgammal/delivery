'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { notificationsRepository } from '../data';
import {
  EMPTY_FEED,
  markSeen as applySeen,
  unseenIds,
  type NotificationFeed,
} from '../domain/notification';

export interface VendorNotificationsState {
  feed: NotificationFeed;
  /** The rows this person has not seen yet, newest first. */
  unseen: string[];
  /** The id of a row that just arrived, for the page's chime. Never a re-read. */
  arrivalId: string | null;
  /** Marks rows seen: the badge clears, the rows stay in the list. */
  markSeen: (ids: string[]) => void;
  /** The live feed dropped: the list may be missing something. */
  stale: boolean;
}

/**
 * The vendor's notification feed: one read when the screen opens, then the live
 * channel. The badge is the server's unread count, so a refresh, a second device
 * or a closed tab cannot lose it: what the shop has not seen is a column in the
 * database, not a toast in memory.
 *
 * The tab title carries the count too, because a shop that has the dashboard
 * open behind another window still needs to see that an order came in.
 */
export function useVendorNotifications(branchId: string): VendorNotificationsState {
  const [feed, setFeed] = useState<NotificationFeed>(EMPTY_FEED);
  const [arrivalId, setArrivalId] = useState<string | null>(null);
  const [stale, setStale] = useState(false);
  const baseTitle = useRef<string | null>(null);

  useEffect(() => {
    if (!branchId) return undefined;
    setStale(false);
    const unsubscribe = notificationsRepository.subscribe(branchId, {
      onFeed: setFeed,
      onArrival: setArrivalId,
      onConnectionChange: (state) => setStale(state !== 'live'),
    });
    return unsubscribe;
  }, [branchId]);

  const unseen = useMemo(() => unseenIds(feed), [feed]);

  const markSeen = useCallback((ids: string[]) => {
    if (ids.length === 0) return;
    setFeed((current) => applySeen(current, ids, new Date().toISOString()));
    void notificationsRepository.markSeen(ids).catch(() => {
      // the next read puts the truth back; a badge that clears early is the
      // lesser fault than a write that throws into the screen
    });
  }, []);

  useEffect(() => {
    if (typeof document === 'undefined') return undefined;
    if (baseTitle.current === null) baseTitle.current = document.title;
    const base = baseTitle.current;
    document.title = feed.unread > 0 ? `(${feed.unread}) ${base}` : base;
    return () => {
      document.title = base;
    };
  }, [feed.unread]);

  return { feed, unseen, arrivalId, markSeen, stale };
}
