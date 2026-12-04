'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { promoIsEmpty, type PromoEffect } from '../../domain/growth';
import { moneyText, rateText, countText } from '../cell-text';
import styles from './growth.module.css';

/** Q4: what platform promos cost, and whether the customers came back. */
export function PromoEffectCard({ promo }: { promo: PromoEffect }) {
  const { t, locale } = useI18n();

  if (promoIsEmpty(promo)) {
    return (
      <section className={styles.card}>
        <header className={styles.cardHead}>
          <h2 className={styles.cardTitle}>{t('admin.growth.promo.title')}</h2>
        </header>
        <EmptyState title={t('admin.growth.promo.empty')} hint={t('admin.growth.promo.emptyHint')} />
      </section>
    );
  }

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.growth.promo.title')}</h2>
        <span className={styles.cardMeta}>
          {t('admin.growth.promo.window', { days: promo.windowDays })}
        </span>
      </header>
      <p className={styles.note}>{t('admin.growth.promo.note')}</p>
      <div className={styles.tiles}>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.growth.promo.cost')}</span>
          <span className={styles.tileValue}>{moneyText(promo.total.costPiasters, t, locale)}</span>
          <span className={styles.tileHint}>
            {t('admin.growth.promo.uses', { count: countText(promo.total.uses, locale) })}
          </span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.growth.promo.repeatRate')}</span>
          <span className={styles.tileValue}>{rateText(promo.total.repeatRate, t, locale)}</span>
          <span className={styles.tileHint}>
            {t('admin.growth.promo.baseline', { value: rateText(promo.total.baselineRepeatRate, t, locale) })}
          </span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.growth.promo.customers')}</span>
          <span className={styles.tileValue}>{countText(promo.total.customers, locale)}</span>
          <span className={styles.tileHint}>
            {t('admin.growth.promo.openWindow', { count: countText(promo.total.openWindowCustomers, locale) })}
          </span>
        </div>
      </div>
      <div className={styles.tableWrap}>
        <table className={styles.table}>
          <thead>
            <tr>
              <th scope="col">{t('admin.growth.promo.colCode')}</th>
              <th scope="col">{t('admin.growth.promo.colUses')}</th>
              <th scope="col">{t('admin.growth.promo.colCost')}</th>
              <th scope="col">{t('admin.growth.promo.colCustomers')}</th>
              <th scope="col">{t('admin.growth.promo.colOrdersAfter')}</th>
              <th scope="col">{t('admin.growth.promo.colRepeatRate')}</th>
              <th scope="col">{t('admin.growth.promo.colBaseline')}</th>
            </tr>
          </thead>
          <tbody>
            {promo.promos.map((row) => (
              <tr key={row.promoId}>
                <th scope="row">{row.code}</th>
                <td>{countText(row.uses, locale)}</td>
                <td>{moneyText(row.costPiasters, t, locale)}</td>
                <td>{countText(row.customers, locale)}</td>
                <td>{countText(row.ordersAfter, locale)}</td>
                <td>{rateText(row.repeatRate, t, locale)}</td>
                <td>{rateText(row.baselineRepeatRate, t, locale)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}
