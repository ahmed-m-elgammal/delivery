'use client';

// The customers table: one row per customer, the figures that decide whether
// they are flagged, and the state the server sent. A row that needs the admin
// carries a rule down its start edge, so the eye finds it without reading the
// state column first.
import { Pill } from '@/components/ui/Pill';
import {
  Table,
  TableBody,
  TableCell,
  TableHeaderCell,
  TableHead,
  TableRow,
} from '@/components/ui/Table';
import { useI18n } from '@/i18n';
import { formatCount, formatDate, localDay } from '@/lib/format';
import type { AdminCustomer } from '../../domain/customers';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { customerHintKey } from '../plain-customers';
import styles from './customers.module.css';

export function CustomerTable({
  rows,
  windowDays,
}: {
  rows: AdminCustomer[];
  windowDays: number;
}) {
  const { t, locale } = useI18n();
  const count = (value: number) => formatCount(value, locale);
  const days = countNoun(t, locale, windowDays, 'lastDays');

  return (
    <Table plain label={t('admin.customers.title')}>
      <TableHead>
        <TableRow>
          <TableHeaderCell>{t('admin.customers.colCustomer')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.customers.colOrders')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.customers.colDelivered')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.customers.colLost')}</TableHeaderCell>
          <TableHeaderCell numeric>{t('admin.customers.refusals', { days })}</TableHeaderCell>
          <TableHeaderCell>{t('admin.customers.colLastOrder')}</TableHeaderCell>
          <TableHeaderCell>{t('admin.customers.colState')}</TableHeaderCell>
        </TableRow>
      </TableHead>
      <TableBody>
        {rows.map((customer) => {
          const name = customer.name || customer.email || customer.id;
          const contact = [customer.email, customer.phone].filter(Boolean).join(' · ');
          const flagged = customer.flagged || customer.isBlocked;
          return (
            <TableRow key={customer.id}>
              <TableCell wrap>
                <div className={flagged ? `${styles.identity} ${styles.identityFlagged}` : styles.identity}>
                  <span className={styles.name}>{name}</span>
                  {contact ? (
                    <span className={styles.meta} dir="ltr">
                      {contact}
                    </span>
                  ) : null}
                  <span className={styles.rowHint}>{t(customerHintKey(customer))}</span>
                </div>
              </TableCell>
              <TableCell numeric>{count(customer.orders)}</TableCell>
              <TableCell numeric>{count(customer.delivered)}</TableCell>
              <TableCell numeric muted>{count(customer.lost)}</TableCell>
              <TableCell numeric>
                <span className={customer.flagged ? styles.refusalsFlagged : undefined}>
                  {count(customer.refusals)}
                </span>
              </TableCell>
              <TableCell muted>
                {customer.lastOrderAt ? formatDate(localDay(customer.lastOrderAt), locale) : t('admin.customers.never')}
              </TableCell>
              <TableCell>
                <div className={styles.pills}>
                  {customer.flagged ? (
                    <Pill tone="error" dot>
                      {t('admin.customers.stateFlagged')}
                    </Pill>
                  ) : null}
                  {customer.isBlocked ? (
                    <Pill tone="error" dot>
                      {t('admin.customers.stateBlocked')}
                    </Pill>
                  ) : null}
                  {flagged ? null : <span className={styles.meta}>{t('admin.customers.stateOk')}</span>}
                </div>
              </TableCell>
            </TableRow>
          );
        })}
      </TableBody>
    </Table>
  );
}
