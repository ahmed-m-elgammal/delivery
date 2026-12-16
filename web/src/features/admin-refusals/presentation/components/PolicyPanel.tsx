'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { SPEC_DEFAULT } from '../../domain/refusals';
import type { AdminRefusalsState } from '../useAdminRefusals';
import styles from './refusals.module.css';

/**
 * The payer map: an exception table over the item rule, so the three triples are
 * always editable and an empty map reads as the spec it is (0215).
 */
export function PolicyPanel({ state }: { state: AdminRefusalsState }) {
  const { t, locale } = useI18n();
  const [draft, setDraft] = useState<Record<string, string>>({});

  return (
      <section className={styles.panel} aria-label={t('admin.refusals.policy.title')}>
        <h2 className={styles.title}>{t('admin.refusals.policy.title')}</h2>
        <p className={styles.muted}>{t('admin.refusals.policy.hint')}</p>
        {/* The map is an exception table over the item rule, so the three
            triples are always editable and a row here overrides them. */}
        <table className={styles.table}>
          <thead>
            <tr>
              <th>{t('admin.refusals.policy.costLine')}</th>
              <th>{t('admin.refusals.policy.itemClass')}</th>
              <th>{t('admin.refusals.policy.payer')}</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {SPEC_DEFAULT.map((line) => {
              const key = `${line.costLine}-${line.itemClass}`;
              const current =
                state.policy?.rules.find(
                  (rule) =>
                    rule.reason === null &&
                    rule.costLine === line.costLine &&
                    rule.itemClass === line.itemClass,
                )?.payer ?? '';
              return (
                <tr key={key}>
                  <td>{t(`admin.refusals.costLine.${line.costLine}`)}</td>
                  <td>{t(`admin.refusals.itemClass.${line.itemClass}`)}</td>
                  <td>
                    <select
                      value={draft[key] ?? current}
                      onChange={(event) =>
                        setDraft({ ...draft, [key]: event.target.value })
                      }
                    >
                      <option value="">
                        {t('admin.refusals.policy.specWith', {
                          payer: t(`admin.refusals.payer.${line.payer}`),
                        })}
                      </option>
                      {(state.policy?.payers ?? []).map((entry) => (
                        <option key={entry.code} value={entry.code}>
                          {locale === 'ar' ? entry.nameAr : entry.nameEn}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td>
                    <Button
                      variant="ghost"
                      disabled={state.busy}
                      onClick={() => {
                        const payer = draft[key] ?? current;
                        void state
                          .setPayer('', line.costLine, line.itemClass, payer === '' ? null : payer)
                          .catch(() => undefined);
                      }}
                    >
                      {t('admin.refusals.policy.set')}
                    </Button>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
        {state.failure && state.failureFrom === 'policy' ? (
          <p className={styles.error} role="alert">
            {t(`admin.refusals.failure.${state.failure}`)}
          </p>
        ) : null}
        {state.policy && state.policy.rules.length > 0 ? (
        <table className={styles.table}>
          <thead>
            <tr>
              <th>{t('admin.refusals.policy.reason')}</th>
              <th>{t('admin.refusals.policy.costLine')}</th>
              <th>{t('admin.refusals.policy.itemClass')}</th>
              <th>{t('admin.refusals.policy.payer')}</th>
            </tr>
          </thead>
          <tbody>
            {(state.policy?.rules ?? []).map((rule) => (
              <tr key={rule.id}>
                <td>{rule.reason ? t(`admin.refusals.reason.${rule.reason}`) : t('admin.refusals.policy.anyReason')}</td>
                <td>{t(`admin.refusals.costLine.${rule.costLine}`)}</td>
                <td>{t(`admin.refusals.itemClass.${rule.itemClass}`)}</td>
                <td>{t(`admin.refusals.payer.${rule.payer}`)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        ) : null}
      </section>
  );
}
