'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { LinkButton } from '@/components/ui/LinkButton';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { TextField } from '@/components/ui/TextField';
import { formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import { matchesApprovalQuery, pick, type PendingEdit } from '../../domain/approvals';
import type { MenuApprovalsState } from '../useMenuApprovals';
import { MenuPhoto } from './MenuPhoto';
import { OptionProposal } from './OptionProposal';
import styles from './approvals.module.css';

function EditCard({ edit, state }: { edit: PendingEdit; state: MenuApprovalsState }) {
  const { t, locale } = useI18n();
  const busy = state.busyId === edit.id;
  // what kind of change this is, in the one word the admin reads first
  const kind = edit.optionsProblem
    ? 'approvals.optionsUnreadableKind'
    : edit.archive
      ? 'approvals.archiveKind'
      : edit.photoChanged && edit.optionGroups === null
        ? 'approvals.photoKind'
        : edit.optionGroups !== null
          ? 'approvals.optionsKind'
          : 'approvals.changeKind';
  return (
    <article className={styles.card}>
      <span className={styles.name}>
        <bdi>{pick(edit.name, locale)}</bdi>
      </span>
      <span className={styles.meta}>
        {t('approvals.vendor')}: <bdi>{pick(edit.vendorName, locale)}</bdi>
      </span>
      {edit.kind === 'new' ? (
        <span className={styles.meta}>
          {t('approvals.category')}: <bdi>{pick(edit.category, locale) || t('approvals.noCategory')}</bdi>
        </span>
      ) : (
        <Pill tone={edit.optionsProblem ? 'neutral' : 'primary'}>{t(kind)}</Pill>
      )}
      {edit.renameTo ? (
        <span className={styles.meta}>
          {t('approvals.renameTo')}: <bdi>{pick(edit.renameTo, locale)}</bdi>
        </span>
      ) : null}
      {edit.moveToCategory ? (
        <span className={styles.meta}>
          {t('approvals.categoryTo')}: <bdi>{pick(edit.moveToCategory, locale)}</bdi>
        </span>
      ) : null}
      {edit.archive ? <span className={styles.meta}>{t('approvals.archiveNote')}</span> : null}
      {edit.preparation === null ? null : (
        <span className={styles.meta}>
          {t('approvals.preparation')}: {t(edit.preparation ? 'approvals.preparationOn' : 'approvals.preparationOff')}
        </span>
      )}
      <div className={styles.chips}>
        {edit.changes.map((change, index) => (
          <span key={index} className={styles.chip}>
            {change.label ? <bdi>{pick(change.label, locale)}</bdi> : null}
            {change.newPricePiasters !== null ? (
              <>
                {change.oldPricePiasters !== null ? (
                  <>
                    <span className={styles.oldPrice}>
                      <PriceLabel piasters={change.oldPricePiasters} />
                    </span>
                    <span className={styles.meta}>{t('approvals.to')}</span>
                  </>
                ) : null}
                <PriceLabel piasters={change.newPricePiasters} />
              </>
            ) : null}
            {change.available === null ? null : (
              <Pill tone={change.available ? 'success' : 'warning'}>
                {t(change.available ? 'approvals.backInStock' : 'menu.out')}
              </Pill>
            )}
          </span>
        ))}
        {edit.variants.map((variant, index) => (
          <span key={index} className={styles.chip}>
            {variant.label ? <bdi>{pick(variant.label, locale)}</bdi> : null}
            <PriceLabel piasters={variant.pricePiasters} />
            {variant.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
          </span>
        ))}
      </div>
      <OptionProposal groups={edit.optionGroups} problem={edit.optionsProblem ?? null} />
      {edit.photoChanged ? (
        <span className={styles.meta}>
          {t('approvals.photo')}: {edit.photoKey ? t('approvals.photoNew') : t('approvals.photoRemoved')}
        </span>
      ) : null}
      {edit.photoKey ? <MenuPhoto photoKey={edit.photoKey} /> : null}
      <div className={styles.actions}>
        {/* a proposal whose choices cannot be read must not be approved blind */}
        <Button
          onClick={() => void state.approve(edit.id)}
          disabled={state.busyId !== null || Boolean(edit.optionsProblem)}
        >
          {busy ? t('approvals.working') : t('approvals.approve')}
        </Button>
        <Button
          variant="secondary"
          onClick={() => void state.reject(edit.id)}
          disabled={state.busyId !== null}
        >
          {t('approvals.reject')}
        </Button>
      </div>
    </article>
  );
}

export function ApprovalsView({ state }: { state: MenuApprovalsState }) {
  const { t, locale } = useI18n();
  const [query, setQuery] = useState('');
  const shown = state.edits.filter((edit) => matchesApprovalQuery(edit, query));
  const searching = query.trim() !== '';
  const pending = (value: number) =>
    formatPlural(value, locale, t, {
      one: 'approvals.pending.one',
      two: 'approvals.pending.two',
      few: 'approvals.pending.few',
      many: 'approvals.pending.many',
    });

  return (
    <div className={styles.page}>
      <p className={styles.hint}>{t('approvals.intro')}</p>
      {state.error ? (
        <p className={styles.errorText} role="alert">
          {t(`approvals.error.${state.error}`)}
        </p>
      ) : null}
      {state.loading ? (
        <p className={styles.hint}>{t('approvals.loading')}</p>
      ) : state.edits.length === 0 ? (
        <EmptyState
          title={t('approvals.empty.title')}
          hint={t('approvals.empty.hint')}
          action={
            <LinkButton href="/admin/vendors/">{t('approvals.emptyAction')}</LinkButton>
          }
        />
      ) : (
        <>
          <TextField
            label={t('approvals.searchLabel')}
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
          <div className={styles.chips}>
            {/* the total is the queue, never the filter: a search does not shrink it */}
            <Pill tone="primary">{pending(state.edits.length)}</Pill>
            {searching ? (
              <Pill tone="neutral">{t('approvals.matching', { shown: shown.length, total: state.edits.length })}</Pill>
            ) : null}
          </div>
          {shown.length === 0 ? (
            <EmptyState
              title={t('approvals.noMatch.title')}
              hint={t('approvals.noMatch.hint')}
              action={
                <Button variant="secondary" onClick={() => setQuery('')}>
                  {t('approvals.noMatch.clear')}
                </Button>
              }
            />
          ) : (
            <section className={styles.list} aria-label={t('approvals.title')}>
              {shown.map((edit) => (
                <EditCard key={edit.id} edit={edit} state={state} />
              ))}
            </section>
          )}
        </>
      )}
    </div>
  );
}
