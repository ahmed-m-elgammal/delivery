'use client';

// One store, managed in a side sheet: the login it runs on, what state it is in,
// and the one switch that puts it live or takes it off the app. A row keeps a
// quiet "Manage" instead of a form and a filled button of its own, so the table
// never grows a second primary action.
//
// A shop with no owner can be given its login here, the same way the add form
// gives it one: the address from the shop's own English name, a password the
// admin reads out, and the same function behind it. That is what a shop left
// behind by a failed login is finished from, without adding the shop again.
//
// A shop that already has an owner gets the other half: Reset owner password,
// which sets a new password on that login. It is here because these addresses
// are on marketak.internal and cannot receive a reset mail, so this is the only
// way back in for a shop whose password is lost.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { Sheet } from '@/components/ui/Sheet';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { generatePassword, loginAddress, type VendorLogin } from '../../domain/vendor-login';
import type { AdminVendor } from '../../domain/vendors';
import type { CreateOutcome } from '../create-flow';
import { useAdminBranchLocation } from '../useAdminBranchLocation';
import type { AdminVendorsState } from '../useAdminVendors';
import { BranchLocationPanel } from './BranchLocationPanel';
import { CopyValue } from './CopyValue';
import { VendorLoginReady } from './VendorLoginReady';
import { VendorPhoneList } from './VendorPhone';
import styles from './vendors.module.css';
import formStyles from './vendor-form.module.css';

export function VendorManage({
  vendor,
  state,
  onClose,
  onEdit,
  onReset,
}: {
  vendor: AdminVendor;
  state: AdminVendorsState;
  onClose: () => void;
  /** Opens the edit sheet: the two names, the type and the delivery mode. */
  onEdit: () => void;
  /** Opens the reset sheet: a new password for this shop's owner login. */
  onReset: () => void;
}) {
  const { t, locale } = useI18n();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState(() => generatePassword());
  const [outcome, setOutcome] = useState<CreateOutcome | null>(null);
  // Where the branch pins are, read and written on their own (0235): a branch
  // that cannot be read must not take the vendor's status and owner with it.
  const branchLocation = useAdminBranchLocation(vendor.id);
  const needsOwner = vendor.staffCount === 0;
  const name = locale === 'ar' ? vendor.nameAr : vendor.nameEn;
  const address = loginAddress(vendor.nameEn, vendor.slug);

  const makeLogin = async () => {
    setOutcome(await state.createLogin(vendor.id, { password }));
  };

  if (outcome?.stage === 'done') {
    const made: VendorLogin = outcome.login;
    return (
      <VendorLoginReady login={made} password={made.created ? password : ''} onClose={onClose} />
    );
  }

  const loginFailure = outcome?.stage === 'login' ? outcome.failure : null;
  const keptEmail = outcome?.stage === 'login' ? outcome.keptEmail : null;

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
          <span className={styles.manageLabel}>{t('admin.vendors.phone')}</span>
          <span className={styles.manageValue}>
            <VendorPhoneList vendor={vendor} />
          </span>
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
              <p className={formStyles.loginHint}>{t('admin.vendors.login.hint')}</p>
              <div className={formStyles.loginPreview}>
                <div className={formStyles.loginRow}>
                  <span className={formStyles.loginLabel}>
                    {t('admin.vendors.login.addressLabel')}
                  </span>
                  <bdi dir="ltr" className={formStyles.loginValue}>{address}</bdi>
                  <CopyValue value={address} />
                </div>
                <div className={formStyles.loginRow}>
                  <span className={formStyles.loginLabel}>
                    {t('admin.vendors.login.passwordLabel')}
                  </span>
                  <bdi dir="ltr" className={formStyles.loginValue}>{password}</bdi>
                  <CopyValue value={password} />
                  <Button type="button" variant="quiet" onClick={() => setPassword(generatePassword())}>
                    {t('admin.vendors.login.newPassword')}
                  </Button>
                </div>
                <p className={formStyles.loginNote}>{t('admin.vendors.login.takenNote')}</p>
              </div>
              <Button variant="secondary" disabled={state.working} onClick={makeLogin}>
                {t('admin.vendors.login.makeAction')}
              </Button>

              {loginFailure ? (
                <Callout tone="warning" title={t('admin.vendors.login.shopAddedTitle')}>
                  {t(`admin.vendors.login.failure.${loginFailure}`, { email: keptEmail ?? address })}
                </Callout>
              ) : null}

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
            <>
              <span className={styles.meta}>{t('admin.vendors.ownerLinked')}</span>
              <div>
                <Button variant="secondary" onClick={onReset}>
                  {t('admin.vendors.reset.action')}
                </Button>
              </div>
            </>
          )}
        </div>

        {state.failure ? (
          <Callout tone="danger">{t(`admin.vendors.failure.${state.failure}`)}</Callout>
        ) : null}

        <div className={styles.manageActions}>
          <Button variant="secondary" onClick={onEdit}>
            {t('admin.vendors.edit.action')}
          </Button>
        </div>

        <BranchLocationPanel state={branchLocation} />
      </div>
    </Sheet>
  );
}
