'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { AdminVendor } from '../../domain/vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import styles from './vendor-form.module.css';

/** Owner login by email, then activate or suspend. Activation needs an owner. */
export function VendorRowActions({ vendor, state }: { vendor: AdminVendor; state: AdminVendorsState }) {
  const { t } = useI18n();
  const [email, setEmail] = useState('');

  return (
    <div className={styles.actions}>
      {vendor.staffCount === 0 ? (
        <>
          <TextField label={t('admin.vendors.ownerEmail')} value={email} dir="ltr" inputMode="email"
            autoComplete="off" onChange={(e) => setEmail(e.target.value)} />
          <Button variant="secondary" disabled={state.working || email.trim() === ''}
            onClick={async () => { if (await state.assignOwner(vendor.id, email)) setEmail(''); }}>
            {t('admin.vendors.assignOwner')}
          </Button>
        </>
      ) : null}
      {vendor.status !== 'active' ? (
        <Button disabled={state.working} onClick={() => state.setVendorStatus(vendor.id, 'active')}>
          {t('admin.vendors.activate')}
        </Button>
      ) : (
        <Button variant="secondary" disabled={state.working} onClick={() => state.setVendorStatus(vendor.id, 'suspended')}>
          {t('admin.vendors.suspend')}
        </Button>
      )}
    </div>
  );
}
