'use client';

import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { problemsOf, type ReviewRow } from '../../domain/reviewDraft';
import type { PhotoImportState } from '../usePhotoImport';
import styles from './photo.module.css';

/** One drafted item: every value the model copied can be changed before it is queued. */
export function ReviewRowItem({ row, state }: { row: ReviewRow; state: PhotoImportState }) {
  const { t } = useI18n();
  const problems = problemsOf(row);
  const sized = row.sizes.length > 1;
  return (
    <div className={styles.card}>
      <div className={styles.cardHead}>
        {row.doubt ? <Pill tone="warning">{t('photo.check')}</Pill> : null}
        <Button variant="ghost" onClick={() => state.removeRow(row.id)}>
          {t('photo.remove')}
        </Button>
      </div>
      <TextField label={t('photo.nameAr')} value={row.nameAr} onChange={(e) => state.setText(row.id, 'nameAr', e.target.value)} />
      <TextField label={t('photo.nameEn')} value={row.nameEn} onChange={(e) => state.setText(row.id, 'nameEn', e.target.value)} />
      <TextField label={t('photo.category')} value={row.category} onChange={(e) => state.setText(row.id, 'category', e.target.value)} />
      {row.sizes.map((size, index) => (
        <div key={index} className={styles.sizeRow}>
          {sized ? (
            <TextField label={t('photo.size')} value={size.label} onChange={(e) => state.setSize(row.id, index, 'label', e.target.value)} />
          ) : null}
          <TextField
            label={t('photo.price')}
            inputMode="decimal"
            value={size.price}
            onChange={(e) => state.setSize(row.id, index, 'price', e.target.value)}
          />
        </div>
      ))}
      {problems.map((problem) => (
        <p key={problem} className={styles.errorText} role="alert">
          {t(`photo.problem.${problem}`)}
        </p>
      ))}
    </div>
  );
}
