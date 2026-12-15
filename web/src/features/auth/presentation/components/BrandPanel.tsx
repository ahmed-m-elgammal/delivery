'use client';

import { useI18n } from '@/i18n';
import { loginCopy, type LoginVariant } from './login-copy';
import styles from './login.module.css';

/** Brand side of the login screen: the crimson panel from the app's login. */
export function BrandPanel({ variant = 'vendor' }: { variant?: LoginVariant }) {
  const { t } = useI18n();
  const copy = loginCopy(variant);
  return (
    <section className={styles.brandPanel}>
      <div className={styles.brandMarkWrap}>
        <img src="/brand/marketak_icon.svg" alt="" width={88} height={88} />
      </div>
      <div className={styles.brandCopy}>
        <span className={styles.brandName}>{t('brand.name')}</span>
        <span className={styles.brandTitle}>{t(copy.brandTitle)}</span>
        <span className={styles.brandSubtitle}>{t(copy.brandSubtitle)}</span>
      </div>
      <span className={styles.tagline}>{t('login.tagline')}</span>
    </section>
  );
}
