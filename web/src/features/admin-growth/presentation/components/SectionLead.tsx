'use client';

import { useI18n } from '@/i18n';
import type { Plain } from '../plain-text';
import styles from './growth.module.css';

/** Opens a section with one plain sentence, an optional named best and worst, and what it means. */
export function SectionLead({
  lead,
  names,
  means,
}: {
  lead: Plain;
  names?: Plain | null;
  means: string;
}) {
  const { t } = useI18n();

  return (
    <div className={styles.leadBlock}>
      <p className={styles.lead}>{t(lead.key, lead.vars)}</p>
      {names ? <p className={styles.leadNames}>{t(names.key, names.vars)}</p> : null}
      <p className={styles.caption}>
        {t('admin.plain.whatMeans')}
        {': '}
        {means}
      </p>
    </div>
  );
}
