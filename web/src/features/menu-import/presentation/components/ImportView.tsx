'use client';

import Link from 'next/link';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { MenuImportState } from '../useMenuImport';
import { ImportProductItem } from './ImportProductItem';
import { ImportRowItem } from './ImportRowItem';
import styles from './import.module.css';

/** Items listed on screen; the rest are counted, not drawn (100+ item sheets). */
const VALID_ITEMS_SHOWN = 20;

/** Problem rows listed; a sheet with one systematic mistake would otherwise fill the phone with red. */
const PROBLEM_ROWS_SHOWN = 10;

export function ImportView({ state }: { state: MenuImportState }) {
  const { t, locale } = useI18n();
  const plural = (base: string, value: number) =>
    formatPlural(value, locale, t, {
      one: `${base}.one`,
      two: `${base}.two`,
      few: `${base}.few`,
      many: `${base}.many`,
    });

  if (state.step === 'done') {
    return (
      <div className={styles.page}>
        <EmptyState
          title={plural(
            state.sentForApproval ? 'import.sentTitle' : 'import.doneTitle',
            state.importedCount,
          )}
          hint={t(state.sentForApproval ? 'import.sentHint' : 'import.doneHint')}
        />
        {state.alreadyThereCount > 0 ? (
          <p className={styles.hint}>{plural('import.alreadyThere', state.alreadyThereCount)}</p>
        ) : null}
        <div className={`${styles.actions} ${styles.actionsCentered}`}>
          <Button variant="secondary" onClick={state.startOver}>
            {t('import.another')}
          </Button>
          <Link href="/menu/" className={styles.link}>
            {t('import.backToMenu')}
          </Link>
        </div>
      </div>
    );
  }

  if (state.step === 'preview' && state.preview) {
    const { preview } = state;
    const failed = preview.rows.filter((row) => row.errors.length > 0);
    const items = preview.products;
    const sizeCount = items.reduce(
      (total, product) => total + product.variants.filter((variant) => variant.size !== '').length,
      0,
    );
    return (
      <div className={styles.page}>
        {!preview.headerOk ? (
          <EmptyState title={t('import.headerTitle')} hint={t('import.headerHint')} />
        ) : (
          <>
            <div className={styles.summary}>
              <Pill tone="success">{plural('import.ready', items.length)}</Pill>
              {sizeCount > 0 ? (
                <Pill tone="neutral">{plural('import.sizes', sizeCount)}</Pill>
              ) : null}
              {preview.errorCount > 0 ? (
                <Pill tone="error">{plural('import.problems', preview.errorCount)}</Pill>
              ) : null}
            </div>
            <p className={styles.hint}>
              {preview.errorCount > 0 ? t('import.skipHint') : t('import.nothingWritten')}
            </p>
            {/* One line for the whole sheet: a picture column that names files is
                the mistake that queued 3,918 rows nobody could approve, and it
                would otherwise show up as a thousand identical chips */}
            {preview.photoProblemCount > 0 ? (
              <Callout tone="warning">{t('import.photoColumn')}</Callout>
            ) : null}
            {failed.length > 0 ? (
              <section className={styles.list} aria-label={t('import.problemsTitle')}>
                {failed.slice(0, PROBLEM_ROWS_SHOWN).map((row) => (
                  <ImportRowItem key={row.line} row={row} />
                ))}
                {failed.length > PROBLEM_ROWS_SHOWN ? (
                  <p className={styles.hint}>
                    {plural('import.moreProblems', failed.length - PROBLEM_ROWS_SHOWN)}
                  </p>
                ) : null}
              </section>
            ) : null}
            <section className={styles.list} aria-label={t('import.readyTitle')}>
              {items.slice(0, VALID_ITEMS_SHOWN).map((product) => (
                <ImportProductItem key={product.variants[0]?.line} product={product} />
              ))}
              {items.length > VALID_ITEMS_SHOWN ? (
                <p className={styles.hint}>
                  {plural('import.andMore', items.length - VALID_ITEMS_SHOWN)}
                </p>
              ) : null}
            </section>
          </>
        )}
        {state.writeError ? (
          <p className={styles.errorText} role="alert">
            {t(`import.writeError.${state.writeError}`)}
          </p>
        ) : null}
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.back} disabled={state.submitting}>
            {t('import.fixSheet')}
          </Button>
          <Button
            onClick={() => void state.confirm()}
            disabled={!preview.headerOk || items.length === 0 || state.submitting}
          >
            {state.submitting ? t('import.sending') : plural('import.confirm', items.length)}
          </Button>
        </div>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.hint}>{t('import.intro')}</p>
      <ol className={styles.steps}>
        <li>{t('import.step1')}</li>
        <li>{t('import.step2')}</li>
        <li>{t('import.step3')}</li>
      </ol>
      <div className={styles.actions}>
        <Button variant="secondary" onClick={state.downloadTemplate}>
          {t('import.template')}
        </Button>
        <label className={styles.fileButton}>
          {t('import.chooseFile')}
          <input
            type="file"
            accept=".csv,.txt,text/csv"
            className={styles.fileInput}
            onChange={(event) => {
              const file = event.target.files?.[0];
              if (file) void state.chooseFile(file);
            }}
          />
        </label>
      </div>
      <label className={styles.pasteLabel}>
        {state.fileName ? t('import.fileLoaded', { name: state.fileName }) : t('import.pasteLabel')}
        <textarea
          className={styles.paste}
          value={state.text}
          placeholder={t('import.pastePlaceholder')}
          onChange={(event) => state.setText(event.target.value)}
        />
      </label>
      <div className={styles.actions}>
        <Button onClick={state.check} disabled={state.text.trim() === ''}>
          {t('import.check')}
        </Button>
      </div>
    </div>
  );
}
