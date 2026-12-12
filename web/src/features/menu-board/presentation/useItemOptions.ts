'use client';

import { useCallback, useEffect, useState } from 'react';
import { MenuError, menuRepository } from '@/features/menu/data';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import type { ItemOptionGroup } from '@/features/menu/domain/itemOptions';
import {
  liveGroupsPayload,
  newOptionDraft,
  newOptionGroupDraft,
  optionDrafts,
  optionsEdit,
  type OptionDraft,
  type OptionGroupDraft,
  type OptionProblem,
} from '../domain/optionDrafts';

export type OptionsStatus = 'loading' | 'ready' | 'error';

/** What came of the last send, or of the last attempt to send. */
export type OptionsOutcome =
  | 'queued'
  | 'failed'
  | 'alreadyPending'
  | 'notAllowed'
  | 'gone'
  | 'invalid'
  | 'stale'
  | 'noChange'
  | null;

export interface ItemOptionsState {
  status: OptionsStatus;
  /** The item's choices as they are live now, so the form can say what it changed. */
  live: ItemOptionGroup[];
  groups: OptionGroupDraft[];
  /** The problems of the last send attempt, cleared as soon as a field changes. */
  problems: OptionProblem[];
  outcome: OptionsOutcome;
  busy: boolean;
  /** There is work in the form that the item does not say yet. */
  dirty: boolean;
  /** The last proposal about these choices was rejected. */
  rejected: boolean;
  retry: () => void;
  addGroup: () => void;
  removeGroup: (key: string) => void;
  changeGroup: (key: string, change: (draft: OptionGroupDraft) => OptionGroupDraft) => void;
  /** Dropped one group onto another's place. */
  reorderGroup: (fromKey: string, toKey: string) => void;
  addOption: (groupKey: string) => void;
  removeOption: (groupKey: string, optionKey: string) => void;
  changeOption: (groupKey: string, optionKey: string, change: (draft: OptionDraft) => OptionDraft) => void;
  /** Dropped one option onto another's place, inside its group. */
  reorderOption: (groupKey: string, fromKey: string, toKey: string) => void;
  submit: () => void;
}

/**
 * One item's choices: what is live, what the vendor is typing, and the one send
 * that queues the whole set for approval. Nothing here writes a live row - the
 * vendor's door (0171) writes a pending item_edits row and an admin approves it,
 * exactly as a price change goes.
 *
 * The draft is not reset after a successful send: the vendor sees what they
 * sent, with the pending notice over it, and the database keeps one pending row
 * per item so a second send is refused anyway.
 */
