'use client';

// What the reset sheet shows once the new password is set: the login it is on,
// the password, and a copy button for each. The address is the one the function
// read from the shop's owner login, so the pair on this panel is the pair that
// works, and nobody has to go looking for it afterwards.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { useI18n } from '@/i18n';
import { CopyValue } from './CopyValue';
import styles from './vendor-form.module.css';

export function VendorResetReady({
  email,
  password,
  onClose,
}: {
  /** The owner's address, or null when the login has none on file. */
  email: string | null;
  password: string;
  onClose: () => void;
}) {
  const { t } = useI18n();

  return (
    <div className={styles.ready}>
      <Callout tone="success" title={t('admin.vendors.reset.doneTitle')}>
        {email
          ? t('admin.vendors.reset.doneBody', { email })
          : t('admin.vendors.reset.doneNoEmail')}
      </Callout>

      {email ? (
        <div className={styles.loginRow}>
          <span className={styles.loginLabel}>{t('admin.vendors.login.addressLabel')}</span>
          <bdi dir="ltr" className={styles.loginValue}>{email}</bdi>
          <CopyValue value={email} />
        </div>
      ) : null}

      <div className={styles.loginRow}>
        <span className={styles.loginLabel}>{t('admin.vendors.login.passwordLabel')}</span>
        <bdi dir="ltr" className={styles.loginValue}>{password}</bdi>
        <CopyValue value={password} />
      </div>

      <p className={styles.loginNote}>{t('admin.vendors.reset.shownOnce')}</p>

      <div className={styles.actions}>
        <Button type="button" onClick={onClose}>
          {t('admin.vendors.login.close')}
        </Button>
      </div>
    </div>
  );
}
