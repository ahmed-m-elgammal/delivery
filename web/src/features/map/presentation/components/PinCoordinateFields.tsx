'use client';

// The pin as two numbers you can type.
//
// The map is one way in and this is the other: an admin who has the coordinates
// from a shop's Google Maps listing pastes them here instead of hunting for the
// spot on a tile. Both write the same point (usePinPicker), so neither can win
// a fight with the other: a tap fills these fields, and a valid pair moves the
// pin. Nothing is saved from here; the screen's own save button reads `draft`.
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { PinPickerState } from '../usePinPicker';
import styles from './map.module.css';

export function PinCoordinateFields({ state }: { state: PinPickerState }) {
  const { t } = useI18n();

  return (
    <div className={styles.coordFields}>
      <div className={styles.coordFieldRow}>
        <TextField
          label={t('map.pin.lat')}
          value={state.latText}
          onChange={(event) => state.setLatText(event.target.value)}
          error={state.latTouched && state.latFailure ? t(`map.pin.${state.latFailure}`) : null}
          inputMode="decimal"
          dir="ltr"
          autoComplete="off"
          spellCheck={false}
        />
        <TextField
          label={t('map.pin.lon')}
          value={state.lonText}
          onChange={(event) => state.setLonText(event.target.value)}
          error={state.lonTouched && state.lonFailure ? t(`map.pin.${state.lonFailure}`) : null}
          inputMode="decimal"
          dir="ltr"
          autoComplete="off"
          spellCheck={false}
        />
      </div>
      {state.pairFailure ? (
        <p className={styles.warn} role="alert">{t(`map.pin.${state.pairFailure}`)}</p>
      ) : null}
    </div>
  );
}
