'use client';

// Setting a new password on a shop's owner login, from the shop's Manage sheet.
//
// Why this exists: the console makes a shop's login when it makes the shop and
// had no way to change that password afterwards. The four original shops run on
// addresses on marketak.internal, a reserved domain nobody can receive mail on,
// so the usual "forgot your password" mail cannot reach them: a password lost is
// a shop locked out for good.
//
// The password is made here and shown before anything is sent, the same way the
// add-shop form shows one, and it is shown again after the reset with the copy
// button. It is kept nowhere else - not by this screen after it closes, and not
// by the server - so the panel says so before it is handed over.
import { useEffect, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { useI18n } from '@/i18n';
import { generatePassword } from '../../domain/vendor-login';
import { resetFailureKey, type VendorResetFailure } from '../../domain/vendor-reset';
import type { AdminVendor } from '../../domain/vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import { CopyValue } from './CopyValue';
import { VendorResetReady } from './VendorResetReady';
import formStyles from './vendor-form.module.css';

export function VendorResetPanel({
  vendor,
  state,
  onClose,
  initialFailure = null,
  initialOwner = null,
}: {
  vendor: AdminVendor;
  state: AdminVendorsState;
  onClose: () => void;
  /**
   * The login the reset would change, when it is already known. Only a test
   * passes one: the sheet reads it when it opens, and a render does not run.
   */
  initialOwner?: { email: string | null } | null;
  /**
   * A refusal to show before anything is sent. Only a test passes one: it is how
   * the refused state of this sheet is rendered and read, instead of only
   * reasoned about.
   */
  initialFailure?: VendorResetFailure | null;
}) {
  const { t } = useI18n();
  const [password, setPassword] = useState(() => generatePassword());
  const [made, setMade] = useState<{ email: string | null } | null>(null);
  const [failure, setFailure] = useState<VendorResetFailure | null>(initialFailure);
  // Whose password this is. Read before the button, because a shop login and a
  // person's own account look the same until the address is on the screen, and
  // the admin has to know whom he is about to hand a password to.
  const [owner, setOwner] = useState<{ email: string | null } | null>(initialOwner);
  // A failure to read the login is not a failure to change it: it gets its own
  // sentence, because nothing has been attempted yet.
  const [readFailure, setReadFailure] = useState<VendorResetFailure | null>(null);

  useEffect(() => {
    if (initialOwner) return;
    let cancelled = false;
    void state.ownerLogin(vendor.id).then((outcome) => {
      if (cancelled) return;
      if (outcome.stage === 'done') {
        setOwner({ email: outcome.email });
        return;
      }
      // A shop with no owner login is a fact about the shop and belongs with the
      // button that would have to be pressed; anything else is the read itself.
      if (outcome.failure === 'noOwnerLogin') setFailure((current) => current ?? outcome.failure);
      else setReadFailure(outcome.failure);
    });
    return () => {
      cancelled = true;
    };
    // read once, when the sheet opens
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [vendor.id]);

  if (made) return <VendorResetReady email={made.email} password={password} onClose={onClose} />;

  const reset = async () => {
    const outcome = await state.resetOwnerPassword(vendor.id, password);
    if (outcome.stage === 'done') setMade({ email: outcome.email });
    else setFailure(outcome.failure);
  };

  return (
    <div className={formStyles.form}>
      <p className={formStyles.loginHint}>{t('admin.vendors.reset.hint')}</p>

      <div className={formStyles.loginPreview}>
        {owner?.email ? (
          <div className={formStyles.loginRow}>
            <span className={formStyles.loginLabel}>{t('admin.vendors.login.addressLabel')}</span>
            <bdi dir="ltr" className={formStyles.loginValue}>{owner.email}</bdi>
          </div>
        ) : null}
        <div className={formStyles.loginRow}>
          <span className={formStyles.loginLabel}>{t('admin.vendors.login.passwordLabel')}</span>
          <bdi dir="ltr" className={formStyles.loginValue}>{password}</bdi>
          <CopyValue value={password} />
          <Button type="button" variant="quiet" onClick={() => setPassword(generatePassword())}>
            {t('admin.vendors.login.newPassword')}
          </Button>
        </div>
      </div>

      {owner?.email && !owner.email.endsWith('@marketak.internal') ? (
        <p className={formStyles.loginNote}>{t('admin.vendors.reset.notInternal')}</p>
      ) : null}

      <p className={formStyles.loginNote}>{t('admin.vendors.reset.warning')}</p>

      {readFailure ? <Callout tone="warning">{t(resetFailureKey(readFailure))}</Callout> : null}

      {failure ? <Callout tone="danger">{t(resetFailureKey(failure))}</Callout> : null}

      <div className={formStyles.actions}>
        {failure === 'noOwnerLogin' ? null : (
          <Button variant="secondary" disabled={state.working} onClick={reset}>
            {t('admin.vendors.reset.confirm')}
          </Button>
        )}
        <Button variant="quiet" onClick={onClose}>
          {t('admin.vendors.cancel')}
        </Button>
      </div>
    </div>
  );
}
