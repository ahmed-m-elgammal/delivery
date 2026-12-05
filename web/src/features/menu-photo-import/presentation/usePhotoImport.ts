'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { menuImportRepository } from '../../menu-import/data';
import { ImportWriteError, type ImportWriteFailure } from '../../menu-import/data/menu-import-repository';
import { GatewayError, type GatewayFailure } from '../data/photo-gateway';
import { photoGateway } from '../data';
import { shrinkPhoto } from '../data/resize-photo';
import { checked, problemsOf, productsFrom, rowsFromDraft, type ReviewRow } from '../domain/reviewDraft';

export type PhotoStep = 'pick' | 'working' | 'review' | 'done';
export type PhotoError = GatewayFailure | ImportWriteFailure;
type TextField = 'nameAr' | 'nameEn' | 'category';

export interface PhotoImportState {
  step: PhotoStep;
  connected: boolean;
  rows: ReviewRow[];
  /**
   * INTERIM source check: the reviewer can open and pan the full uploaded page, but cannot see
   * a row-level crop beside the fields yet. Follow-up: return a source-line bounding box for each
   * extracted row and render that crop with its editable name/price. If a review ever accepts
   * multiple pages, attach a page ID to each row before showing any source image.
   */
  /** Local resized source photo kept visible during review. */
  previewUrl: string;
  unreadable: number;
  sentCount: number;
  alreadyThereCount: number;
  /** Rows still blocked by a problem; the vendor fixes or removes them. */
  blockedCount: number;
  checkCount: number;
  submitting: boolean;
  error: PhotoError | null;
  choosePhoto: (file: File) => Promise<void>;
  setText: (id: number, field: TextField, value: string) => void;
  setSize: (id: number, index: number, field: 'label' | 'price', value: string) => void;
  removeRow: (id: number) => void;
  confirm: () => Promise<void>;
  startOver: () => void;
}

/**
 * Photo import: pick, wait for the draft, fix it, confirm. The draft is only a
 * suggestion. Confirm queues the rows that have no problem as pending proposals
 * through the same queue as the spreadsheet import; an admin approves them
 * before anything reaches the live menu.
 */
export function usePhotoImport(): PhotoImportState {
  const [step, setStep] = useState<PhotoStep>('pick');
  const [rows, setRows] = useState<ReviewRow[]>([]);
  const [photoKey, setPhotoKey] = useState('');
  const [previewUrl, setPreviewUrl] = useState('');
  const [unreadable, setUnreadable] = useState(0);
  const [sentCount, setSentCount] = useState(0);
  const [alreadyThereCount, setAlreadyThereCount] = useState(0);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<PhotoError | null>(null);

  useEffect(() => () => {
    if (previewUrl !== '') URL.revokeObjectURL(previewUrl);
  }, [previewUrl]);

  const choosePhoto = useCallback(async (file: File) => {
    if (!photoGateway) {
      setError('notConnected');
      return;
    }
    setError(null);
    setStep('working');
    try {
      const resized = await shrinkPhoto(file);
      const uploaded = await photoGateway.upload(resized);
      setPreviewUrl(URL.createObjectURL(resized));
      const draft = rowsFromDraft(uploaded.draft);
      setPhotoKey(uploaded.photoKey);
      setRows(draft.rows);
      setUnreadable(draft.unreadable);
      setStep('review');
    } catch (failure) {
      setError(failure instanceof GatewayError ? failure.code : 'failed');
      setStep('pick');
    }
  }, []);

  const setText = useCallback((id: number, field: TextField, value: string) => {
    setRows((current) => current.map((row) => (row.id === id ? checked({ ...row, [field]: value }) : row)));
  }, []);

  const setSize = useCallback((id: number, index: number, field: 'label' | 'price', value: string) => {
    setRows((current) =>
      current.map((row) =>
        row.id === id
          ? checked({ ...row, sizes: row.sizes.map((size, at) => (at === index ? { ...size, [field]: value } : size)) })
          : row,
      ),
    );
  }, []);

  const removeRow = useCallback((id: number) => {
    setRows((current) => current.filter((row) => row.id !== id));
  }, []);

  const confirm = useCallback(async () => {
    if (submitting) return;
    setSubmitting(true);
    setError(null);
    try {
      const result = await menuImportRepository.submit(productsFrom(rows, photoKey));
      setSentCount(result.sent);
      setAlreadyThereCount(result.alreadyThere);
      setStep('done');
    } catch (failure) {
      setError(failure instanceof ImportWriteError ? failure.code : 'failed');
    } finally {
      setSubmitting(false);
    }
  }, [rows, photoKey, submitting]);

  const startOver = useCallback(() => {
    setRows([]);
    setPhotoKey('');
    setPreviewUrl('');
    setError(null);
    setStep('pick');
  }, []);

  const blockedCount = rows.filter((row) => problemsOf(row).length > 0).length;
  const checkCount = rows.filter((row) => row.doubt).length;
  return useMemo(
    () => ({
      step,
      connected: photoGateway !== null,
      rows,
      previewUrl,
      unreadable,
      sentCount,
      alreadyThereCount,
      blockedCount,
      checkCount,
      submitting,
      error,
      choosePhoto,
      setText,
      setSize,
      removeRow,
      confirm,
      startOver,
    }),
    [step, rows, previewUrl, unreadable, sentCount, alreadyThereCount, blockedCount, checkCount, submitting, error, choosePhoto, setText, setSize, removeRow, confirm, startOver],
  );
}
