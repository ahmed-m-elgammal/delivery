'use client';

import { BidiText } from '@/components/ui/BidiText';
import { IconPhoto } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { libraryPhotoBaseUrl } from '../../data';
import { libraryName, libraryPhotoUrl, type LibraryProduct } from '../../domain/library';
import styles from './library.module.css';

/**
 * One library product: its picture, its name in both languages, and the shelf it
 * sits on. The name is what the shopkeeper reads, so it comes first in his own
 * language and the other one under it, quiet: a market in Egypt keeps both, and
 * the second one is how a vendor checks he picked the right row when the two
 * names are close.
 *
 * A product with no picture draws a placeholder tile rather than nothing, so the
 * grid keeps its rhythm and the gap reads as "we have no photo of this one", not
 * as a card that failed to load.
 */
export function LibraryCard({ product }: { product: LibraryProduct }) {
  const { locale } = useI18n();
  const photo = libraryPhotoUrl(product.photoKey, libraryPhotoBaseUrl);
  const primary = libraryName(product, locale);
  const other = locale === 'ar' ? product.nameEn : product.nameAr;
  const shelf = locale === 'ar' ? product.sectionAr : product.sectionEn;

  return (
    <article className={styles.card}>
      {photo === null ? (
        <span className={styles.photoEmpty} aria-hidden="true">
          <IconPhoto size="md" />
        </span>
      ) : (
        // eslint-disable-next-line @next/next/no-img-element
        // no width/height attributes: the card sets the square in CSS, and an
        // attribute would win over the aspect ratio and stretch the picture
        <img className={styles.photo} src={photo} alt="" loading="lazy" />
      )}
      <div className={styles.cardBody}>
        <span className={styles.cardName}>
          <BidiText>{primary}</BidiText>
        </span>
        {other === '' ? null : (
          <span className={styles.cardOther}>
            <BidiText>{other}</BidiText>
          </span>
        )}
        {shelf === '' ? null : (
          <span className={styles.cardShelf}>
            <BidiText>{shelf}</BidiText>
          </span>
        )}
      </div>
    </article>
  );
}
