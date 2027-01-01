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
import { NameUpdatePreview } from './NameUpdatePreview';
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
  const names = state.mode === 'names';
  const updates = state.namePlan
    ? state.namePlan.rows.filter((row) => row.status === 'update' || row.status === 'replace').length
    : 0;

  if (state.step === 'done') {
    return (
      <div className={styles.page}>
        <EmptyState
          title={
            names
              ? plural('import.names.doneTitle', state.importedCount)
              : plural(state.sentForApproval ? 'import.sentTitle' : 'import.doneTitle', state.importedCount)
          }
          hint={t(names ? 'import.names.doneHint' : state.sentForApproval ? 'import.sentHint' : 'import.doneHint')}
        />
        {names && state.refusedCount > 0 ? (
          <p className={styles.hint}>{plural('import.names.refusedLine', state.refusedCount)}</p>
        ) : null}
        {!names && state.alreadyThereCount > 0 ? (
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

  if (state.step === 'preview' && names) {
    const headerOk = state.nameSheet?.headerOk ?? false;
    return (
      <div className={styles.page}>
        <NameUpdatePreview state={state} />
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
            disabled={!headerOk || updates === 0 || state.submitting || state.checking}
          >
            {state.submitting ? t('import.sending') : plural('import.names.confirm', updates)}
          </Button>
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
      <div className={styles.modes} role="group" aria-label={t('import.mode.label')}>
        <Button
          variant={names ? 'secondary' : 'tonal'}
          onClick={() => state.setMode('create')}
          aria-pressed={!names}
        >
          {t('import.mode.create')}
        </Button>
        <Button
          variant={names ? 'tonal' : 'secondary'}
          onClick={() => state.setMode('names')}
          aria-pressed={names}
        >
          {t('import.mode.names')}
        </Button>
      </div>
      <p className={styles.hint}>{t(names ? 'import.names.intro' : 'import.intro')}</p>
      <ol className={styles.steps}>
        <li>{t(names ? 'import.names.step1' : 'import.step1')}</li>
        <li>{t(names ? 'import.names.step2' : 'import.step2')}</li>
        <li>{t(names ? 'import.names.step3' : 'import.step3')}</li>
      </ol>
      <div className={styles.actions}>
        <Button
          variant="secondary"
          onClick={names ? state.downloadNameTemplate : state.downloadTemplate}
        >
          {t(names ? 'import.names.template' : 'import.template')}
        </Button>
      </div>
      <div className={styles.actions}>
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
        <Button onClick={() => void state.check()} disabled={state.text.trim() === '' || state.checking}>
          {state.checking ? t('import.names.checking') : t('import.check')}
        </Button>
      </div>
    </div>
  );
}
