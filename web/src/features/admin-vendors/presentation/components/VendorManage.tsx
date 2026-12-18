'use client';

// One store, managed in a side sheet: the login it runs on, what state it is in,
// and the one switch that puts it live or takes it off the app. A row keeps a
// quiet "Manage" instead of a form and a filled button of its own, so the table
// never grows a second primary action.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { Sheet } from '@/components/ui/Sheet';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { AdminVendor } from '../../domain/vendors';
import { useAdminBranchLocation } from '../useAdminBranchLocation';
import type { AdminVendorsState } from '../useAdminVendors';
import { BranchLocationPanel } from './BranchLocationPanel';
import styles from './vendors.module.css';

export function VendorManage({
  vendor,
  state,
  onClose,
}: {
  vendor: AdminVendor;
  state: AdminVendorsState;
  onClose: () => void;
}) {
  const { t, locale } = useI18n();
  const [email, setEmail] = useState('');
  // Where the branch pins are, read and written on their own (0235): a branch
  // that cannot be read must not take the vendor's status and owner with it.
  const branchLocation = useAdminBranchLocation(vendor.id);
  const needsOwner = vendor.staffCount === 0;
  const name = locale === 'ar' ? vendor.nameAr : vendor.nameEn;

  return (
    <Sheet
      title={name}
      description={t('admin.vendors.manageHint')}
      onClose={onClose}
      footer={
        <div className={styles.manageActions}>
          <Button variant="secondary" onClick={onClose}>
            {t('admin.vendors.cancel')}
          </Button>
          {vendor.status === 'active' ? (
            <Button variant="danger" disabled={state.working} onClick={() => void state.setVendorStatus(vendor.id, 'suspended')}>
              {t('admin.vendors.suspend')}
            </Button>
          ) : (
            <Button disabled={state.working} onClick={() => void state.setVendorStatus(vendor.id, 'active')}>
              {t('admin.vendors.activate')}
            </Button>
          )}
        </div>
      }
    >
      <div className={styles.manage}>
        <div className={styles.manageRow}>
          <span className={styles.manageLabel}>{t('admin.vendors.tableStatus')}</span>
          <span className={styles.manageValue}>{t(`admin.vendors.status.${vendor.status}`)}</span>
        </div>
        <div className={styles.manageRow}>
          <span className={styles.manageLabel}>{t('admin.vendors.tableDelivery')}</span>
          <span className={styles.manageValue}>{t(`admin.vendors.mode.${vendor.deliveryMode}`)}</span>
        </div>
        <div className={styles.manageRow}>
          <span className={styles.manageLabel}>{t('admin.vendors.branches')}</span>
          <span className={styles.manageValue}>{formatCount(vendor.branchCount, locale)}</span>
        </div>
        <div className={styles.manageRow}>
          <span className={styles.manageLabel}>{t('admin.vendors.ordersToday')}</span>
          <span className={styles.manageValue}>{formatCount(vendor.ordersToday, locale)}</span>
        </div>

        <div className={styles.manageOwner}>
          {needsOwner ? (
            <>
              <TextField
                label={t('admin.vendors.ownerEmail')}
                value={email}
                dir="ltr"
                inputMode="email"
                autoComplete="off"
                onChange={(event) => setEmail(event.target.value)}
              />
              <Button
                variant="secondary"
                disabled={state.working || email.trim() === ''}
                onClick={async () => {
                  if (await state.assignOwner(vendor.id, email)) setEmail('');
                }}
              >
                {t('admin.vendors.assignOwner')}
              </Button>
            </>
          ) : (
            <span className={styles.meta}>{t('admin.vendors.ownerLinked')}</span>
          )}
        </div>

        {state.failure ? (
          <Callout tone="danger">{t(`admin.vendors.failure.${state.failure}`)}</Callout>
        ) : null}

        <BranchLocationPanel state={branchLocation} />
      </div>
    </Sheet>
  );
}
