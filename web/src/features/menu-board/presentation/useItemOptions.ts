'use client';

import { useCallback, useEffect, useState } from 'react';
import { MenuError, menuRepository } from '@/features/menu/data';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import type { ItemOptionGroup } from '@/features/menu/domain/itemOptions';
import {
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
export type OptionsOutcome = 'queued' | 'failed' | 'alreadyPending' | 'notAllowed' | 'noChange' | null;

export interface ItemOptionsState {
  status: OptionsStatus;
  /** The item's choices as they are live now, so the form can say what it changed. */
  live: ItemOptionGroup[];
  groups: OptionGroupDraft[];
  /** The problems of the last send attempt, cleared as soon as a field changes. */
  problems: OptionProblem[];
  outcome: OptionsOutcome;
  busy: boolean;
  retry: () => void;
  addGroup: () => void;
  removeGroup: (key: string) => void;
  changeGroup: (key: string, change: (draft: OptionGroupDraft) => OptionGroupDraft) => void;
  moveGroup: (key: string, step: -1 | 1) => void;
  addOption: (groupKey: string) => void;
  removeOption: (groupKey: string, optionKey: string) => void;
  changeOption: (groupKey: string, optionKey: string, change: (draft: OptionDraft) => OptionDraft) => void;
  moveOption: (groupKey: string, optionKey: string, step: -1 | 1) => void;
  submit: () => void;
}

/** Swap one row with its neighbour, if there is one in that direction. */
function moved<T>(rows: T[], index: number, step: -1 | 1): T[] {
  const to = index + step;
  if (index < 0 || to < 0 || to >= rows.length) return rows;
  const next = [...rows];
  const held = next[index] as T;
  next[index] = next[to] as T;
  next[to] = held;
  return next;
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
  const [reloadKey, setReloadKey] = useState(0);

  const load = useCallback(async () => {
    setStatus('loading');
    try {
      const current = await menuRepository.itemOptions(itemId);
      setLive(current);
      setGroups(optionDrafts(current));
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

  const moveGroup = useCallback(
    (key: string, step: -1 | 1) => {
      clearVerdict();
      setGroups((current) => moved(current, current.findIndex((group) => group.key === key), step));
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

  const moveOption = useCallback(
    (groupKey: string, optionKey: string, step: -1 | 1) => {
      clearVerdict();
      setGroups((current) =>
        current.map((group) =>
          group.key === groupKey
            ? { ...group, options: moved(group.options, group.options.findIndex((option) => option.key === optionKey), step) }
            : group,
        ),
      );
    },
    [clearVerdict],
  );

  const submit = useCallback(() => {
    if (busy) return;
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
        await menuRepository.submitItemOptions(itemId, payload);
        setOutcome('queued');
        onQueued();
      } catch (error) {
        const code = error instanceof MenuError ? error.code : 'failed';
        setOutcome(code === 'alreadyPending' ? 'alreadyPending' : code === 'notAllowed' ? 'notAllowed' : 'failed');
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
    retry: () => setReloadKey((key) => key + 1),
    addGroup,
    removeGroup,
    changeGroup,
    moveGroup,
    addOption,
    removeOption,
    changeOption,
    moveOption,
    submit,
  };
}
