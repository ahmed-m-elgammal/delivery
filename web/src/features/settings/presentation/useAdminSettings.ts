'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { settingsRepository } from '../data';
import {
  definitionsFor,
  type SettingDefinition,
  type SettingGroup,
  type SettingValue,
} from '../domain/setting-definitions';
import type { SettingHistoryEntry, SettingsFailure } from '../domain/settings-repository';
import { SettingsError } from '../domain/settings-repository';
import { parseDraft, sameValue, toDraft, type DraftError, type SettingDraft } from '../domain/setting-values';

/** One tab of the screen: a settings group, or the change history. */
export type SettingsTab = SettingGroup | 'history';

export interface CardNotice {
  kind: 'saved' | 'error';
  failure?: SettingsFailure;
  /** The setting the server named, for an invalid value. */
  key?: string;
}

export interface AdminSettingsState {
  status: 'loading' | 'error' | 'ready';
  draftFor: (def: SettingDefinition) => SettingDraft;
  /** Live error for a field the admin has changed; null when it is fine or untouched. */
  errorFor: (def: SettingDefinition) => DraftError | null;
  isDirty: (group: SettingGroup) => boolean;
  canSave: (group: SettingGroup) => boolean;
  isSaving: (group: SettingGroup) => boolean;
  noticeFor: (group: SettingGroup) => CardNotice | null;
  history: SettingHistoryEntry[];
  tab: SettingsTab;
  setTab: (tab: SettingsTab) => void;
  setDraft: (def: SettingDefinition, draft: SettingDraft) => void;
  save: (group: SettingGroup) => void;
  discard: (group: SettingGroup) => void;
  reload: () => void;
}

/** All settings-screen logic: drafts per field, one atomic save per card. The view renders it. */
export function useAdminSettings(): AdminSettingsState {
  const [saved, setSaved] = useState<Record<string, SettingValue>>({});
  const [drafts, setDrafts] = useState<Record<string, SettingDraft>>({});
  const [history, setHistory] = useState<SettingHistoryEntry[]>([]);
  const [status, setStatus] = useState<AdminSettingsState['status']>('loading');
  const [saving, setSaving] = useState<SettingGroup | null>(null);
  const [notices, setNotices] = useState<Partial<Record<SettingGroup, CardNotice>>>({});
  const [tab, setTab] = useState<SettingsTab>('flags');
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    setStatus('loading');
    Promise.all([settingsRepository.load(), settingsRepository.history().catch(() => [])])
      .then(([values, entries]) => {
        if (cancelled) return;
        setSaved(values);
        setHistory(entries);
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

  const draftFor = useCallback(
    (def: SettingDefinition): SettingDraft => drafts[def.key] ?? toDraft(def, saved[def.key]),
    [drafts, saved],
  );

  /** The parsed changes of one card: only fields that differ from what is saved. */
  const changesFor = useCallback(
    (group: SettingGroup) => {
      const changes: Record<string, SettingValue> = {};
      let invalid = false;
      for (const def of definitionsFor(group)) {
        if (!(def.key in drafts)) continue;
        const parsed = parseDraft(def, drafts[def.key]);
        if (!parsed.ok) {
          invalid = true;
        } else if (!sameValue(parsed.value, saved[def.key])) {
          changes[def.key] = parsed.value;
        }
      }
      return { changes, invalid };
    },
    [drafts, saved],
  );

  const errorFor = useCallback(
    (def: SettingDefinition): DraftError | null => {
      if (!(def.key in drafts)) return null;
      const parsed = parseDraft(def, drafts[def.key]);
      return parsed.ok ? null : parsed.error;
    },
    [drafts],
  );

  const setDraft = useCallback((def: SettingDefinition, draft: SettingDraft) => {
    setDrafts((current) => ({ ...current, [def.key]: draft }));
    setNotices((current) => ({ ...current, [def.group]: undefined }));
  }, []);

  const discard = useCallback((group: SettingGroup) => {
    const keys = new Set(definitionsFor(group).map((def) => def.key));
    setDrafts((current) => Object.fromEntries(Object.entries(current).filter(([key]) => !keys.has(key))));
    setNotices((current) => ({ ...current, [group]: undefined }));
  }, []);

  const save = useCallback(
    (group: SettingGroup) => {
      const { changes, invalid } = changesFor(group);
      if (invalid || Object.keys(changes).length === 0) return;
      setSaving(group);
      settingsRepository
        .save(changes)
        .then(async () => {
          const [values, entries] = await Promise.all([
            settingsRepository.load(),
            settingsRepository.history().catch(() => null),
          ]);
          setSaved(values);
          if (entries) setHistory(entries);
          discard(group);
          setNotices((current) => ({ ...current, [group]: { kind: 'saved' } }));
        })
        .catch((error: unknown) => {
          const failure = error instanceof SettingsError ? error : new SettingsError('failed');
          setNotices((current) => ({
            ...current,
            [group]: { kind: 'error', failure: failure.code, key: failure.key ?? undefined },
          }));
        })
        .finally(() => setSaving(null));
    },
    [changesFor, discard],
  );

  const view = useMemo(
    () => ({
      isDirty: (group: SettingGroup) =>
        definitionsFor(group).some((def) => {
          if (!(def.key in drafts)) return false;
          const parsed = parseDraft(def, drafts[def.key]);
          return !parsed.ok || !sameValue(parsed.value, saved[def.key]);
        }),
      canSave: (group: SettingGroup) => {
        const { changes, invalid } = changesFor(group);
        return !invalid && Object.keys(changes).length > 0 && saving === null;
      },
    }),
    [drafts, saved, saving, changesFor],
  );

  return {
    status,
    draftFor,
    errorFor,
    isDirty: view.isDirty,
    canSave: view.canSave,
    isSaving: (group) => saving === group,
    noticeFor: (group) => notices[group] ?? null,
    history,
    tab,
    setTab,
    setDraft,
    save,
    discard,
    reload,
  };
}
