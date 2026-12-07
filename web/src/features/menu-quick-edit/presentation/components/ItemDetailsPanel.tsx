'use client';

import { Button } from '@/components/ui/Button';
import { ConfirmSheet } from '@/components/ui/ConfirmSheet';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import { localName, itemName } from '@/features/menu/domain/menu';
import type { ItemDetailsState } from '../useItemDetails';
import styles from './quick-edit.module.css';

/** Rename, change the category, switch preparation off or on, or remove the open item. Everything here goes to approval. */
export function ItemDetailsPanel({ details }: { details: ItemDetailsState }) {
  const { t, locale } = useI18n();
  const item = details.editing;
  if (!item) return null;
  return (
    <section className={styles.details} aria-label={t('details.title')}>
      <p className={styles.hint}>{t('details.hint')}</p>
      <TextField
        label={t('details.nameAr')}
        dir="rtl"
        value={details.nameAr}
        onChange={(event) => details.setNameAr(event.target.value)}
      />
      <TextField
        label={t('details.nameEn')}
        dir="ltr"
        value={details.nameEn}
        onChange={(event) => details.setNameEn(event.target.value)}
      />
      <label className={styles.selectLabel}>
        <span>{t('details.category')}</span>
        <select
          className={styles.select}
          value={details.categoryId ?? ''}
          onChange={(event) => details.setCategoryId(event.target.value === '' ? null : event.target.value)}
        >
          {details.categoryId === null ? <option value="">{t('details.noCategory')}</option> : null}
          {details.categories.map((category) => (
            <option key={category.id} value={category.id}>
              {localName(category.nameAr, category.nameEn, locale)}
            </option>
          ))}
        </select>
      </label>
      <div className={styles.switchRow}>
        <Toggle
          checked={details.needsPreparation}
          label={t('details.prep')}
          hint={t(details.needsPreparation ? 'details.prepHintOn' : 'details.prepHintOff')}
          onChange={details.togglePreparation}
        />
      </div>
      <div className={styles.actions}>
        <Button onClick={details.send} disabled={!details.canSend}>
          {t('details.send')}
        </Button>
        <Button variant="secondary" onClick={details.close} disabled={details.busy}>
          {t('details.cancel')}
        </Button>
        <Button variant="secondary" onClick={details.askRemove} disabled={details.busy}>
          {t('details.remove')}
        </Button>
      </div>
      <ConfirmSheet
        open={details.confirmingRemove}
        title={t('details.removeTitle', { item: itemName(item, locale) })}
        body={t('details.removeBody')}
        confirmLabel={t('details.removeConfirm')}
        cancelLabel={t('details.cancel')}
        busy={details.busy}
        onConfirm={details.confirmRemove}
        onCancel={details.cancelRemove}
      />
    </section>
  );
}
