'use client';

// One item's own picture: what a customer sees for this dish, one button to set
// it or replace it, and one to take it away. The reader is not here: it reads a
// printed menu into names and prices, and a picture of a sandwich is set by hand.
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { itemPhotoBaseUrl } from '@/features/menu/data';
import { ITEM_PHOTO_TYPES, itemPhotoThumbUrl } from '@/features/menu/domain/item-photo';
import { itemName, type MenuItem } from '@/features/menu/domain/menu';
import type { ItemLibraryState } from '@/features/item-library/presentation/useItemLibrary';
import { useItemPhoto } from '../useItemPhoto';
import styles from './board.module.css';

export function ItemPhotoField({
  item,
  onSaved,
  library,
}: {
  item: MenuItem;
  /** The board reads the item again after the picture landed. */
  onSaved: () => void;
  /**
   * The library, in the mode that takes a picture and nothing else. Missing on a
   * build whose database has no library, so the door is not offered there.
   */
  library?: ItemLibraryState;
}) {
  const { t, locale } = useI18n();
  const photo = useItemPhoto({ item, onSaved });
  const name = itemName(item, locale);
  // the sheet's slot is 72 CSS px, so it reads the thumbnail too
  const url = itemPhotoThumbUrl(photo.shownKey, itemPhotoBaseUrl);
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
            <img
              className={styles.photoImage}
              src={url}
              alt={t('itemPhoto.alt', { item: name })}
              decoding="async"
            />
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
          {library?.available ? (
            <Button
              variant="secondary"
              disabled={disabled}
              onClick={() =>
                library.openForPhoto(item.id, (photoKey) => void photo.takeFromLibrary(photoKey))
              }
            >
              {t('itemPhoto.fromLibrary')}
            </Button>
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
