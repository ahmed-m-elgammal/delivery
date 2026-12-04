'use client';

import { useCallback, useMemo, useState } from 'react';
import { parseDelimited } from '../domain/csv';
import { previewImport, type ImportPreview } from '../domain/importRows';
import { templateCsv } from '../domain/template';

export type ImportStep = 'input' | 'preview' | 'done';

export interface MenuImportState {
  step: ImportStep;
  text: string;
  fileName: string | null;
  preview: ImportPreview | null;
  /** Items the vendor confirmed; set only after the confirm button. */
  importedCount: number;
  setText: (text: string) => void;
  chooseFile: (file: File) => Promise<void>;
  check: () => void;
  confirm: () => void;
  back: () => void;
  startOver: () => void;
  downloadTemplate: () => void;
}

/**
 * Spreadsheet import state: paste or upload, check, confirm. Checking only
 * reads the text; the menu is untouched until confirm. Until the menu API is
 * wired, confirm records the count and the screen says so, it does not claim
 * the items are live.
 */
export function useMenuImport(): MenuImportState {
  const [step, setStep] = useState<ImportStep>('input');
  const [text, setTextState] = useState('');
  const [fileName, setFileName] = useState<string | null>(null);
  const [preview, setPreview] = useState<ImportPreview | null>(null);
  const [importedCount, setImportedCount] = useState(0);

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

  const confirm = useCallback(() => {
    setImportedCount(preview?.products.length ?? 0);
    setStep('done');
  }, [preview]);

  const startOver = useCallback(() => {
    setTextState('');
    setFileName(null);
    setPreview(null);
    setImportedCount(0);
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
      setText,
      chooseFile,
      check,
      confirm,
      back: () => setStep('input'),
      startOver,
      downloadTemplate,
    }),
    [step, text, fileName, preview, importedCount, setText, chooseFile, check, confirm, startOver, downloadTemplate],
  );
}
