'use client';

import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
  TableRowHeader,
} from '@/components/ui/Table';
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

/** The stage medians and p90s for a set of rows, with the late share beside them. */
export function TimingTable({ rows, firstColumn }: { rows: Row[]; firstColumn: 'day' | 'name' }) {
  const { t, locale } = useI18n();

  if (rows.length === 0) {
    return <p className={styles.hint}>{t('admin.ops.timing.none')}</p>;
  }

  return (
    <Table plain label={t(firstColumn === 'day' ? 'admin.ops.timing.byDay' : 'admin.ops.timing.colWho')}>
      <TableHead>
        <TableRow>
          <TableHeaderCell>{t(firstColumn === 'day' ? 'admin.ops.timing.colDay' : 'admin.ops.timing.colWho')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.ops.timing.colDelivered')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.ops.timing.colAccept')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.ops.timing.colPrep')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.ops.timing.colRide')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.ops.timing.colTotal')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.ops.timing.colLate')}</TableHeaderCell>
        </TableRow>
      </TableHead>
      <TableBody>
        {rows.map((row) => (
          <TableRow key={row.id ?? row.day}>
            <TableRowHeader>{row.name ?? row.day}</TableRowHeader>
            <TableCell numeric>{formatCount(row.delivered, locale)}</TableCell>
            <TableCell numeric>
              {minutesText(row.acceptMed, t, locale)}
              <span className={styles.p90}>{minutesText(row.acceptP90, t, locale)}</span>
            </TableCell>
            <TableCell numeric>
              {minutesText(row.prepMed, t, locale)}
              <span className={styles.p90}>{minutesText(row.prepP90, t, locale)}</span>
            </TableCell>
            <TableCell numeric>
              {minutesText(row.rideMed, t, locale)}
              <span className={styles.p90}>{minutesText(row.rideP90, t, locale)}</span>
            </TableCell>
            <TableCell numeric>
              {minutesText(row.totalMed, t, locale)}
              <span className={styles.p90}>{minutesText(row.totalP90, t, locale)}</span>
            </TableCell>
            <TableCell numeric>{percentText(row.lateShare, t, locale)}</TableCell>
          </TableRow>
        ))}
      </TableBody>
    </Table>
  );
}
