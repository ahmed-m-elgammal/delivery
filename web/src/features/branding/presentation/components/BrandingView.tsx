'use client';

// Logo and cover: the two pictures a vendor puts on the customer app. Each slot
// shows what a customer would see, offers one button to replace it, and one to
// go back to the placeholder.
import { Button } from '@/components/ui/Button';
import { IconStore } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { brandingBaseUrl } from '../../data';
import { brandingUrl, keyOf, PICTURE_TYPES, type BrandingKind } from '../../domain/branding';
import type { BrandingState } from '../useBranding';
import styles from './branding.module.css';

export function BrandingView({ state }: { state: BrandingState }) {
  const { t } = useI18n();
  const { branding } = state;

  if (state.loading) {
    return (
      <div className={styles.page}>
        <p className={styles.hint} role="status">
          {t('branding.loading')}
        </p>
      </div>
    );
  }

  if (!branding) {
    return (
      <div className={styles.page}>
        <p className={styles.error} role="alert">
          {t(`branding.error.${state.error ?? 'failed'}`)}
        </p>
        <div className={styles.actions}>
          <Button variant="secondary" onClick={() => void state.reload()}>
            {t('branding.retry')}
          </Button>
        </div>
      </div>
    );
  }

  const note = () => {
    if (state.error) {
      return (
        <p className={styles.error} role="alert">
          {t(`branding.error.${state.error}`)}
        </p>
      );
    }
    if (state.saved) return <p className={styles.saved} role="status">{t('branding.saved')}</p>;
    return null;
  };

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('branding.subtitle')}</p>
      </header>

      <PictureSlot kind="logo" state={state} />
      <PictureSlot kind="cover" state={state} />

      <div className={styles.footer}>
        {note()}
        <p className={styles.hint}>{t('branding.shownHint')}</p>
      </div>
    </div>
  );
}

/** One slot: the picture as a customer sees it, then replace or remove. */
function PictureSlot({ kind, state }: { kind: BrandingKind; state: BrandingState }) {
  const { t } = useI18n();
  const { branding } = state;
  if (!branding) return null;

  const key = keyOf(branding, kind);
  const address = brandingUrl(key, brandingBaseUrl);
  const busy = state.saving === kind;
  const title = kind === 'logo' ? t('branding.logoTitle') : t('branding.coverTitle');
  const hint = kind === 'logo' ? t('branding.logoHint') : t('branding.coverHint');

  return (
    <section className={styles.card} aria-labelledby={`branding-${kind}`}>
      <h2 className={styles.cardTitle} id={`branding-${kind}`}>
        {title}
      </h2>
      <p className={styles.hint}>{hint}</p>

      <div className={kind === 'logo' ? styles.logoRow : styles.coverRow}>
        <div className={kind === 'logo' ? styles.logoBox : styles.coverBox}>
          {address === null ? (
            <div className={styles.placeholder}>
              <IconStore />
              <span className={styles.placeholderText}>{t('branding.placeholder')}</span>
            </div>
          ) : (
            // the same public address a customer's phone reads, so what the
            // vendor sees here is what the app will show
            <img className={styles.picture} src={address} alt={title} />
          )}
        </div>

        <div className={styles.actions}>
          {state.connected && (
            <label className={styles.fileButton}>
              {address === null ? t('branding.addPicture') : t('branding.replacePicture')}
              <input
                type="file"
                accept={PICTURE_TYPES.join(',')}
                className={styles.fileInput}
                disabled={busy}
                onChange={(event) => {
                  const file = event.target.files?.[0];
                  // the same file picked twice still counts as a pick
                  event.target.value = '';
                  if (file) void state.choose(kind, file);
                }}
              />
            </label>
          )}
          {address !== null && (
            <Button variant="ghost" disabled={busy} onClick={() => void state.remove(kind)}>
              {t('branding.remove')}
            </Button>
          )}
          {busy && <span className={styles.hint}>{t('branding.uploading')}</span>}
        </div>
      </div>

      {!state.connected && <p className={styles.hint}>{t('branding.error.notConnected')}</p>}
    </section>
  );
}
