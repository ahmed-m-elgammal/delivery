'use client';

// Map preview: drop a pin, see vendors sort nearest first. Made-up vendors, no
// database. `?n=2000` draws that many, for the performance check.
import { NearestList } from '@/features/map/presentation/components/NearestList';
import { PinPicker } from '@/features/map/presentation/components/PinPicker';
import { useMapPreview } from '@/features/map/presentation/useMapPreview';
import styles from '@/features/map/presentation/components/map.module.css';
import { useI18n } from '@/i18n';

export default function MapPreviewPage() {
  const { t } = useI18n();
  const { picker, vendors, rows } = useMapPreview();

  return (
    <main className={styles.page}>
      <h1 className={styles.title}>{t('map.preview.title')}</h1>
      <p className={styles.hint}>{t('map.preview.intro')}</p>
      <PinPicker state={picker} vendors={vendors} />
      <h2 className={styles.title}>{t('map.nearest.title')}</h2>
      <NearestList rows={rows} />
    </main>
  );
}
