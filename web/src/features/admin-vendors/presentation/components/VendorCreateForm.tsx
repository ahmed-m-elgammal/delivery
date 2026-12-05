'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import {
  VENDOR_TYPES,
  missingVendorFields,
  type NewVendor,
  type VendorField,
  type VendorType,
} from '../../domain/vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import styles from './vendor-form.module.css';

const EMPTY: NewVendor = { typeCode: 'restaurant', slug: '', nameAr: '', nameEn: '', deliveryMode: 'platform_riders' };

/**
 * Adds a vendor as a draft. It goes live from the list once it has an owner.
 * Sits in a panel behind the "add a vendor" button and closes itself once the
 * draft is in; `onClose` is left out when there is nothing to close back to.
 */
export function VendorCreateForm({
  state,
  onClose,
  focusFirst = false,
}: {
  state: AdminVendorsState;
  onClose?: () => void;
  /** The admin just opened it; a panel that opens by itself on an empty list leaves focus alone. */
  focusFirst?: boolean;
}) {
  const { t } = useI18n();
  const [draft, setDraft] = useState<NewVendor>(EMPTY);
  // Which fields the last submit found missing, so each one carries its own
  // message instead of the screen saying "check the fields" at nobody.
  const [missing, setMissing] = useState<VendorField[]>([]);
  const form = useRef<HTMLFormElement>(null);

  const edit = (field: VendorField, value: string) => {
    setDraft((current) => ({ ...current, [field]: value }));
    setMissing((current) => current.filter((name) => name !== field));
  };

  const errorFor = (field: VendorField) => {
    if (!missing.includes(field)) return null;
    return field === 'slug' ? t('admin.vendors.fieldSlug') : t('admin.vendors.fieldRequired');
  };

  // The panel opens right under the button, so for a keyboard user it may as
  // well not exist until the cursor moves into it. VendorsView hands focus back
  // to the button when the panel closes.
  useEffect(() => {
    if (!focusFirst) return;
    form.current?.querySelector<HTMLElement>('input, select, textarea')?.focus({ preventScroll: true });
  }, [focusFirst]);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const absent = missingVendorFields(draft);
    setMissing(absent);
    if (absent.length > 0) {
      form.current?.querySelector<HTMLElement>(`[name="${absent[0]}"]`)?.focus();
    }
    if (await state.create(draft)) {
      setDraft(EMPTY);
      setMissing([]);
      onClose?.();
    }
  };

  return (
    <form
      ref={form}
      id="vendor-create-panel"
      className={styles.form}
      onSubmit={submit}
      aria-label={t('admin.vendors.add')}
    >
      <h2 className={styles.heading}>{t('admin.vendors.add')}</h2>
      <div className={styles.grid}>
        <TextField label={t('admin.vendors.nameAr')} name="nameAr" value={draft.nameAr}
          error={errorFor('nameAr')}
          onChange={(e) => edit('nameAr', e.target.value)} />
        <TextField label={t('admin.vendors.nameEn')} name="nameEn" value={draft.nameEn}
          error={errorFor('nameEn')}
          onChange={(e) => edit('nameEn', e.target.value)} />
        <TextField label={t('admin.vendors.slug')} name="slug" value={draft.slug} dir="ltr"
          error={errorFor('slug')}
          onChange={(e) => edit('slug', e.target.value.toLowerCase())} />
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
