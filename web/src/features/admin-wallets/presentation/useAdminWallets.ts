'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { walletsRepository } from '../data';
import type { WalletsSnapshot } from '../domain/wallets-repository';
import { SettingsError, type SettingsFailure } from '../../settings/domain/settings-repository.ts';
import type { SettingValue } from '../../settings/domain/setting-definitions.ts';
import type { DraftError, SettingDraft } from '../../settings/domain/setting-values.ts';
import {
  cardChanges,
  draftFor,
  fieldError,
  keysOfCard,
  type WalletCard,
  type WalletKey,
  type WalletRule,
} from '../domain/wallets';

export interface CardNotice {
  kind: 'saved' | 'error';
  failure?: SettingsFailure;
  /** The setting the server named, for an invalid value. */
  key?: string;
}

export interface AdminWalletsState {
  status: 'loading' | 'error' | 'ready';
  values: Record<string, SettingValue>;
  rules: Record<string, WalletRule>;
  snapshot: WalletsSnapshot | null;
  draftFor: (item: WalletKey) => SettingDraft;
  errorFor: (item: WalletKey) => DraftError | null;
  isDirty: (card: WalletCard) => boolean;
  canSave: (card: WalletCard) => boolean;
  isSaving: (card: WalletCard) => boolean;
  noticeFor: (card: WalletCard) => CardNotice | null;
  setDraft: (item: WalletKey, draft: SettingDraft) => void;
  save: (card: WalletCard) => void;
  discard: (card: WalletCard) => void;
  reload: () => void;
}

const EMPTY: WalletsSnapshot = { values: {}, rules: {}, checkout: null };

/**
 * All the Wallets tab's logic: one draft per field, one save per card. The view
 * renders this state and forwards events (AGENTS.md rule 1).
 */
export function useAdminWallets(): AdminWalletsState {
  const [snapshot, setSnapshot] = useState<WalletsSnapshot | null>(null);
  const [drafts, setDrafts] = useState<Record<string, SettingDraft>>({});
  const [status, setStatus] = useState<AdminWalletsState['status']>('loading');
  const [saving, setSaving] = useState<WalletCard | null>(null);
  const [notices, setNotices] = useState<Partial<Record<WalletCard, CardNotice>>>({});
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    setStatus('loading');
    walletsRepository
      .load()
      .then((loaded) => {
        if (cancelled) return;
        setSnapshot(loaded);
        setDrafts({});
        setStatus('ready');
      })
      .catch(() => {
        if (!cancelled) setStatus('error');
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  const values = snapshot?.values ?? EMPTY.values;
  const rules = snapshot?.rules ?? EMPTY.rules;

  const draftOf = useCallback(
    (item: WalletKey) => draftFor(item, drafts, values, rules),
    [drafts, values, rules],
  );

  const setDraft = useCallback((item: WalletKey, draft: SettingDraft) => {
    setDrafts((current) => ({ ...current, [item.key]: draft }));
    setNotices((current) => ({ ...current, [item.card]: undefined }));
  }, []);

  const discard = useCallback((card: WalletCard) => {
    const keys = new Set(keysOfCard(card).map((item) => item.key));
    setDrafts((current) => Object.fromEntries(Object.entries(current).filter(([key]) => !keys.has(key))));
    setNotices((current) => ({ ...current, [card]: undefined }));
  }, []);

  const save = useCallback(
    (card: WalletCard) => {
      const { changes, invalid } = cardChanges(card, drafts, values, rules);
      if (invalid || Object.keys(changes).length === 0) return;
      setSaving(card);
      walletsRepository
        .save(changes)
        .then(async () => {
          const loaded = await walletsRepository.load();
          setSnapshot(loaded);
          discard(card);
          setNotices((current) => ({ ...current, [card]: { kind: 'saved' } }));
        })
        .catch((error: unknown) => {
          const failure = error instanceof SettingsError ? error : new SettingsError('failed');
          setNotices((current) => ({
            ...current,
            [card]: { kind: 'error', failure: failure.code, key: failure.key ?? undefined },
          }));
        })
        .finally(() => setSaving(null));
    },
    [drafts, values, rules, discard],
  );

  const view = useMemo(
    () => ({
      isDirty: (card: WalletCard) =>
        keysOfCard(card).some((item) => {
          if (!(item.key in drafts)) return false;
          const { changes, invalid } = cardChanges(card, { [item.key]: drafts[item.key] }, values, rules);
          return invalid || Object.keys(changes).length > 0;
        }),
      canSave: (card: WalletCard) => {
        const { changes, invalid } = cardChanges(card, drafts, values, rules);
        return !invalid && Object.keys(changes).length > 0 && saving === null;
      },
    }),
    [drafts, values, rules, saving],
  );

  return {
    status,
    values,
    rules,
    snapshot,
    draftFor: draftOf,
    errorFor: (item) => fieldError(item, drafts[item.key], rules),
    isDirty: view.isDirty,
    canSave: view.canSave,
    isSaving: (card) => saving === card,
    noticeFor: (card) => notices[card] ?? null,
    setDraft,
    save,
    discard,
    reload,
  };
}
