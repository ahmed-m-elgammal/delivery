'use client';

import { countNoun } from '@/features/admin-ops/domain/counts-copy';
import { useI18n } from '@/i18n';
import { formatStamp } from '@/lib/format.ts';
import type { AnnouncementsState } from '../useAnnouncements.ts';

/**
 * Everything written, newest first, with what happened to its push. A row that
 * was called back says so; a row that went says how many phones took it and how
 * many tokens the server dropped as dead.
 */
export function SentList({ state }: { state: AnnouncementsState }) {
  const { t, locale } = useI18n();
  // a row with no moment, or one the server wrote badly, says so instead of
  // throwing: formatStamp answers null and the page keeps its feet
  const when = (iso: string) => formatStamp(iso, locale) ?? t('adminNotifications.noSchedule');

  if (state.loading) return <p role="status">{t('common.loading')}</p>;
  if (state.sent.length === 0) return <p>{t('adminNotifications.sentEmpty')}</p>;

  return (
    <ul>
      {state.sent.map((row) => (
        <li key={row.id}>
          <p>{locale === 'ar' ? row.titleAr : row.titleEn}</p>
          <p>{locale === 'ar' ? row.bodyAr : row.bodyEn}</p>
          <p>
            {t('adminNotifications.sentLine', {
              at: when(row.scheduledFor),
              phones: countNoun(t, locale, row.targetCount, 'phone'),
              sentPhones: countNoun(t, locale, row.sentCount ?? 0, 'phone'),
              deadPhones: countNoun(t, locale, row.droppedCount ?? 0, 'deadPhone'),
            })}
          </p>
          <p>
            {row.canceledAt
              ? t('adminNotifications.stateCanceled')
              : t(`adminNotifications.state.${row.state ?? 'pending'}`)}
          </p>
        </li>
      ))}
    </ul>
  );
}
