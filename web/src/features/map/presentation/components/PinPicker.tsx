'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { formatDecimal } from '@/lib/format';
import type { MapVendorDot } from '../useMapCanvas';
import type { PinPickerState } from '../usePinPicker';
import { MapView } from './MapView';
import styles from './map.module.css';

const COORD_DECIMALS = 10000;
const round = (value: number) => Math.round(value * COORD_DECIMALS) / COORD_DECIMALS;

/** Drop a pin: tap the map, drag the marker, or use the phone's location. */
export function PinPicker({ state, vendors }: { state: PinPickerState; vendors?: readonly MapVendorDot[] }) {
  const { t, locale } = useI18n();
  const { pin } = state;

  return (
    <div className={styles.picker}>
      <MapView vendors={vendors} pin={pin} onPinChange={state.setPin} />
      <div className={styles.pickerBar}>
        <Button variant="secondary" disabled={state.locating} onClick={state.useMyLocation}>
          {state.locating ? t('map.pin.locating') : t('map.pin.useMine')}
        </Button>
        {pin ? (
          <Button variant="ghost" onClick={state.clear}>{t('map.pin.clear')}</Button>
        ) : null}
      </div>
      <p className={styles.hint}>{t('map.pin.hint')}</p>
      {state.failure ? (
        <p className={styles.warn} role="alert">{t(`map.pin.${state.failure}`)}</p>
      ) : null}
      <p className={styles.coords} dir="ltr">
        {pin
          ? t('map.pin.set', { lat: formatDecimal(round(pin.lat), locale), lon: formatDecimal(round(pin.lon), locale) })
          : t('map.pin.none')}
      </p>
    </div>
  );
}
