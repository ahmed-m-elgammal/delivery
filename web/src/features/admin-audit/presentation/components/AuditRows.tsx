'use client';

// One row of the trail: when, who, what, on what, and the details the action
// wrote. A table row rather than a card, so a run of actions reads down the
// columns and the newest one sits at the top.
import { Avatar } from '@/components/ui/Avatar';
import { TableCell, TableRow } from '@/components/ui/Table';
import { useI18n } from '@/i18n';
import { formatClock, formatDate, localDay } from '@/lib/format';
import {
  AUDIT_ACTIONS,
  actorNameOr,
  describeDiff,
  humanizeAction,
  humanizeCode,
  recordCell,
  type AuditEntry,
} from '../../domain/audit';
import styles from './audit.module.css';

const KNOWN_ACTIONS: string[] = [...AUDIT_ACTIONS];
/** A raw timestamp in the details reads as a date and a clock instead. */
const ISO_DAY = /^\d{4}-\d{2}-\d{2}T/;

export function AuditRow({ entry }: { entry: AuditEntry }) {
  const { t, locale } = useI18n();
  const pairs = describeDiff(entry.diff);
  const known = KNOWN_ACTIONS.includes(entry.action);
  const actor = actorNameOr(entry.actorName, entry.actorId, t('admin.audit.actorUnknown'));

  return (
    <TableRow>
      <TableCell muted>
        <span className={styles.when}>
          <span>{formatDate(localDay(entry.at), locale)}</span>
          <span>{formatClock(entry.at, locale)}</span>
        </span>
      </TableCell>
      <TableCell>
        <span className={styles.who}>
          <Avatar
            label={actor}
            name={entry.actorName ?? undefined}
            seed={entry.actorId ?? actor}
            size="sm"
          />
          <span>{actor}</span>
        </span>
      </TableCell>
      <TableCell>
        {known ? t(`admin.audit.action.${entry.action}`) : humanizeAction(entry.action)}
      </TableCell>
      <TableCell muted>
        <span className={styles.target}>
          {/* A table name is the database's own identifier, so Arabic keeps it
              as it is (isolated) instead of reading English words inside an
              Arabic row; English reads it as words. */}
          {entry.tableName ? (
            locale === 'ar' ? (
              <bdi dir="ltr">{entry.tableName}</bdi>
            ) : (
              <span>{humanizeCode(entry.tableName)}</span>
            )
          ) : null}
          {entry.rowId ? <bdi dir="ltr">{entry.rowId}</bdi> : null}
          <span className={styles.record}>
            <bdi dir="ltr">{recordCell(entry.id)}</bdi>
          </span>
        </span>
      </TableCell>
      <TableCell wrap>
        {pairs.length === 0 ? (
          <span className={styles.noDetails}>{t('admin.audit.noDetails')}</span>
        ) : (
          <span className={styles.details}>
            {pairs.map((pair) => (
              <span key={pair.key} className={styles.pair}>
                <span className={styles.pairKey}>
                  {pair.keyLabelKey ? t(pair.keyLabelKey) : pair.key}
                </span>
                <bdi>
                  {pair.valueLabelKey
                    ? t(pair.valueLabelKey)
                    : ISO_DAY.test(pair.value)
                      ? `${formatDate(localDay(pair.value), locale)} · ${formatClock(pair.value, locale)}`
                      : pair.value}
                </bdi>
              </span>
            ))}
          </span>
        )}
      </TableCell>
    </TableRow>
  );
}
