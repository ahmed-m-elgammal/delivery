'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { LinkButton } from '@/components/ui/LinkButton';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatCount, formatDecimal } from '@/lib/format';
import { useI18n } from '@/i18n';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { INSIGHTS_PERIODS, barPercent, itemName, type Bucket } from '../../domain/insights';
import type { InsightsState } from '../useInsights';
import styles from './insights.module.css';

/** Egypt's week starts on Saturday; dow 0 is Sunday. */
const WEEK_ORDER = [6, 0, 1, 2, 3, 4, 5];

function Stat({ label, children, hint }: { label: string; children: React.ReactNode; hint?: string }) {
  return (
    <div className={styles.stat}>
      <span className={styles.statLabel}>{label}</span>
      <span className={styles.statValue}>{children}</span>
      {hint ? <span className={styles.hint}>{hint}</span> : null}
    </div>
  );
}

export function InsightsView({ state }: { state: InsightsState }) {
  const { t, locale } = useI18n();
  const { insights } = state;
  const percent = (value: number | null) =>
    value === null ? t('insights.none') : t('insights.percent', { value: formatDecimal(value, locale) });

  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('insights.error')} hint={t('insights.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  const maxHour = Math.max(0, ...insights.byHour.map((b) => b.orders));
  const maxDay = Math.max(0, ...insights.byWeekday.map((b) => b.orders));
  const maxItem = Math.max(0, ...insights.topItems.map((i) => i.quantity));
  const empty = insights.received === 0;

  const hourLabel = (b: Bucket) => `${formatCount(b.index, locale)}:00`;

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('insights.subtitle')}</p>
        <div className={styles.filters} role="group" aria-label={t('insights.periodLabel')}>
          {INSIGHTS_PERIODS.map((period) => (
            <button
              key={period}
              type="button"
              className={`${styles.filter} ${state.period === period ? styles.filterActive : ''}`}
              aria-pressed={state.period === period}
              onClick={() => state.setPeriod(period)}
            >
              {t(`insights.period.${period}`)}
            </button>
          ))}
        </div>
      </header>

      {state.status === 'loading' ? <p className={styles.subtitle}>{t('common.loading')}</p> : null}

      {state.status === 'ready' && empty ? (
        <EmptyState
          title={t('insights.empty')}
          hint={t('insights.emptyHint')}
          action={
            <LinkButton href="/menu/">{t('insights.emptyAction')}</LinkButton>
          }
        />
      ) : null}

      {state.status === 'ready' && !empty ? (
        <>
          <section className={styles.stats}>
            <Stat label={t('insights.sales')} hint={t('insights.salesHint')}>
              <PriceLabel piasters={insights.salesPiasters} />
            </Stat>
            <Stat label={t('insights.orders')}>{formatCount(insights.orders, locale)}</Stat>
            <Stat label={t('insights.basket')} hint={t('insights.basketHint')}>
              <PriceLabel piasters={insights.avgBasketPiasters} />
            </Stat>
            <Stat
              label={t('insights.rejectRate')}
              hint={t('insights.countOf', {
                count: countNoun(t, locale, insights.rejected, 'order'),
                total: countNoun(t, locale, insights.received, 'order'),
              })}
            >
              {percent(insights.rejectRate)}
            </Stat>
            <Stat
              label={t('insights.cancelRate')}
              hint={t('insights.countOf', {
                count: countNoun(t, locale, insights.cancelled, 'order'),
                total: countNoun(t, locale, insights.received, 'order'),
              })}
            >
              {percent(insights.cancelRate)}
            </Stat>
          </section>

          <section className={styles.card}>
            <h2 className={styles.cardTitle}>{t('insights.topItems')}</h2>
            {insights.topItems.length === 0 ? (
              <p className={styles.hint}>{t('insights.noItems')}</p>
            ) : (
              <ol className={styles.items}>
                {insights.topItems.map((item) => (
                  <li key={item.itemId} className={styles.itemRow}>
                    <span className={styles.itemName}>{itemName(item, locale)}</span>
                    <span className={styles.track}>
                      <span className={styles.fill} style={{ width: `${barPercent(item.quantity, maxItem)}%` }} />
                    </span>
                    <span className={styles.itemQty}>
                      {t('insights.soldCount', { count: formatCount(item.quantity, locale) })}
                    </span>
                    <span className={styles.itemSales}>
                      <PriceLabel piasters={item.salesPiasters} />
                    </span>
                  </li>
                ))}
              </ol>
            )}
          </section>

          <section className={styles.card}>
            <h2 className={styles.cardTitle}>{t('insights.byHour')}</h2>
            <p className={styles.hint}>{t('insights.byHourHint')}</p>
            <div className={styles.columns} role="list">
              {insights.byHour.map((b) => (
                <div
                  key={b.index}
                  className={styles.column}
                  role="listitem"
                  title={`${hourLabel(b)}: ${formatCount(b.orders, locale)}`}
                >
                  <span className={styles.columnCount}>{b.orders > 0 ? formatCount(b.orders, locale) : ''}</span>
                  <span className={styles.columnTrack}>
                    <span className={styles.columnFill} style={{ height: `${barPercent(b.orders, maxHour)}%` }} />
                  </span>
                  <span className={styles.columnLabel}>{b.index % 3 === 0 ? formatCount(b.index, locale) : ''}</span>
                </div>
              ))}
            </div>
          </section>

          <section className={styles.card}>
            <h2 className={styles.cardTitle}>{t('insights.byWeekday')}</h2>
            <ul className={styles.days}>
              {WEEK_ORDER.map((dow) => {
                const b = insights.byWeekday[dow];
                return (
                  <li key={dow} className={styles.dayRow}>
                    <span className={styles.dayName}>{t(`insights.day.${dow}`)}</span>
                    <span className={styles.track}>
                      <span className={styles.fill} style={{ width: `${barPercent(b.orders, maxDay)}%` }} />
                    </span>
                    <span className={styles.itemQty}>{formatCount(b.orders, locale)}</span>
                  </li>
                );
              })}
            </ul>
          </section>
        </>
      ) : null}
    </div>
  );
}
