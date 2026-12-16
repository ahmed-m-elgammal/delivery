'use client';

// The access codes card on the riders screen (0204). One code can carry several
// uses and an expiry, so a launch batch of riders joins with one code instead of
// Ali making an account for each of them. The card says what each code has left,
// when it dies, and who used it: a code with no visible record is a code nobody
// can revoke with confidence.
import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Skeleton } from '@/components/ui/Skeleton';
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatDate, formatPlural } from '@/lib/format';
import { codeState, expiryDay, usesLeft, DEFAULT_CODE_DAYS } from '../../domain/role-codes';
import type { RoleCodesState } from '../useRoleCodes';
import styles from './riders.module.css';

export function RoleCodesCard({ state, now = new Date() }: { state: RoleCodesState; now?: Date }) {
  const { t, locale } = useI18n();
  const [open, setOpen] = useState(false);
  // no prefill: how many riders a code serves is a number Ali types, and an
  // empty field is the honest way to ask for it
  const [uses, setUses] = useState('');
  const [days, setDays] = useState(String(DEFAULT_CODE_DAYS));
  const [note, setNote] = useState('');
  const [problem, setProblem] = useState<'uses' | 'days' | null>(null);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const answer = await state.create(uses, days, note);
    if (answer === 'uses' || answer === 'days') {
      setProblem(answer);
      return;
    }
    setProblem(null);
    if (answer === null) {
      setUses('');
      setDays(String(DEFAULT_CODE_DAYS));
      setNote('');
      setOpen(false);
    }
  };

  return (
    <section className={styles.listSection} aria-label={t('admin.codes.title')}>
      <div className={layout.toolbar}>
        <div className={styles.identity}>
          <span className={styles.name}>{t('admin.codes.title')}</span>
          <span className={styles.meta}>{t('admin.codes.hint')}</span>
        </div>
        <div className={layout.toolbarEnd}>
          <Button variant="secondary" aria-expanded={open} onClick={() => setOpen((value) => !value)}>
            {t('admin.codes.new')}
          </Button>
        </div>
      </div>

      {open ? (
        <form className={styles.form} onSubmit={submit} aria-label={t('admin.codes.new')}>
          <TextField
            label={t('admin.codes.usesField')}
            name="code-uses"
            inputMode="numeric"
            value={uses}
            onChange={(event) => setUses(event.target.value)}
            error={problem === 'uses' ? t('admin.codes.error.uses') : null}
          />
          <TextField
            label={t('admin.codes.daysField')}
            name="code-days"
            inputMode="numeric"
            value={days}
            onChange={(event) => setDays(event.target.value)}
            error={problem === 'days' ? t('admin.codes.error.days') : null}
          />
          <TextField
            label={t('admin.codes.noteField')}
            name="code-note"
            placeholder={t('admin.codes.notePlaceholder')}
            value={note}
            onChange={(event) => setNote(event.target.value)}
          />
          <div className={styles.actions}>
            <Button type="submit" disabled={state.creating}>
              {state.creating ? t('common.working') : t('admin.codes.create')}
            </Button>
            <Button variant="secondary" onClick={() => setOpen(false)}>
              {t('admin.codes.cancel')}
            </Button>
          </div>
        </form>
      ) : null}

      {state.error ? (
        <p className={styles.error} role="alert">
          {t(`admin.riders.error.${state.error}`)}
        </p>
      ) : null}

      {state.status === 'loading' ? <Skeleton lines={2} title={false} /> : null}

      {state.status !== 'loading' && state.codes.length === 0 ? (
        <p className={styles.note}>{t('admin.codes.empty')}</p>
      ) : null}

      {state.codes.map((code) => {
        const why = codeState(code, now);
        const people = code.redemptions
          .map((entry) => entry.name || entry.email)
          .filter((name) => name !== '');
        return (
          <div key={code.id} className={styles.codeRow}>
            <div className={styles.identity}>
              <span className={styles.codeValue} dir="ltr">
                {code.code}
              </span>
              <span className={styles.meta}>
                {formatPlural(
                  usesLeft(code),
                  locale,
                  t,
                  {
                    one: 'admin.codes.usesLeft.one',
                    two: 'admin.codes.usesLeft.two',
                    few: 'admin.codes.usesLeft.few',
                    many: 'admin.codes.usesLeft.many',
                  },
                  { total: formatCount(code.maxUses, locale) },
                )}
                {' · '}
                {t('admin.codes.expiresOn')} {formatDate(expiryDay(code), locale)}
                {code.note ? ` · ${code.note}` : ''}
              </span>
              <span className={styles.rowHint}>
                {t('admin.codes.redeemedBy')}:{' '}
                {people.length === 0 ? t('admin.codes.nobody') : people.join(' · ')}
              </span>
              {why ? <span className={styles.meta}>{t(`admin.codes.state.${why}`)}</span> : null}
            </div>
            <div className={styles.actions}>
              {why ? null : (
                <Button
                  variant="secondary"
                  disabled={state.busyId === code.id}
                  onClick={() => void state.revoke(code.id)}
                >
                  {state.busyId === code.id ? t('common.working') : t('admin.codes.revoke')}
                </Button>
              )}
            </div>
          </div>
        );
      })}
    </section>
  );
}
