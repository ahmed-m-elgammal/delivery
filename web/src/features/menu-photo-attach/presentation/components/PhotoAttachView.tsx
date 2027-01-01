'use client';

// Bulk photo attach: choose the map, see what it will do, confirm, watch it run.
// The screen never guesses: every row is either matched to one item or listed as
// left out, and nothing is written until the vendor presses the button.
import { useRef, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { AttachStatus, PlannedRow } from '../../domain/attachRows';
import type { PhotoAttachState } from '../usePhotoAttach';
import styles from './attach.module.css';

/** The order the breakdown is read in: what will happen first, then what will not. */
const ORDER: AttachStatus[] = ['alreadySet', 'sameKey', 'noItem', 'ambiguous', 'badKey', 'duplicate', 'notInBucket'];

/** Every code the screen can show, as a key that exists in both dictionaries. */
const ERROR_KEY: Record<string, string> = {
  noGateway: 'attach.error.noGateway',
  noSession: 'attach.error.noSession',
  notAllowed: 'attach.error.notAllowed',
  gone: 'attach.error.gone',
  invalid: 'attach.error.invalid',
  failed: 'attach.error.failed',
  unreadable: 'attach.badHeaders',
  itemsUnreadable: 'attach.error.itemsUnreadable',
};

const LABEL: Record<AttachStatus, string> = {
  attach: 'attach.attempt.one',
  alreadySet: 'attach.breakdown.alreadySet',
  sameKey: 'attach.breakdown.sameKey',
  noItem: 'attach.breakdown.noItem',
  ambiguous: 'attach.breakdown.ambiguous',
  badKey: 'attach.breakdown.badKey',
  duplicate: 'attach.breakdown.duplicate',
  notInBucket: 'attach.breakdown.notInBucket',
};

export function PhotoAttachView({ state }: { state: PhotoAttachState }) {
  const { t, locale } = useI18n();
  const [showLeftOut, setShowLeftOut] = useState(false);
  const fileInput = useRef<HTMLInputElement>(null);
  const plural = (base: string, value: number, extra: Record<string, string | number> = {}) =>
    formatPlural(value, locale, t, {
      one: `${base}.one`,
      two: `${base}.two`,
      few: `${base}.few`,
      many: `${base}.many`,
    }, extra);

  if (!state.connected) {
    return (
      <div className={styles.page}>
        <EmptyState title={t('attach.title')} hint={t('attach.error.noGateway')} />
      </div>
    );
  }

  if (state.step === 'working') {
    return (
      <div className={styles.page}>
        <h1 className={styles.title}>{t('attach.applying')}</h1>
        <p className={styles.strong}>{plural('attach.progress', state.done, { total: state.total, done: state.done })}</p>
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.stop}>
            {t('attach.stop')}
          </Button>
        </div>
      </div>
    );
  }

  if (state.step === 'done') {
    const counts = state.counts ?? state.plan?.counts;
    return (
      <div className={styles.page}>
        <h1 className={styles.title}>
          {state.stopped ? t('attach.stopped.title') : state.error ? t('attach.failed.title') : t('attach.done.title')}
        </h1>
        <p className={styles.intro}>
          {state.stopped ? t('attach.stopped.hint') : state.error ? t(ERROR_KEY[state.error] ?? 'attach.error.failed') : t('attach.done.hint')}
        </p>
        <p className={styles.strong}>{plural('attach.progress', state.done, { total: state.total, done: state.done })}</p>
        {state.failedRow ? (
          <p className={styles.error}>
            {t('attach.failedRow', { line: String(state.failedRow.line), name: state.failedRow.name })}
          </p>
        ) : null}
        {counts ? <Breakdown counts={counts} /> : null}
        {state.leftOut.length > 0 ? (
          <>
            <Button variant="ghost" onClick={() => setShowLeftOut(!showLeftOut)}>
              {showLeftOut ? t('attach.list.hide') : t('attach.list.show')}
            </Button>
            {showLeftOut ? <LeftOut rows={state.leftOut} /> : null}
          </>
        ) : null}
        <div className={styles.actions}>
          <Button onClick={state.startOver}>{t('attach.again')}</Button>
        </div>
      </div>
    );
  }

  const counts = state.counts ?? state.plan?.counts;
  const attempted = (state.plan?.rows ?? []).filter((row) => row.status === 'attach');
  return (
    <div className={styles.page}>
      <h1 className={styles.title}>{t('attach.title')}</h1>
      <p className={styles.intro}>{t('attach.intro')}</p>
      <label className={styles.choose}>
        <span>{t('attach.choose')}</span>
        <input
          ref={fileInput}
          type="file"
          accept=".csv,.txt,text/csv"
          onChange={(event) => {
            const file = event.target.files?.[0];
            if (file) void state.chooseFile(file);
          }}
        />
      </label>
      {state.canSample ? (
        <div className={styles.actions}>
          <Button variant="secondary" onClick={() => void state.useSample()}>
            {t('attach.sample')}
          </Button>
        </div>
      ) : null}
      {state.fileName ? <p className={styles.file}>{state.fileName}</p> : null}
      {state.loading ? <p className={styles.note}>{t('attach.loading')}</p> : null}
      {state.error ? <p className={styles.error}>{t(ERROR_KEY[state.error] ?? 'attach.error.failed')}</p> : null}
      {counts ? (
        <>
          <label className={styles.replace}>
            <input
              type="checkbox"
              checked={state.replaceExisting}
              onChange={(event) => state.setReplaceExisting(event.target.checked)}
            />
            <span>
              {t('attach.replace')}
              <small>{t('attach.replaceHint')}</small>
            </span>
          </label>
          <p className={styles.strong}>{plural('attach.attempt', counts.attach)}</p>
          <p className={styles.note}>{t('attach.previewHint')}</p>
          <Breakdown counts={counts} />
          <p className={styles.note}>{t('attach.showFirst')}</p>
          <ul className={styles.leftOut}>
            {attempted.slice(0, 20).map((row) => (
              <li key={`first-${row.line}`}>
                <span className={styles.line}>{row.line}</span>
                <span className={styles.name}>{row.name}</span>
                <span className={styles.why}>{row.category}</span>
              </li>
            ))}
          </ul>
          <Button variant="ghost" onClick={() => downloadList(attempted)}>
            {t('attach.download')}
          </Button>
          <div className={styles.actions}>
            <Button onClick={state.apply} disabled={counts.attach === 0}>
              {t('attach.apply')}
            </Button>
            <Button variant="ghost" onClick={state.startOver}>
              {t('attach.again')}
            </Button>
          </div>
        </>
      ) : null}
    </div>
  );
}

