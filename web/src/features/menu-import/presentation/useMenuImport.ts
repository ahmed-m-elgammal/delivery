'use client';

import { useCallback, useMemo, useState } from 'react';
import { parseDelimited } from '../domain/csv';
import { previewImport, type ImportPreview } from '../domain/importRows';
import { previewNameSheet, REFUSED, type NameSheetPreview, type NameUpdatePlan } from '../domain/nameUpdates';
import { nameTemplateCsv, templateCsv } from '../domain/template';
import { importWritesToBackend, menuImportRepository } from '../data';
import { ImportWriteError, type ImportWriteFailure } from '../data/menu-import-repository';

export type ImportStep = 'input' | 'preview' | 'done';

/**
 * What the sheet does: add items that are not there yet, or fill in the Arabic
 * name on items that already are. The second mode writes onto live items, so it
 * has its own classification and never touches the create pass.
 */
export type ImportMode = 'create' | 'names';

export interface MenuImportState {
  step: ImportStep;
  mode: ImportMode;
  text: string;
  fileName: string | null;
  preview: ImportPreview | null;
  /** The checked name sheet, in update mode. */
  nameSheet: NameSheetPreview | null;
  /** What update mode would do, row by row, against the shop as it is now. */
  namePlan: NameUpdatePlan | null;
  /** True while update mode is reading the shop's items. */
  checking: boolean;
  /** Off by default: the only way an existing Arabic name is replaced. */
  replaceExisting: boolean;
  /** Items queued for approval (or counted locally in a demo build); set only after confirm. */
  importedCount: number;
  /** Items left out because the same name and category is already queued or live. */
  alreadyThereCount: number;
  /** Name-sheet rows the last run refused, each named on screen with its reason. */
  refusedCount: number;
  /** True when the items really went to the approval queue, false for the local demo check. */
  sentForApproval: boolean;
  submitting: boolean;
  /** Why the last confirm failed; nothing was written when this is set. */
  writeError: ImportWriteFailure | null;
  setText: (text: string) => void;
  setMode: (mode: ImportMode) => void;
  setReplaceExisting: (value: boolean) => void;
  chooseFile: (file: File) => Promise<void>;
  check: () => Promise<void>;
  confirm: () => Promise<void>;
  back: () => void;
  startOver: () => void;
  downloadTemplate: () => void;
  downloadNameTemplate: () => void;
}

/**
 * Spreadsheet import state: paste or upload, check, confirm. Checking only
 * reads the text (and, in update mode, the shop's own items); nothing is sent
 * until confirm. Confirm queues each item for admin approval in one
 * all-or-nothing request, and the screen says "sent for approval", never "live".
 * A build without a backend only counts, and says so.
 */
