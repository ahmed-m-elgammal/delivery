'use client';

// The edit screen: a shop's two names, its type, its delivery mode and whether
// it confirms its own orders.
//
// Only those four. The slug is shown and cannot be typed in, because it is the
// address the shop is known by and changing it would move every link to it; the
// login, the menu, the branches and the orders are not on this form at all. Type
// and delivery are editable on a live shop: a wrong tap at creation is the thing
// this screen exists to fix, and it must be fixable without taking the shop off
// the app first.

import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { useI18n } from '@/i18n';
import {
  editFailureKey,
  editOf,
  typeLabel,
  validateVendorEdit,
  type AdminVendor,
  type VendorDeliveryMode,
  type VendorEdit,
  type VendorFailure,
  type VendorTypeOption,
} from '../../domain/vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import styles from './vendor-form.module.css';

export function VendorEditForm({
  vendor,
  state,
  onClose,
  initialFailure = null,
}: {
  vendor: AdminVendor;
  state: AdminVendorsState;
  onClose: () => void;
  /**
   * A refusal to show before anything is typed. Only a test passes one: it is how
   * the refused state of this sheet is rendered and read, instead of only
   * reasoned about.
   */
  initialFailure?: VendorFailure | null;
}) {
  const { t, locale } = useI18n();
  const [draft, setDraft] = useState<VendorEdit>(() => editOf(vendor));
  const [failure, setFailure] = useState<string | null>(
    initialFailure === null ? null : t(editFailureKey(initialFailure)),
  );
  // The picker is the database's list. A shop whose type is not in it - retired
  // since the shop was created - keeps its own code as one more option, so
  // opening the sheet never silently changes what the shop is.
  const options: VendorTypeOption[] =
    state.types.length === 0
      ? [{ code: vendor.typeCode, nameAr: vendor.typeCode, nameEn: vendor.typeCode }]
      : state.types.some((type) => type.code === vendor.typeCode)
        ? state.types
        : [...state.types, { code: vendor.typeCode, nameAr: vendor.typeCode, nameEn: vendor.typeCode }];

  const save = async (event: FormEvent) => {
    event.preventDefault();
    const invalid = validateVendorEdit(draft);
    if (invalid) {
      setFailure(t('admin.vendors.edit.invalid'));
      return;
    }
    setFailure(null);
    // the failure the call answered with, not the one the screen held before it
    const refused = await state.editVendor(vendor.id, draft);
    if (refused === null) onClose();
    else setFailure(t(editFailureKey(refused)));
  };

  return (
    <form className={styles.form} onSubmit={save} aria-label={t('admin.vendors.edit.title')}>
      <p className={styles.loginHint}>{t('admin.vendors.edit.hint')}</p>
      <div className={styles.grid}>
        <TextField
          label={t('admin.vendors.nameAr')}
          name="nameAr"
          value={draft.nameAr}
          onChange={(event) => setDraft({ ...draft, nameAr: event.target.value })}
        />
        <TextField
          label={t('admin.vendors.nameEn')}
          name="nameEn"
          value={draft.nameEn}
          onChange={(event) => setDraft({ ...draft, nameEn: event.target.value })}
        />
        <label className={styles.select}>
          <span>{t('admin.vendors.typeLabel')}</span>
          <select
            value={draft.typeCode}
            onChange={(event) => setDraft({ ...draft, typeCode: event.target.value })}
          >
            {options.map((type: VendorTypeOption) => (
              <option key={type.code} value={type.code}>
                {typeLabel([type], type.code, locale)}
              </option>
            ))}
          </select>
        </label>
        <label className={styles.select}>
          <span>{t('admin.vendors.modeLabel')}</span>
          <select
            value={draft.deliveryMode}
            onChange={(event) =>
              setDraft({ ...draft, deliveryMode: event.target.value as VendorDeliveryMode })}
          >
            <option value="platform_riders">{t('admin.vendors.mode.platform_riders')}</option>
            <option value="own_riders">{t('admin.vendors.mode.own_riders')}</option>
          </select>
        </label>
        <div className={styles.select}>
          <Toggle
            checked={draft.autoConfirm}
            label={t('admin.vendors.edit.autoConfirm')}
            hint={t('admin.vendors.edit.autoConfirmHint')}
            onChange={() => setDraft({ ...draft, autoConfirm: !draft.autoConfirm })}
          />
        </div>
        <div className={styles.select}>
          <span>{t('admin.vendors.slug')}</span>
          <bdi dir="ltr" className={styles.loginValue}>
            {vendor.slug}
          </bdi>
          <span className={styles.loginNote}>{t('admin.vendors.edit.slugFixed')}</span>
        </div>
      </div>

      {failure ? <Callout tone="danger">{failure}</Callout> : null}

      <div className={styles.actions}>
        <Button type="submit" disabled={state.working}>
          {t('admin.vendors.edit.save')}
        </Button>
        <Button type="button" variant="secondary" onClick={onClose}>
          {t('admin.vendors.cancel')}
        </Button>
      </div>
    </form>
  );
}
