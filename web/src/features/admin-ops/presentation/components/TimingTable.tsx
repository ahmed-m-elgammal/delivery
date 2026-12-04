'use client';

import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { TimingRow } from '../../domain/ops';
import { minutesText, percentText } from '../cell-text';
import styles from './ops.module.css';

interface Row extends TimingRow {
  id?: string;
  day?: string;
  name?: string;
}

/** The stage medians and p90s for a set of rows, with the late shares beside them. */
export function TimingTable({ rows, firstColumn }: { rows: Row[]; firstColumn: 'day' | 'name' }) {
  const { t, locale } = useI18n();

  if (rows.length === 0) {
    return <p className={styles.hint}>{t('admin.ops.timing.none')}</p>;
  }

  return (
    <div className={styles.tableWrap}>
      <table className={styles.table}>
        <thead>
          <tr>
            <th scope="col">{t(firstColumn === 'day' ? 'admin.ops.timing.colDay' : 'admin.ops.timing.colWho')}</th>
            <th scope="col">{t('admin.ops.timing.colDelivered')}</th>
            <th scope="col">{t('admin.ops.timing.colAccept')}</th>
            <th scope="col">{t('admin.ops.timing.colPrep')}</th>
            <th scope="col">{t('admin.ops.timing.colRide')}</th>
            <th scope="col">{t('admin.ops.timing.colTotal')}</th>
            <th scope="col">{t('admin.ops.timing.colLate')}</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.id ?? row.day}>
              <th scope="row">{row.name ?? row.day}</th>
              <td>{formatCount(row.delivered, locale)}</td>
              <td>
                {minutesText(row.acceptMed, t, locale)}
                <span className={styles.p90}>{minutesText(row.acceptP90, t, locale)}</span>
              </td>
              <td>
                {minutesText(row.prepMed, t, locale)}
                <span className={styles.p90}>{minutesText(row.prepP90, t, locale)}</span>
              </td>
              <td>
                {minutesText(row.rideMed, t, locale)}
                <span className={styles.p90}>{minutesText(row.rideP90, t, locale)}</span>
              </td>
              <td>
                {minutesText(row.totalMed, t, locale)}
                <span className={styles.p90}>{minutesText(row.totalP90, t, locale)}</span>
              </td>
              <td>{percentText(row.lateShare, t, locale)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