export function useMenuImport(): MenuImportState {
  const [step, setStep] = useState<ImportStep>('input');
  const [mode, setModeState] = useState<ImportMode>('create');
  const [text, setTextState] = useState('');
  const [fileName, setFileName] = useState<string | null>(null);
  const [preview, setPreview] = useState<ImportPreview | null>(null);
  const [nameSheet, setNameSheet] = useState<NameSheetPreview | null>(null);
  const [namePlan, setNamePlan] = useState<NameUpdatePlan | null>(null);
  const [checking, setChecking] = useState(false);
  const [replaceExisting, setReplace] = useState(false);
  const [importedCount, setImportedCount] = useState(0);
  const [alreadyThereCount, setAlreadyThereCount] = useState(0);
  const [refusedCount, setRefusedCount] = useState(0);
  const [submitting, setSubmitting] = useState(false);
  const [writeError, setWriteError] = useState<ImportWriteFailure | null>(null);

  const setText = useCallback((next: string) => {
    setTextState(next);
    setFileName(null);
  }, []);

  const setMode = useCallback((next: ImportMode) => {
    setModeState(next);
    setWriteError(null);
    setPreview(null);
    setNameSheet(null);
    setNamePlan(null);
  }, []);

  const chooseFile = useCallback(async (file: File) => {
    setTextState(await file.text());
    setFileName(file.name);
  }, []);

  /** Reads the shop's items and works out what the sheet would do. Nothing is written. */
  const readShop = useCallback(
    async (sheet: NameSheetPreview, replace: boolean) => {
      if (!sheet.headerOk || sheet.rows.length === 0) {
        setNamePlan(null);
        return;
      }
      setChecking(true);
      setWriteError(null);
      try {
        setNamePlan(await menuImportRepository.planNameUpdates(sheet.rows, replace));
      } catch (error) {
        setNamePlan(null);
        setWriteError(error instanceof ImportWriteError ? error.code : 'failed');
      } finally {
        setChecking(false);
      }
    },
    [],
  );

  const setReplaceExisting = useCallback(
    (value: boolean) => {
      setReplace(value);
      if (nameSheet) void readShop(nameSheet, value);
    },
    [nameSheet, readShop],
  );

  const check = useCallback(async () => {
    if (mode === 'create') {
      setPreview(previewImport(parseDelimited(text)));
      setStep('preview');
      return;
    }
    const sheet = previewNameSheet(parseDelimited(text));
    setNameSheet(sheet);
    setStep('preview');
    await readShop(sheet, replaceExisting);
  }, [mode, text, replaceExisting, readShop]);

  const confirm = useCallback(async () => {
    if (submitting) return;
    setSubmitting(true);
    setWriteError(null);
    try {
      if (mode === 'names') {
        if (!nameSheet) return;
        const result = await menuImportRepository.submitNameUpdates(nameSheet.rows, replaceExisting);
        setImportedCount(result.sent);
        setNamePlan(result.plan);
        setRefusedCount(result.plan.rows.filter((row) => REFUSED.includes(row.status)).length);
      } else {
        if (!preview) return;
        const result = await menuImportRepository.submit(preview.products);
        setImportedCount(result.sent);
        setAlreadyThereCount(result.alreadyThere);
      }
      setStep('done');
    } catch (error) {
      setWriteError(error instanceof ImportWriteError ? error.code : 'failed');
    } finally {
      setSubmitting(false);
    }
  }, [mode, nameSheet, preview, replaceExisting, submitting]);

  const startOver = useCallback(() => {
    setTextState('');
    setFileName(null);
    setPreview(null);
    setNameSheet(null);
    setNamePlan(null);
    setImportedCount(0);
    setAlreadyThereCount(0);
    setRefusedCount(0);
    setWriteError(null);
    setStep('input');
  }, []);

  const download = useCallback((csv: string, fileName: string) => {
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = fileName;
    link.click();
    // let the browser start the download before the address is released
    setTimeout(() => URL.revokeObjectURL(url), 0);
  }, []);

  const downloadTemplate = useCallback(() => download(templateCsv(), 'marketak-menu-template.csv'), [download]);
  const downloadNameTemplate = useCallback(
    () => download(nameTemplateCsv(), 'marketak-arabic-names-template.csv'),
    [download],
  );

  return useMemo(
    () => ({
      step,
      mode,
      text,
      fileName,
      preview,
      nameSheet,
      namePlan,
      checking,
      replaceExisting,
      importedCount,
      alreadyThereCount,
      refusedCount,
      sentForApproval: importWritesToBackend,
      submitting,
      writeError,
      setText,
      setMode,
      setReplaceExisting,
      chooseFile,
      check,
      confirm,
      back: () => {
        setWriteError(null);
        setStep('input');
      },
      startOver,
      downloadTemplate,
      downloadNameTemplate,
    }),
    [
      step,
      mode,
      text,
      fileName,
      preview,
      nameSheet,
      namePlan,
      checking,
      replaceExisting,
      importedCount,
      alreadyThereCount,
      refusedCount,
      submitting,
      writeError,
      setText,
      setMode,
      setReplaceExisting,
      chooseFile,
      check,
      confirm,
      startOver,
      downloadTemplate,
      downloadNameTemplate,
    ],
  );
}
