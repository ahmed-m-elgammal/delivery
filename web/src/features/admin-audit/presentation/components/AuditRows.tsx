'use client';

import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatDate } from '@/lib/format';
import { AUDIT_ACTIONS, describeDiff, localDay, type AuditEntry } from '../../domain/audit';
import styles from './audit.module.css';

const KNOWN_ACTIONS: string[] = [...AUDIT_ACTIONS];

/** One row of the trail: when, who, what, and the details the action wrote. */
export function AuditRow({ entry }: { entry: AuditEntry }) {
  const { t, locale } = useI18n();
  const pairs = describeDiff(entry.diff);
  const known = KNOWN_ACTIONS.includes(entry.action);

  return (
    <li className={styles.row}>
      <div className={styles.rowHead}>
        <span className={styles.action}>{known ? t(`admin.audit.action.${entry.action}`) : entry.action}</span>
        <span className={styles.when}>
          {formatDate(localDay(entry.at), locale)} · {formatClock(entry.at, locale)}
        </span>
      </div>
      <div className={styles.rowMeta}>
        <span className={styles.actor}>{entry.actorName ?? t('admin.audit.actorUnknown')}</span>
        {entry.tableName ? (
          <span className={styles.target}>
            {entry.tableName}
            {entry.rowId ? ` · ${entry.rowId}` : ''}
          </span>
        ) : null}
        <span className={styles.id}>#{formatCount(Number(entry.id), locale)}</span>
      </div>
      {pairs.length === 0 ? (
        <p className={styles.noDetails}>{t('admin.audit.noDetails')}</p>
      ) : (
        <dl className={styles.diff}>
          {pairs.map((pair) => (
            <div key={pair.key} className={styles.pair} dir="auto">
              <dt>{pair.keyLabelKey ? t(pair.keyLabelKey) : pair.key}</dt>
              <dd>
                <bdi>{pair.valueLabelKey ? t(pair.valueLabelKey) : pair.value}</bdi>
              </dd>
            </div>
          ))}
        </dl>
      )}
    </li>
  );
}
