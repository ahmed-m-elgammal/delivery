'use client';

// The way in that Ali asked for: paste the shop's Google Maps link.
//
// The link is read by the worker (workers/maps-link) and the answer decides what
// the screen does. Exact coordinates fill the pin and the numbers go away; a
// decoded plus code fills the pin and says plainly that it is the block, not the
// door, and leaves the numbers there to correct it; a refusal says why and the
// numbers are the way out. Nothing is saved from here.
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { PinPickerState } from '../usePinPicker';
import styles from './map.module.css';

export function MapsLinkField({ state }: { state: PinPickerState }) {
  const { t } = useI18n();

  return (
    <div className={styles.linkField}>
      <div className={styles.linkRow}>
        <TextField
          label={t('map.pin.linkLabel')}
          value={state.linkText}
          onChange={(event) => state.setLinkText(event.target.value)}
          placeholder={t('map.pin.linkPlaceholder')}
          inputMode="url"
          dir="ltr"
          autoComplete="off"
          spellCheck={false}
        />
        <Button
          variant="secondary"
          disabled={state.linkBusy || state.linkText.trim() === ''}
          onClick={state.resolveLink}
        >
          {state.linkBusy ? t('map.pin.linkBusy') : t('map.pin.linkResolve')}
        </Button>
      </div>
      {state.linkFailure ? (
        <p className={styles.warn} role="alert">{t(`map.pin.linkFailure.${state.linkFailure}`)}</p>
      ) : null}
      {state.linkApproximate ? (
        <p className={styles.warn} role="status">{t('map.pin.linkApproximate')}</p>
      ) : null}
    </div>
  );
}
