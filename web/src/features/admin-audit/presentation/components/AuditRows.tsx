'use client';

import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatDate } from '@/lib/format';
import { AUDIT_ACTIONS, describeDiff, humanizeAction, humanizeCode, localDay, type AuditEntry } from '../../domain/audit';
import styles from './audit.module.css';

const KNOWN_ACTIONS: string[] = [...AUDIT_ACTIONS];
/** A raw timestamp in the details reads as a date and a clock instead. */
const ISO_DAY = /^\d{4}-\d{2}-\d{2}T/;

/** One row of the trail: when, who, what, and the details the action wrote. */
export function AuditRow({ entry }: { entry: AuditEntry }) {
  const { t, locale } = useI18n();
  const pairs = describeDiff(entry.diff);
  const known = KNOWN_ACTIONS.includes(entry.action);

  return (
    <li className={styles.row}>
      <div className={styles.rowHead}>
        <span className={styles.action}>
          {known ? t(`admin.audit.action.${entry.action}`) : humanizeAction(entry.action)}
        </span>
        <span className={styles.when}>
          {formatDate(localDay(entry.at), locale)} · {formatClock(entry.at, locale)}
        </span>
      </div>
      <div className={styles.rowMeta}>
        <span className={styles.actor}>{entry.actorName ?? t('admin.audit.actorUnknown')}</span>
        {entry.tableName ? (
          <span className={styles.target}>
            {humanizeCode(entry.tableName)}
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
                <bdi>
                  {pair.valueLabelKey
                    ? t(pair.valueLabelKey)
                    : ISO_DAY.test(pair.value)
                      ? `${formatDate(localDay(pair.value), locale)} · ${formatClock(pair.value, locale)}`
                      : pair.value}
                </bdi>
              </dd>
            </div>
          ))}
        </dl>
      )}
    </li>
  );
}