/** The whole list as a file, so the person pressing the button can check every row. */
function downloadList(rows: PlannedRow[]) {
  const lines = ['line,name,category,photo', ...rows.map((row) => [row.line, row.name, row.category, row.photo].map((cell) => `"${String(cell).replace(/"/g, '""')}"`).join(','))];
  const blob = new Blob([`${lines.join('\n')}\n`], { type: 'text/csv' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = 'photo-attach-list.csv';
  link.click();
  URL.revokeObjectURL(url);
}

function Breakdown({ counts }: { counts: Record<AttachStatus, number> }) {
  const { t } = useI18n();
  const shown = ORDER.filter((status) => counts[status] > 0);
  if (shown.length === 0) return null;
  return (
    <ul className={styles.breakdown}>
      {shown.map((status) => (
        <li key={status}>
          <span>{counts[status]}</span> {t(LABEL[status])}
        </li>
      ))}
    </ul>
  );
}

function LeftOut({ rows }: { rows: PlannedRow[] }) {
  const { t } = useI18n();
  return (
    <ul className={styles.leftOut}>
      {rows.slice(0, 200).map((row) => (
        <li key={`${row.line}-${row.itemId ?? 'none'}`}>
          <span className={styles.line}>{row.line}</span>
          <span className={styles.name}>{row.name}</span>
          <span className={styles.why}>{t(LABEL[row.status])}</span>
        </li>
      ))}
    </ul>
  );
}
