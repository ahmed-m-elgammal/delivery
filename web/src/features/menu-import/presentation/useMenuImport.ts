'use client';

import { useCallback, useMemo, useState } from 'react';
import { parseDelimited } from '../domain/csv';
import { previewImport, type ImportPreview } from '../domain/importRows';
import { templateCsv } from '../domain/template';
import { importWritesToBackend, menuImportRepository } from '../data';
import { ImportWriteError, type ImportWriteFailure } from '../data/menu-import-repository';

export type ImportStep = 'input' | 'preview' | 'done';

export interface MenuImportState {
  step: ImportStep;
  text: string;
  fileName: string | null;
  preview: ImportPreview | null;
  /** Items queued for approval (or counted locally in a demo build); set only after confirm. */
  importedCount: number;
  /** Items left out because the same name and category is already queued or live. */
  alreadyThereCount: number;
  /** True when the items really went to the approval queue, false for the local demo check. */
  sentForApproval: boolean;
  submitting: boolean;
  /** Why the last confirm failed; nothing was written when this is set. */
  writeError: ImportWriteFailure | null;
  setText: (text: string) => void;
  chooseFile: (file: File) => Promise<void>;
  check: () => void;
  confirm: () => Promise<void>;
  back: () => void;
  startOver: () => void;
  downloadTemplate: () => void;
}

/**
 * Spreadsheet import state: paste or upload, check, confirm. Checking only
 * reads the text; nothing is sent until confirm. Confirm queues each item for
 * admin approval in one all-or-nothing request, and the screen says "sent for
 * approval", never "live". A build without a backend only counts, and says so.
 */
export function useMenuImport(): MenuImportState {
  const [step, setStep] = useState<ImportStep>('input');
  const [text, setTextState] = useState('');
  const [fileName, setFileName] = useState<string | null>(null);
  const [preview, setPreview] = useState<ImportPreview | null>(null);
  const [importedCount, setImportedCount] = useState(0);
  const [alreadyThereCount, setAlreadyThereCount] = useState(0);
  const [submitting, setSubmitting] = useState(false);
  const [writeError, setWriteError] = useState<ImportWriteFailure | null>(null);

  const setText = useCallback((next: string) => {
    setTextState(next);
    setFileName(null);
  }, []);

  const chooseFile = useCallback(async (file: File) => {
    setTextState(await file.text());
    setFileName(file.name);
  }, []);

  const check = useCallback(() => {
    setPreview(previewImport(parseDelimited(text)));
    setStep('preview');
  }, [text]);

  const confirm = useCallback(async () => {
    if (!preview || submitting) return;
    setSubmitting(true);
    setWriteError(null);
    try {
      const result = await menuImportRepository.submit(preview.products);
      setImportedCount(result.sent);
      setAlreadyThereCount(result.alreadyThere);
      setStep('done');
    } catch (error) {
      setWriteError(error instanceof ImportWriteError ? error.code : 'failed');
    } finally {
      setSubmitting(false);
    }
  }, [preview, submitting]);

  const startOver = useCallback(() => {
    setTextState('');
    setFileName(null);
    setPreview(null);
    setImportedCount(0);
    setAlreadyThereCount(0);
    setWriteError(null);
    setStep('input');
  }, []);

  const downloadTemplate = useCallback(() => {
    const blob = new Blob([templateCsv()], { type: 'text/csv;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = 'marketak-menu-template.csv';
    link.click();
    // let the browser start the download before the address is released
    setTimeout(() => URL.revokeObjectURL(url), 0);
  }, []);

  return useMemo(
    () => ({
      step,
      text,
      fileName,
      preview,
      importedCount,
      alreadyThereCount,
      sentForApproval: importWritesToBackend,
      submitting,
      writeError,
      setText,
      chooseFile,
      check,
      confirm,
      back: () => {
        setWriteError(null);
        setStep('input');
      },
      startOver,
      downloadTemplate,
    }),
    [step, text, fileName, preview, importedCount, alreadyThereCount, submitting, writeError, setText, chooseFile, check, confirm, startOver, downloadTemplate],
  );
}
