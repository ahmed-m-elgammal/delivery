'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { BarList } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { InsightCard, InsightCharts, InsightDetails, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { useI18n } from '@/i18n';
import { formatCount, formatDay, formatDecimal } from '@/lib/format';
import { longestStage, slowest, stageMinutes } from '../../domain/ops-insight';
import { timingIsEmpty, type OpsTiming } from '../../domain/ops';
import { minutesText, percentText } from '../cell-text';
import { countNoun } from '../../domain/counts-copy';
import styles from './ops.module.css';
import { TimingTable } from './TimingTable';

const TOP = 6;

/** Q7: how long each stage takes, and how much of it runs late. */
export function TimingCard({ timing }: { timing: OpsTiming }) {
  const { t, locale } = useI18n();
  const overall = timing.overall;
  const title = t('admin.ops.timing.title');
  const meta = t(`admin.ops.period.${timing.period}`);

  if (timingIsEmpty(timing) || !overall) {
    return (
      <InsightCard title={title} meta={meta}>
        <EmptyState title={t('admin.ops.timing.empty')} hint={t('admin.ops.timing.emptyHint')} />
      </InsightCard>
    );
  }

  const minutes = (value: number | null) => minutesText(value, t, locale);
  const vendors = slowest(timing.byVendor.map((row) => ({ ...row, name: locale === 'ar' ? row.nameAr : row.nameEn })));
  const riders = slowest(timing.byRider);
  const names = [
    vendors[0]
      ? t('admin.opsplain.timing.slowVendor', { name: vendors[0].name, value: minutes(vendors[0].totalMed) })
      : null,
    riders[0]
      ? t('admin.opsplain.timing.slowRider', { name: riders[0].name, value: minutes(riders[0].totalMed) })
      : null,
  ].filter((part): part is string => part !== null);
  const longest = longestStage(timing);
  const points: ChartPoint[] = [...timing.byDay]
    .filter((row) => row.totalMed !== null)
    .sort((a, b) => a.day.localeCompare(b.day))
    .map((row) => ({ label: formatDay(row.day, locale), value: row.totalMed ?? 0, secondary: row.totalP90 ?? 0 }));
  const minuteValue = (value: number) => t('admin.ops.minutes', { value: formatDecimal(value, locale) });

  return (
    <InsightCard title={title} meta={meta}>
      <InsightLead
        lead={t(overall.lateShare === null ? 'admin.opsplain.timing.leadNoLate' : 'admin.opsplain.timing.lead', {
          delivered: countNoun(t, locale, overall.delivered, 'order'),
          med: minutes(overall.totalMed),
          p90: minutes(overall.totalP90),
          late: percentText(overall.lateShare, t, locale),
        })}
        names={names.length > 0 ? names.join(' ') : null}
        means={t(longest ? `admin.opsplain.timing.means.${longest}` : 'admin.opsplain.timing.means.none')}
      />
      <InsightTiles>
        <InsightTile label={t('admin.ops.timing.delivered')} value={formatCount(overall.delivered, locale)} />
        <InsightTile label={t('admin.ops.timing.totalMed')} value={minutes(overall.totalMed)} />
        <InsightTile label={t('admin.ops.timing.totalP90')} value={minutes(overall.totalP90)} />
        <InsightTile
          label={t('admin.ops.timing.late')}
          value={percentText(overall.lateShare, t, locale)}
          hint={t('admin.ops.timing.shares', {
            accept: percentText(overall.acceptLateShare, t, locale),
            vendor: percentText(overall.vendorLateShare, t, locale),
            rider: percentText(overall.riderLateShare, t, locale),
          })}
        />
      </InsightTiles>

      {points.length > 1 ? (
        <AreaChart
          points={points}
          primaryName={t('admin.opsplain.timing.chartTypical')}
          secondaryName={t('admin.opsplain.timing.chartSlow')}
          formatValue={minuteValue}
        />
      ) : null}

      <InsightCharts>
        <div>
          <h3 className={styles.subTitle}>{t('admin.opsplain.timing.stages')}</h3>
          <BarList
            items={stageMinutes(timing).map((stage) => ({
              id: stage.id,
              label: t(`admin.opsplain.stage.${stage.id}`),
              value: stage.minutes,
            }))}
            formatValue={minuteValue}
            emptyLabel={t('admin.ops.timing.none')}
          />
        </div>
        <div>
          <h3 className={styles.subTitle}>{t('admin.opsplain.timing.slowVendors')}</h3>
          <BarList
            items={vendors.slice(0, TOP).map((row) => ({ id: row.id, label: row.name, value: row.totalMed ?? 0 }))}
            formatValue={minuteValue}
            emptyLabel={t('admin.ops.timing.none')}
          />
        </div>
      </InsightCharts>

      <InsightDetails>
        <p className={styles.note}>
          {t('admin.ops.timing.thresholds', {
            accept: minutes(timing.lateAcceptMin),
            delivery: minutes(timing.lateDeliveryMin),
            grace: minutes(timing.latePrepGraceMin),
          })}
        </p>
        <h3 className={styles.subTitle}>{t('admin.ops.timing.byDay')}</h3>
        <TimingTable rows={timing.byDay} firstColumn="day" />
        <h3 className={styles.subTitle}>{t('admin.ops.timing.byVendor')}</h3>
        <TimingTable rows={timing.byVendor.map((row) => ({ ...row, name: locale === 'ar' ? row.nameAr : row.nameEn }))} firstColumn="name" />
        <h3 className={styles.subTitle}>{t('admin.ops.timing.byRider')}</h3>
        <TimingTable rows={timing.byRider} firstColumn="name" />
      </InsightDetails>
    </InsightCard>
  );
}
