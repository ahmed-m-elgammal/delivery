'use client';

// Removing a shop, with the confirmation a destructive action needs: the admin
// types the shop's name. One click is not enough, because a removal takes the
// shop's branches, its menu and its owner link with it.
//
// A shop that has an order is not removed at all, and the sheet says so in the
// shop's own words and offers Suspend instead: order history is the record the
// business keeps, and no removal may reach it. A promo code and a linked rider
// are refused the same way, for the same reason, and say which they are.

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { Sheet } from '@/components/ui/Sheet';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { AdminVendor } from '../../domain/vendors';
import { confirmsRemoval, type RemovalOutcome } from '../../domain/vendor-removal';
import type { AdminVendorsState } from '../useAdminVendors';
import styles from './vendors.module.css';
import formStyles from './vendor-form.module.css';

export function VendorRemoveSheet({
  vendor,
  state,
  onClose,
}: {
  vendor: AdminVendor;
  state: AdminVendorsState;
  onClose: () => void;
}) {
  const { t, locale } = useI18n();
  const [typed, setTyped] = useState('');
  const [failure, setFailure] = useState<string | null>(null);
  const [done, setDone] = useState<RemovalOutcome | null>(null);
  const name = locale === 'ar' ? vendor.nameAr : vendor.nameEn;
  const otherName = locale === 'ar' ? vendor.nameEn : vendor.nameAr;
  const confirmed = confirmsRemoval(typed, name, otherName);

  const remove = async () => {
    const result = await state.removeVendor(vendor.id);
    if ('outcome' in result) {
      setDone(result.outcome);
      return;
    }
    setFailure(t(`admin.vendors.remove.failure.${result.failure}`));
  };

  const suspend = async () => {
    await state.setVendorStatus(vendor.id, 'suspended');
    onClose();
  };

  if (done) {
    return (
      <Sheet title={t('admin.vendors.remove.doneTitle')} onClose={onClose}>
        <div className={styles.manage}>
          <p className={formStyles.loginNote}>
            {t('admin.vendors.remove.doneBody', { name })}
          </p>
          {done.loginsRemoved.length > 0 ? (
            <p className={formStyles.loginNote}>
              {t('admin.vendors.remove.loginGone', { email: done.loginsRemoved.join(', ') })}
            </p>
          ) : null}
          {done.loginsKept.length > 0 ? (
            <Callout tone="warning">{t('admin.vendors.remove.loginKept', {
              email: done.loginsKept.join(', '),
            })}</Callout>
          ) : null}
          <div className={styles.manageActions}>
            <Button variant="secondary" onClick={onClose}>
              {t('admin.vendors.remove.close')}
            </Button>
          </div>
        </div>
      </Sheet>
    );
  }

  const refused = failure !== null;

  return (
    <Sheet title={t('admin.vendors.remove.title', { name })} onClose={onClose}>
      <div className={styles.manage}>
        <p className={formStyles.loginHint}>
          {t('admin.vendors.remove.body', { name })}
        </p>
        <p className={formStyles.loginNote}>{t('admin.vendors.remove.ordersNote')}</p>

        <TextField
          label={t('admin.vendors.remove.typeName', { name })}
          name="confirmName"
          value={typed}
          autoComplete="off"
          onChange={(event) => setTyped(event.target.value)}
        />

        {failure ? <Callout tone="danger">{failure}</Callout> : null}

        <div className={styles.manageActions}>
          <Button variant="secondary" onClick={onClose}>
            {t('admin.vendors.cancel')}
          </Button>
          {refused ? (
            <Button variant="secondary" disabled={state.working} onClick={suspend}>
              {t('admin.vendors.suspend')}
            </Button>
          ) : null}
          <Button variant="danger" disabled={!confirmed || state.working} onClick={remove}>
            {t('admin.vendors.remove.action')}
          </Button>
        </div>
      </div>
    </Sheet>
  );
}
