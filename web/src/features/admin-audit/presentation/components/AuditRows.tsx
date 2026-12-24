'use client';

// One row of the trail: when, who, what, on what, and the details the action
// wrote. A table row rather than a card, so a run of actions reads down the
// columns and the newest one sits at the top.
import { Avatar } from '@/components/ui/Avatar';
import { TableCell, TableRow } from '@/components/ui/Table';
import { ordersHref, ridersHref } from '@/components/ui/admin-links';
import { useI18n, type Locale } from '@/i18n';
import { formatAmountFromPiasters, formatClock, formatDate, localDay } from '@/lib/format';
import {
  AUDIT_ACTIONS,
  actorNameOr,
  describeDiff,
  type DiffSegment,
  humanizeAction,
  humanizeCode,
  recordCell,
  shortId,
  type AuditEntry,
} from '../../domain/audit';
import styles from './audit.module.css';

const KNOWN_ACTIONS: string[] = [...AUDIT_ACTIONS];

/**
 * One segment of a list value as a statement: `Food: Customer`, or
 * `Food due to the vendor: Customer -80 EGP`. A payer on its own, or a ledger
 * row as JSON, tells an admin that something changed and not what.
 */
function segmentText(
  segment: DiffSegment,
  t: (key: string) => string,
  locale: Locale,
  unit: string,
): string {
  const name = segment.labelKey ? t(segment.labelKey) : segment.labelText ?? '';
  const value = segment.valueKey ? t(segment.valueKey) : segment.valueText ?? '';
  const money =
    segment.piasters === undefined
      ? ''
      : [
          `${formatAmountFromPiasters(segment.piasters, locale)} ${unit}`,
          // a bare minus sign does not say whether the account was charged or
          // released, which is the question the row exists to answer
          segment.piasters < 0 ? t('admin.audit.moneyReleased') : t('admin.audit.moneyCharged'),
        ].join(' ');
  const tail = [value, money].filter(Boolean).join(' ');
  return name && tail ? `${name}: ${tail}` : name || tail;
}
/** A raw timestamp in the details reads as a date and a clock instead. */
const ISO_DAY = /^\d{4}-\d{2}-\d{2}T/;

export function AuditRow({ entry }: { entry: AuditEntry }) {
  const { t, locale } = useI18n();
  const pairs = describeDiff(entry.diff, entry.orderCode);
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
          {/* The order the row is about, as the code the server resolved for it:
              the way an operator asks the question is the order number, so the
              number is the way into the order itself. */}
          {entry.orderCode ? (
            <a
              className={`${styles.link} ${styles.linkTarget}`}
              href={ordersHref({ q: entry.orderCode })}
              title={t('admin.audit.openOrder')}
            >
              <bdi dir="ltr">{entry.orderCode}</bdi>
            </a>
          ) : null}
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
                {pair.key === 'rider_id' && pair.value !== '' ? (
                  // the rider an action names is a person the admin may need to
                  // look at, so the id opens the riders screen on that rider
                  <a
                    className={styles.link}
                    href={ridersHref(pair.value)}
                    title={t('admin.audit.openRider')}
                  >
                    <bdi dir="ltr">{shortId(pair.value)}</bdi>
                  </a>
                ) : (
                  <bdi>
                  {pair.segments && pair.segments.length > 0
                    ? pair.segments
                        .map((segment) => segmentText(segment, t, locale, t('common.egp')))
                        .join(' · ')
                    : pair.valueLabelKey
                      ? t(pair.valueLabelKey)
                      : ISO_DAY.test(pair.value)
                        ? `${formatDate(localDay(pair.value), locale)} · ${formatClock(pair.value, locale)}`
                        : pair.value}
                  </bdi>
                )}
              </span>
            ))}
          </span>
        )}
      </TableCell>
    </TableRow>
  );
}
