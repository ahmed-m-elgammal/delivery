'use client';

import 'maplibre-gl/dist/maplibre-gl.css';
import { useRef } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import type { GeoPoint } from '../../domain/geo';
import { useMapCanvas, type MapVendorDot } from '../useMapCanvas';
import styles from './map.module.css';

interface MapViewProps {
  vendors?: readonly MapVendorDot[];
  pin?: GeoPoint | null;
  onPinChange?: (point: GeoPoint) => void;
}

const NO_VENDORS: readonly MapVendorDot[] = [];

/** The map: it only draws. Where the pin is, and what a tap means, belong to the caller. */
export function MapView({ vendors = NO_VENDORS, pin = null, onPinChange }: MapViewProps) {
  const { t, locale } = useI18n();
  const canvas = useRef<HTMLDivElement | null>(null);
  const { status, readyMs } = useMapCanvas(canvas, { lang: locale, vendors, pin, onPinChange });

  return (
    <div
      className={styles.map}
      role="region"
      aria-label={t('map.label')}
      data-map-status={status}
      data-map-ready-ms={readyMs ?? ''}
    >
      <div ref={canvas} className={styles.canvas} />
      {status === 'loading' ? (
        <div className={styles.status} role="status">{t('map.loading')}</div>
      ) : null}
      {status === 'error' ? (
        <div className={`${styles.status} ${styles.statusError}`} role="alert">
          <p>{t('map.error')}</p>
          <Button variant="secondary" onClick={() => window.location.reload()}>{t('map.retry')}</Button>
        </div>
      ) : null}
    </div>
  );
}
