'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import type { MapVendorDot } from '../useMapCanvas';
import type { PinPickerState } from '../usePinPicker';
import { MapView } from './MapView';
import { MapsLinkField } from './MapsLinkField';
import { PinCoordinateFields } from './PinCoordinateFields';
import styles from './map.module.css';

/** Drop a pin: tap the map, drag the marker, type the two numbers, or use the phone's location. */
export function PinPicker({ state, vendors }: { state: PinPickerState; vendors?: readonly MapVendorDot[] }) {
  const { t } = useI18n();
  const { pin } = state;

  return (
    <div className={styles.picker}>
      <MapsLinkField state={state} />
      <MapView vendors={vendors} pin={pin} onPinChange={state.setPin} />
      {state.exactFromLink ? null : <PinCoordinateFields state={state} />}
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
    </div>
  );
}
