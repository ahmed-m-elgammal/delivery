'use client';

import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import styles from './orders.module.css';

interface StatTilesProps {
  counts: { new: number; preparing: number; ready: number };
  todaySalesPiasters: number;
}

function StatTile({
  label,
  children,
  alert = false,
}: {
  label: string;
  children: React.ReactNode;
  alert?: boolean;
}) {
  return (
    <div className={styles.stat}>
      <span className={styles.statLabel}>{label}</span>
      <span className={`${styles.statValue} ${alert ? styles.statValueAlert : ''}`}>{children}</span>
    </div>
  );
}

export function StatTiles({ counts, todaySalesPiasters }: StatTilesProps) {
  const { t, locale } = useI18n();
  return (
    <section className={styles.stats} aria-label={t('board.title')}>
      <StatTile label={t('stats.new')} alert={counts.new > 0}>
        {formatCount(counts.new, locale)}
      </StatTile>
      <StatTile label={t('stats.preparing')}>{formatCount(counts.preparing, locale)}</StatTile>
      <StatTile label={t('stats.ready')}>{formatCount(counts.ready, locale)}</StatTile>
      <StatTile label={t('stats.todaySales')}>
        <PriceLabel piasters={todaySalesPiasters} />
      </StatTile>
    </section>
  );
}
