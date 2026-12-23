'use client';

// What the add-vendor sheet shows once the shop and its login are in. The
// address here is the one the function actually made, which is not always the
// one the form proposed: a taken name gets a number. The password is the one
// the admin saw before he confirmed, so the pair on this panel is the pair that
// works, and nobody has to go looking for it afterwards.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { useI18n } from '@/i18n';
import type { VendorLogin } from '../../domain/vendor-login';
import { CopyValue } from './CopyValue';
import styles from './vendor-form.module.css';

export function VendorLoginReady({
  login,
  password,
  onClose,
}: {
  login: VendorLogin;
  /** Empty when an existing login was linked: that one has its own password. */
  password: string;
  onClose: () => void;
}) {
  const { t } = useI18n();

  return (
    <div className={styles.ready}>
      <Callout
        tone="success"
        title={t(login.created ? 'admin.vendors.login.doneTitle' : 'admin.vendors.login.linkedTitle')}
      >
        {t(login.created ? 'admin.vendors.login.doneBody' : 'admin.vendors.login.linkedBody', {
          email: login.email,
        })}
      </Callout>

      <div className={styles.loginRow}>
        <span className={styles.loginLabel}>{t('admin.vendors.login.addressLabel')}</span>
        <bdi dir="ltr" className={styles.loginValue}>
          {login.email}
        </bdi>
        <CopyValue value={login.email} />
      </div>

      {login.created ? (
        <div className={styles.loginRow}>
          <span className={styles.loginLabel}>{t('admin.vendors.login.passwordLabel')}</span>
          <bdi dir="ltr" className={styles.loginValue}>
            {password}
          </bdi>
          <CopyValue value={password} />
        </div>
      ) : null}

      <p className={styles.loginNote}>{t('admin.vendors.login.draftNote')}</p>

      <div className={styles.actions}>
        <Button type="button" onClick={onClose}>
          {t('admin.vendors.login.close')}
        </Button>
      </div>
    </div>
  );
}
