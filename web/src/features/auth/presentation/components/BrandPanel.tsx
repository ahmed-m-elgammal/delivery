'use client';

import { useI18n } from '@/i18n';
import styles from './login.module.css';

/** Brand side of the login screen: the crimson panel from the app's login. */
export function BrandPanel() {
  const { t } = useI18n();
  return (
    <section className={styles.brandPanel}>
      <div className={styles.brandMarkWrap}>
        <img src="/brand/marketak_icon.svg" alt="" width={88} height={88} />
      </div>
      <div className={styles.brandCopy}>
        <span className={styles.brandName}>{t('brand.name')}</span>
        <span className={styles.brandTitle}>{t('login.brandTitle')}</span>
        <span className={styles.brandSubtitle}>{t('login.brandSubtitle')}</span>
      </div>
      <span className={styles.tagline}>{t('login.tagline')}</span>
    </section>
  );
}
