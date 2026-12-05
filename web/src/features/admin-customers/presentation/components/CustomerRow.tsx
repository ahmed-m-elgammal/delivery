'use client';

import { Pill } from '@/components/ui/Pill';
import { useI18n } from '@/i18n';
import { formatCount, formatDate, formatPlural } from '@/lib/format';
import type { AdminCustomer } from '../../domain/customers';
import { customerHintKey } from '../plain-customers';
import styles from './customers.module.css';

export function CustomerRow({ customer, flagAt }: { customer: AdminCustomer; flagAt: number }) {
  const { t, locale } = useI18n();
  const name = customer.name || customer.email || customer.id;
  const lastOrder = customer.lastOrderAt ? formatDate(customer.lastOrderAt.slice(0, 10), locale) : null;
  return (
    <li className={`${styles.row} ${customer.flagged ? styles.rowFlagged : ''}`}>
      <div className={styles.identity}>
        <span className={styles.name}>{name}</span>
        <span className={styles.meta} dir="ltr">
          {[customer.email, customer.phone].filter(Boolean).join(' · ')}
        </span>
        <span className={styles.rowHint}>{t(customerHintKey(customer))}</span>
      </div>
      <div className={styles.pills}>
        {customer.flagged ? (
          <Pill tone="error">
            {t('admin.customers.flagged', { count: formatCount(flagAt, locale) })}
          </Pill>
        ) : null}
        {customer.isBlocked ? <Pill tone="error">{t('admin.customers.blocked')}</Pill> : null}
      </div>
      <dl className={styles.facts}>
        <div className={styles.fact}>
          <dt>{t('admin.customers.orders')}</dt>
          <dd>{formatCount(customer.orders, locale)}</dd>
        </div>
        <div className={styles.fact}>
          <dt>{t('admin.customers.delivered')}</dt>
          <dd>{formatCount(customer.delivered, locale)}</dd>
        </div>
        <div className={styles.fact}>
          <dt>{t('admin.customers.lost')}</dt>
          <dd>{formatCount(customer.lost, locale)}</dd>
        </div>
        <div className={styles.fact}>
          <dt>{t('admin.customers.refusals')}</dt>
          <dd className={customer.flagged ? styles.refusalsFlagged : undefined}>
            {formatCount(customer.refusals, locale)}
          </dd>
        </div>
        <div className={styles.fact}>
          <dt>{t('admin.customers.lastOrder')}</dt>
          <dd>{lastOrder ?? t('admin.customers.never')}</dd>
        </div>
      </dl>
      {customer.refusalsTotal > customer.refusals ? (
        <span className={styles.meta}>
          {formatPlural(customer.refusalsTotal - customer.refusals, locale, t, {
            one: 'admin.customers.olderRefusalsOne',
            two: 'admin.customers.olderRefusalsTwo',
            few: 'admin.customers.olderRefusalsFew',
            many: 'admin.customers.olderRefusalsMany',
          })}
        </span>
      ) : null}
    </li>
  );
}
