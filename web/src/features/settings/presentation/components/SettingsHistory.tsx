'use client';

// The last saved changes, newest first: what changed, from what to what, by whom
// and when. A table, because these are rows of one shape and an admin reads them
// down a column rather than opening each one.
import { EmptyState } from '@/components/ui/EmptyState';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatClock, formatDate, formatPlural, localDay } from '@/lib/format';
import { definitionFor } from '../../domain/setting-definitions';
import type { SettingHistoryEntry } from '../../domain/settings-repository';
import { valueText } from './setting-labels';
import styles from './settings.module.css';

/** The change log of every setting the dashboard writes. */
export function SettingsHistory({ entries }: { entries: SettingHistoryEntry[] }) {
  const { t, locale } = useI18n();

  return (
    <section className={layout.section} aria-labelledby="settings-history">
      <div className={layout.sectionHead}>
        <div className={layout.sectionTitleWrap}>
          <h2 className={layout.sectionTitle} id="settings-history">
            {t('admin.settings.history.title')}
          </h2>
          <span className={layout.sectionMeta}>
            {formatPlural(entries.length, locale, t, {
              one: 'admin.settings.history.changes.one',
              two: 'admin.settings.history.changes.two',
              few: 'admin.settings.history.changes.few',
              many: 'admin.settings.history.changes.many',
            })}
          </span>
        </div>
      </div>

      {entries.length === 0 ? (
        <EmptyState
          title={t('admin.settings.history.empty')}
          hint={t('admin.settings.history.emptyHint')}
        />
      ) : (
        <Table plain label={t('admin.settings.history.title')}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('admin.settings.history.tableWhen')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.settings.history.tableSetting')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.settings.history.tableChange')}</TableHeaderCell>
              <TableHeaderCell>{t('admin.settings.history.tableWho')}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {entries.map((entry) => {
              const def = definitionFor(entry.key);
              const label = def ? t(`admin.settings.s.${entry.key}.label`) : entry.key;
              return (
                <TableRow key={entry.id}>
                  <TableCell muted>
                    <span className={styles.when}>
                      <span>{formatDate(localDay(entry.at), locale)}</span>
                      <span>{formatClock(entry.at, locale)}</span>
                    </span>
                  </TableCell>
                  <TableCell wrap>{label}</TableCell>
                  <TableCell wrap>
                    {def ? (
                      <span className={styles.change}>
                        <bdi>{valueText(def, entry.oldValue, t, locale)}</bdi>
                        <span className={styles.arrow} aria-hidden="true">
                          →
                        </span>
                        <bdi>{valueText(def, entry.newValue, t, locale)}</bdi>
                      </span>
                    ) : null}
                  </TableCell>
                  <TableCell muted>{entry.changedBy ?? t('admin.settings.history.unknownUser')}</TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      )}
    </section>
  );
}
