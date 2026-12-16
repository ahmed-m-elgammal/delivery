'use client';

// One item's own picture: what a customer sees for this dish, one button to set
// it or replace it, and one to take it away. The reader is not here: it reads a
// printed menu into names and prices, and a picture of a sandwich is set by hand.
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { itemPhotoBaseUrl } from '@/features/menu/data';
import { ITEM_PHOTO_TYPES, itemPhotoUrl } from '@/features/menu/domain/item-photo';
import { itemName, type MenuItem } from '@/features/menu/domain/menu';
import { useItemPhoto } from '../useItemPhoto';
import styles from './board.module.css';

export function ItemPhotoField({
  item,
  onSaved,
}: {
  item: MenuItem;
  /** The board reads the item again after the picture landed. */
  onSaved: () => void;
}) {
  const { t, locale } = useI18n();
  const photo = useItemPhoto({ item, onSaved });
  const name = itemName(item, locale);
  const url = itemPhotoUrl(photo.shownKey, itemPhotoBaseUrl);
  const disabled = photo.busy;

  return (
    <div className={styles.photoField}>
      <span className={styles.photoLabel}>{t('itemPhoto.title')}</span>
      <div className={styles.photoRow}>
        <div className={styles.photoBox}>
          {url === null ? (
            <span className={styles.photoEmpty}>{t('itemPhoto.none')}</span>
          ) : (
            // the same public address a customer's phone reads, so what the
            // vendor sees here is what the app will show
            <img className={styles.photoImage} src={url} alt={t('itemPhoto.alt', { item: name })} />
          )}
        </div>
        <div className={styles.photoActions}>
          {photo.connected ? (
            <label className={`${styles.photoPick} ${disabled ? styles.photoPickOff : ''}`}>
              {url === null ? t('itemPhoto.add') : t('itemPhoto.replace')}
              <input
                type="file"
                accept={ITEM_PHOTO_TYPES.join(',')}
                className={styles.photoInput}
                disabled={disabled}
                onChange={(event) => {
                  const file = event.target.files?.[0];
                  // the same file picked twice still counts as a pick
                  event.target.value = '';
                  if (file) void photo.choose(file);
                }}
              />
            </label>
          ) : null}
          {url !== null ? (
            <Button variant="ghost" disabled={disabled} onClick={() => void photo.remove()}>
              {t('itemPhoto.remove')}
            </Button>
          ) : null}
          {photo.busy ? <span className={styles.hintSoft}>{t('itemPhoto.uploading')}</span> : null}
        </div>
      </div>
      <p className={styles.hintSoft}>{t('itemPhoto.hint')}</p>
      {/* a proposal an older build queued is still an admin's to approve, and it
          is the only thing that can still be waiting here */}
      {item.pendingPhotoRemoved || item.pendingPhotoKey !== '' ? (
        <p className={styles.hintSoft}>{t('itemPhoto.legacyWaiting')}</p>
      ) : null}
      {photo.saved ? (
        <p className={styles.hintSoft} role="status">
          {t('itemPhoto.live')}
        </p>
      ) : null}
      {photo.connected ? null : <p className={styles.hintSoft}>{t('itemPhoto.error.notConnected')}</p>}
      {photo.error ? (
        <p className={styles.sheetProblem} role="alert">
          {t(`itemPhoto.error.${photo.error}`)}
        </p>
      ) : null}
    </div>
  );
}
