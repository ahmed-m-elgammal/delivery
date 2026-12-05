'use client';

import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { RiderVendorOption } from '../../domain/riders';
import styles from './riders.module.css';

/** Make a rider from an email. The person must have signed in to the app once. */
export function RiderForm({
  vendors,
  busy,
  onCreate,
}: {
  vendors: RiderVendorOption[];
  busy: boolean;
  onCreate: (email: string, vendorId: string | null) => Promise<boolean>;
}) {
  const { t, locale } = useI18n();
  const [email, setEmail] = useState('');
  const [vendorId, setVendorId] = useState('');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (await onCreate(email, vendorId || null)) {
      setEmail('');
      setVendorId('');
    }
  };

  return (
    <form className={styles.form} onSubmit={submit}>
      <div className={styles.formEmail}>
        <TextField
          label={t('admin.riders.create.email')}
          name="rider-email"
          type="email"
          value={email}
          dir="ltr"
          onChange={(event) => setEmail(event.target.value)}
        />
      </div>
      <label className={styles.selectLabel}>
        <span>{t('admin.riders.create.vendor')}</span>
        <select className={styles.select} value={vendorId} onChange={(event) => setVendorId(event.target.value)}>
          <option value="">{t('admin.riders.noVendor')}</option>
          {vendors.map((vendor) => (
            <option key={vendor.id} value={vendor.id}>
              {locale === 'ar' ? vendor.nameAr : vendor.nameEn}
            </option>
          ))}
        </select>
      </label>
      <Button type="submit" disabled={busy || email.trim() === ''}>
        {busy ? t('common.working') : t('admin.riders.create.submit')}
      </Button>
    </form>
  );
}
