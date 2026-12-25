'use client';

import { BidiText } from '@/components/ui/BidiText';
import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { IconPhoto } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatAmountFromPiasters } from '@/lib/format';
import { libraryPhotoBaseUrl } from '../../data';
import { libraryName, libraryPhotoUrl, type LibraryProduct } from '../../domain/library';
import type { ItemLibraryState, LibraryAddProblem } from '../useItemLibrary';
import styles from './library.module.css';

/**
 * One library product: its picture, its name in both languages, the shelf it
 * sits on, and the button that puts it in this shop's menu.
 *
 * The button opens the price field on the card itself, with the library's own
 * hint in it - the middle of what other shops charge for the same product - so
 * the shopkeeper types one number and nothing else. The add sends the code and
 * the price and nothing more: the name, the shelf and the picture are the
 * library's, and the phone cannot change them.
 *
 * Three states, one card: the button, the price field, and "it went for
 * approval". A refusal replaces the button with a sentence, in the same place,
 * because a message at the top of a sheet is a message about nothing in
 * particular when twenty-four cards are on screen.
 */
export function LibraryCard({ product, state }: { product: LibraryProduct; state: ItemLibraryState }) {
  const { t, locale } = useI18n();
  const photo = libraryPhotoUrl(product.photoKey, libraryPhotoBaseUrl);
  const primary = libraryName(product, locale);
  const other = locale === 'ar' ? product.nameEn : product.nameAr;
  const shelf = locale === 'ar' ? product.sectionAr : product.sectionEn;
  const adding = state.adding === product.code;
  const queued = state.queued.includes(product.code);
  const hint =
    product.priceHint === null
      ? t('library.pricePlaceholder')
      : t('library.priceHint', { price: formatAmountFromPiasters(product.priceHint, locale) });

  return (
    <article className={styles.card}>
      {photo === null ? (
        <span className={styles.photoEmpty} aria-hidden="true">
          <IconPhoto size="md" />
        </span>
      ) : (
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

        {state.photoFor !== null ? (
          product.photoKey === '' ? (
            <p className={styles.cardProblem}>{t('library.noPhoto')}</p>
          ) : (
            <Button block onClick={() => state.pickPhoto(product)}>
              {t('library.usePhoto')}
            </Button>
          )
        ) : queued ? (
          <p className={styles.cardQueued} role="status">
            {t('library.queued')}
          </p>
        ) : adding ? (
          <div className={styles.addForm}>
            <TextField
              label={t('library.priceLabel')}
              inputMode="decimal"
              placeholder={hint}
              value={state.price}
              error={state.addProblem === 'priceBad' ? t('library.priceBad') : null}
              onChange={(event) => state.setPrice(event.target.value)}
            />
            <div className={styles.addActions}>
              <Button block onClick={state.submitAdd} disabled={state.addBusy}>
                {state.addBusy ? t('library.sending') : t('library.send')}
              </Button>
              <Button variant="secondary" block onClick={state.cancelAdd}>
                {t('details.cancel')}
              </Button>
            </div>
          </div>
        ) : (
          <Button variant="secondary" block onClick={() => state.beginAdd(product.code)}>
            {t('library.add')}
          </Button>
        )}

        {state.addProblem === null || !adding ? null : state.addProblem === 'priceBad' ? null : (
          <p className={styles.cardProblem} role="alert">
            {t(problemKey(state.addProblem))}
          </p>
        )}
      </div>
    </article>
  );
}

function problemKey(problem: LibraryAddProblem): string {
  switch (problem) {
    case 'alreadyPending':
      return 'library.alreadyPending';
    case 'retired':
      return 'library.retired';
    case 'unknown':
      return 'library.unknown';
    case 'notAllowed':
      return 'library.notYourShop';
    default:
      return 'library.addFailed';
  }
}
