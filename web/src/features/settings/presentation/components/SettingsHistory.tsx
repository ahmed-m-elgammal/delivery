'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatClock, formatDate } from '@/lib/format';
import { definitionFor } from '../../domain/setting-definitions';
import type { SettingHistoryEntry } from '../../domain/settings-repository';
import { valueText, westernDigits } from './setting-labels';
import styles from './settings.module.css';

/** The last saved changes, newest first: what changed, from what, by whom, when. */
export function SettingsHistory({ entries }: { entries: SettingHistoryEntry[] }) {
  const { t, locale } = useI18n();

  return (
    <section className={styles.card} aria-labelledby="settings-history">
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle} id="settings-history">
          {t('admin.settings.history.title')}
        </h2>
      </header>
      {entries.length === 0 ? (
        <EmptyState title={t('admin.settings.history.empty')} hint={t('admin.settings.history.emptyHint')} />
      ) : (
        <ul className={styles.rows}>
          {entries.map((entry) => {
            const def = definitionFor(entry.key);
            const label = def ? t(`admin.settings.s.${entry.key}.label`) : entry.key;
            const change = def
              ? t('admin.settings.history.change', {
                  from: valueText(def, entry.oldValue, t, locale),
                  to: valueText(def, entry.newValue, t, locale),
                })
              : '';
            const name = entry.changedBy ?? t('admin.settings.history.unknownUser');
            return (
              <li key={entry.id} className={styles.row}>
                <div className={styles.rowText}>
                  <span className={styles.rowLabel}>{label}</span>
                  <span className={styles.rowHint}>{change}</span>
                </div>
                <div className={styles.historyMeta}>
                  <span>{t('admin.settings.history.by', { name })}</span>
                  <span>
                    {westernDigits(`${formatDate(entry.at.slice(0, 10), locale)} ${formatClock(entry.at, locale)}`)}
                  </span>
                </div>
              </li>
            );
          })}
        </ul>
      )}
    </section>
  );
}