export function useItemOptions(itemId: string, onQueued: () => void): ItemOptionsState {
  const [status, setStatus] = useState<OptionsStatus>('loading');
  const [live, setLive] = useState<ItemOptionGroup[]>([]);
  const [groups, setGroups] = useState<OptionGroupDraft[]>([]);
  const [problems, setProblems] = useState<OptionProblem[]>([]);
  const [outcome, setOutcome] = useState<OptionsOutcome>(null);
  const [busy, setBusy] = useState(false);
  const [dirty, setDirty] = useState(false);
  const [rejected, setRejected] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);

  const load = useCallback(async () => {
    setStatus('loading');
    try {
      const [current, state] = await Promise.all([
        menuRepository.itemOptions(itemId),
        menuRepository.optionsEditState(itemId),
      ]);
      setRejected(state === 'rejected');
      setLive(current);
      setGroups(optionDrafts(current));
      setDirty(false);
      setStatus('ready');
    } catch {
      setStatus('error');
    }
  }, [itemId]);

  useEffect(() => {
    void load();
  }, [load, reloadKey]);

  /** Every edit clears the last verdict: the vendor is answering the message. */
  const clearVerdict = useCallback(() => {
    setProblems([]);
    setOutcome(null);
    setDirty(true);
  }, []);

  const changeGroup = useCallback(
    (key: string, change: (draft: OptionGroupDraft) => OptionGroupDraft) => {
      clearVerdict();
      setGroups((current) => current.map((group) => (group.key === key ? change(group) : group)));
    },
    [clearVerdict],
  );

  const addGroup = useCallback(() => {
    clearVerdict();
    setGroups((current) => [...current, newOptionGroupDraft()]);
  }, [clearVerdict]);

  const removeGroup = useCallback(
    (key: string) => {
      clearVerdict();
      setGroups((current) => current.filter((group) => group.key !== key));
    },
    [clearVerdict],
  );

  const reorderGroup = useCallback(
    (fromKey: string, toKey: string) => {
      clearVerdict();
      setGroups((current) => {
        const from = current.findIndex((group) => group.key === fromKey);
        const to = current.findIndex((group) => group.key === toKey);
        if (from < 0 || to < 0 || from === to) return current;
        const next = [...current];
        const [held] = next.splice(from, 1);
        if (held) next.splice(to, 0, held);
        return next;
      });
    },
    [clearVerdict],
  );

  const changeOption = useCallback(
    (groupKey: string, optionKey: string, change: (draft: OptionDraft) => OptionDraft) => {
      clearVerdict();
      setGroups((current) =>
        current.map((group) =>
          group.key === groupKey
            ? {
                ...group,
                options: group.options.map((option) => (option.key === optionKey ? change(option) : option)),
              }
            : group,
        ),
      );
    },
    [clearVerdict],
  );

  const addOption = useCallback(
    (groupKey: string) => {
      clearVerdict();
      setGroups((current) =>
        current.map((group) =>
          group.key === groupKey ? { ...group, options: [...group.options, newOptionDraft()] } : group,
        ),
      );
    },
    [clearVerdict],
  );

  const removeOption = useCallback(
    (groupKey: string, optionKey: string) => {
      clearVerdict();
      setGroups((current) =>
        current.map((group) =>
          group.key === groupKey
            ? { ...group, options: group.options.filter((option) => option.key !== optionKey) }
            : group,
        ),
      );
    },
    [clearVerdict],
  );

  const reorderOption = useCallback(
    (groupKey: string, fromKey: string, toKey: string) => {
      clearVerdict();
      setGroups((current) =>
        current.map((group) => {
          if (group.key !== groupKey) return group;
          const from = group.options.findIndex((option) => option.key === fromKey);
          const to = group.options.findIndex((option) => option.key === toKey);
          if (from < 0 || to < 0 || from === to) return group;
          const next = [...group.options];
          const [held] = next.splice(from, 1);
          if (held) next.splice(to, 0, held);
          return { ...group, options: next };
        }),
      );
    },
    [clearVerdict],
  );

  const submit = useCallback(() => {
    if (busy) return;
    // what the form was built from, before anything is sent: another person may
    // have queued or had approved a different set while this sheet was open, and
    // sending the old set would replace theirs on approval
    const builtFrom = JSON.stringify(liveGroupsPayload(live));
    const result = optionsEdit(groups, live, parsePricePiasters);
    if (result.problems.length > 0) {
      setProblems(result.problems);
      setOutcome(null);
      return;
    }
    if (!result.groups) {
      setProblems([]);
      setOutcome('noChange');
      return;
    }
    const payload = result.groups;
    setBusy(true);
    setProblems([]);
    setOutcome(null);
    void (async () => {
      try {
        const current = await menuRepository.itemOptions(itemId);
        if (JSON.stringify(liveGroupsPayload(current)) !== builtFrom) {
          // the item moved under the form: show what is live now and let the
          // vendor decide again rather than overwrite someone else's set
          setLive(current);
          setGroups(optionDrafts(current));
          setDirty(false);
          setProblems([]);
          setOutcome('stale');
          setBusy(false);
          return;
        }
        await menuRepository.submitItemOptions(itemId, payload, liveGroupsPayload(live));
        setOutcome('queued');
        setDirty(false);
        setRejected(false);
        onQueued();
      } catch (error) {
        const code = error instanceof MenuError ? error.code : 'failed';
        setOutcome(
          code === 'alreadyPending' ||
            code === 'notAllowed' ||
            code === 'gone' ||
            code === 'invalid' ||
            code === 'stale'
            ? code
            : 'failed',
        );
      }
      setBusy(false);
    })();
  }, [busy, groups, itemId, live, onQueued]);

  return {
    status,
    live,
    groups,
    problems,
    outcome,
    busy,
    dirty,
    rejected,
    retry: () => setReloadKey((key) => key + 1),
    addGroup,
    removeGroup,
    changeGroup,
    reorderGroup,
    addOption,
    removeOption,
    changeOption,
    reorderOption,
    submit,
  };
}
