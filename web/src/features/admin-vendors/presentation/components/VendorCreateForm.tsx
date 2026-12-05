'use client';

import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { VENDOR_TYPES, type NewVendor, type VendorType } from '../../domain/vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import styles from './vendor-form.module.css';

const EMPTY: NewVendor = { typeCode: 'restaurant', slug: '', nameAr: '', nameEn: '', deliveryMode: 'platform_riders' };

/**
 * Adds a vendor as a draft. It goes live from the list once it has an owner.
 * Sits in a panel behind the "add a vendor" button and closes itself once the
 * draft is in; `onClose` is left out when there is nothing to close back to.
 */
export function VendorCreateForm({ state, onClose }: { state: AdminVendorsState; onClose?: () => void }) {
  const { t } = useI18n();
  const [draft, setDraft] = useState<NewVendor>(EMPTY);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (await state.create(draft)) {
      setDraft(EMPTY);
      onClose?.();
    }
  };

  return (
    <form id="vendor-create-panel" className={styles.form} onSubmit={submit} aria-label={t('admin.vendors.add')}>
      <h2 className={styles.heading}>{t('admin.vendors.add')}</h2>
      <div className={styles.grid}>
        <TextField label={t('admin.vendors.nameAr')} value={draft.nameAr}
          onChange={(e) => setDraft({ ...draft, nameAr: e.target.value })} />
        <TextField label={t('admin.vendors.nameEn')} value={draft.nameEn}
          onChange={(e) => setDraft({ ...draft, nameEn: e.target.value })} />
        <TextField label={t('admin.vendors.slug')} value={draft.slug} dir="ltr"
          onChange={(e) => setDraft({ ...draft, slug: e.target.value.toLowerCase() })} />
        <label className={styles.select}>
          <span>{t('admin.vendors.typeLabel')}</span>
          <select value={draft.typeCode} onChange={(e) => setDraft({ ...draft, typeCode: e.target.value as VendorType })}>
            {VENDOR_TYPES.map((type) => (
              <option key={type} value={type}>{t(`admin.vendors.type.${type}`)}</option>
            ))}
          </select>
        </label>
        <label className={styles.select}>
          <span>{t('admin.vendors.modeLabel')}</span>
          <select value={draft.deliveryMode}
            onChange={(e) => setDraft({ ...draft, deliveryMode: e.target.value as NewVendor['deliveryMode'] })}>
            <option value="platform_riders">{t('admin.vendors.mode.platform_riders')}</option>
            <option value="own_riders">{t('admin.vendors.mode.own_riders')}</option>
          </select>
        </label>
      </div>
      <div className={styles.actions}>
        <Button type="submit" disabled={state.working}>{t('admin.vendors.addAction')}</Button>
        {onClose ? (
          <Button variant="secondary" onClick={onClose}>{t('admin.vendors.cancel')}</Button>
        ) : null}
      </div>
    </form>
  );
}
