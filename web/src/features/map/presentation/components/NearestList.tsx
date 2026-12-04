'use client';

import { useI18n } from '@/i18n';
import { distanceLabel } from '../../domain/distanceLabel';
import type { WithDistance } from '../../domain/geo';
import styles from './map.module.css';

interface Named {
  id: string;
  name: string;
}

const VISIBLE_ROWS = 50;

/** Vendors in the order the caller sorted them, each with its distance. Only the first rows are drawn. */
export function NearestList({ rows }: { rows: readonly WithDistance<Named>[] }) {
  const { t, locale } = useI18n();
  if (rows.length === 0) return <p className={styles.hint}>{t('map.nearest.empty')}</p>;

  return (
    <ul className={styles.list}>
      {rows.slice(0, VISIBLE_ROWS).map(({ item, distanceKm }) => {
        const label = distanceKm === null ? null : distanceLabel(distanceKm, locale);
        return (
          <li key={item.id} className={styles.row}>
            <span>{item.name}</span>
            <span className={styles.distance}>
              {label ? t(label.key, { value: label.value }) : t('map.nearest.noPin')}
            </span>
          </li>
        );
      })}
    </ul>
  );
}
