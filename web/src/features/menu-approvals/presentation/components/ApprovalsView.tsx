'use client';

// The approvals queue on the shared layer: the numbers first, then one table of
// what is waiting, and the proposal itself in a side sheet where the decision is
// made. A row never carries a filled button: the sheet's approve is the one
// primary action on the screen.
import { useMemo, useState } from 'react';
import { Callout } from '@/components/ui/Callout';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { LinkButton } from '@/components/ui/LinkButton';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatDay } from '@/lib/format';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { matchesApprovalQuery, pick, type PendingEdit } from '../../domain/approvals';
import {
  APPROVAL_FILTERS,
  changeKeys,
  countKinds,
  filterApprovals,
  type ApprovalFilter,
} from '../approval-rows';
import type { MenuApprovalsState } from '../useMenuApprovals';
import { ApprovalDetail } from './ApprovalDetail';
import styles from './approvals.module.css';

export function ApprovalsView({ state }: { state: MenuApprovalsState }) {
  const { t, locale } = useI18n();
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState<ApprovalFilter>('all');
  const [openId, setOpenId] = useState<string | null>(null);

  const counts = useMemo(() => countKinds(state.edits), [state.edits]);
  const searched = state.edits.filter((edit) => matchesApprovalQuery(edit, query));
  const shown = filterApprovals(searched, filter);
  const searching = query.trim() !== '';
  const filtering = filter !== 'all';
  const open = openId === null ? null : (state.edits.find((edit) => edit.id === openId) ?? null);
  const nameOf = (edit: PendingEdit) => pick(edit.name, locale);
  const count = (value: number) => formatCount(value, locale);

  if (state.loading) {
    return (
      <div className={`${layout.page} ${styles.host}`}>
        <Skeleton lines={1} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }

  if (state.edits.length === 0) {
    return (
      <div className={`${layout.page} ${styles.host}`}>
        <EmptyState
          title={t('approvals.empty.title')}
          hint={t('approvals.empty.hint')}
          action={<LinkButton href="/admin/vendors/">{t('approvals.emptyAction')}</LinkButton>}
        />
      </div>
    );
  }

  return (
    <div className={`${layout.page} ${styles.host}`}>
      {state.error ? (
        <Callout tone="danger">{t(`approvals.error.${state.error}`)}</Callout>
      ) : null}

      <StatRow columns={4}>
        <StatTile
          label={t('approvals.stat.waiting')}
          value={count(counts.all)}
          hint={t('approvals.stat.waitingHint')}
          tone="lead"
        />
        <StatTile label={t('approvals.stat.new')} value={count(counts.new)} hint={t('approvals.stat.newHint')} />
        <StatTile
          label={t('approvals.stat.change')}
          value={count(counts.change)}
          hint={t('approvals.stat.changeHint')}
        />
        <StatTile
          label={t('approvals.stat.broken')}
          value={count(counts.broken)}
          hint={t('approvals.stat.brokenHint')}
          tone={counts.broken > 0 ? 'alert' : 'default'}
        />
      </StatRow>

      <div className={layout.toolbar}>
        <div className={layout.toolbarSearch}>
          <TextField
            label={t('approvals.searchLabel')}
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
        </div>
        <div className={layout.toolbarFilters} role="group" aria-label={t('approvals.filterLabel')}>
          {APPROVAL_FILTERS.map((entry) => (
            <Button
              key={entry}
              variant="quiet"
              aria-pressed={filter === entry}
              onClick={() => setFilter(entry)}
            >
              <span className={styles.filterLabel}>
                <span>{t(`approvals.filter.${entry}`)}</span>
                <span className={styles.filterCount}>{count(counts[entry])}</span>
              </span>
            </Button>
          ))}
        </div>
        {searching || filtering ? (
          <div className={layout.toolbarEnd}>
            <Button
              variant="secondary"
              onClick={() => {
                setQuery('');
                setFilter('all');
              }}
            >
              {t('approvals.noMatch.clear')}
            </Button>
          </div>
        ) : null}
      </div>

      {shown.length === 0 ? (
        <EmptyState
          title={t('approvals.noMatch.title')}
          hint={t('approvals.noMatch.hint')}
          action={
            <Button
              variant="secondary"
              onClick={() => {
                setQuery('');
                setFilter('all');
              }}
            >
              {t('approvals.noMatch.clear')}
            </Button>
          }
        />
      ) : (
        <Table label={t('approvals.title')}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('approvals.tableItem')}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableVendor')}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableWhat')}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableSent')}</TableHeaderCell>
              <TableHeaderCell>{''}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {shown.map((edit) => (
              <TableRow key={edit.id}>
                <TableCell wrap>
                  <span className={styles.identity}>
                    <span className={styles.name}>
                      <bdi>{nameOf(edit) || t('approvals.noName')}</bdi>
                    </span>
                    {pick(edit.category, locale) === '' ? null : (
                      <span className={styles.meta}>
                        <bdi>{pick(edit.category, locale)}</bdi>
                      </span>
                    )}
                  </span>
                </TableCell>
                <TableCell muted wrap>
                  <bdi>{pick(edit.vendorName, locale)}</bdi>
                </TableCell>
                <TableCell wrap>
                  <span className={styles.what}>
                    {changeKeys(edit).map((key) => (
                      <span key={key} className={edit.optionsProblem ? styles.whatBroken : undefined}>
                        {t(key)}
                      </span>
                    ))}
                  </span>
                </TableCell>
                <TableCell muted>
                  {formatDay(cairoDayIso(new Date(edit.submittedAt).getTime()), locale)}
                </TableCell>
                <TableCell>
                  <Button variant="ghost" onClick={() => setOpenId(edit.id)}>
                    {t('approvals.review')}
                  </Button>
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      )}

      {open ? (
        <Sheet
          title={nameOf(open) || t('approvals.noName')}
          description={t('approvals.sheet.sent', {
            store: pick(open.vendorName, locale),
            day: formatDay(cairoDayIso(new Date(open.submittedAt).getTime()), locale),
          })}
          onClose={() => setOpenId(null)}
          footer={
            <div className={styles.sheetActions}>
              <Button variant="secondary" disabled={state.busyId !== null} onClick={() => void state.reject(open.id)}>
                {t('approvals.reject')}
              </Button>
              <Button
                disabled={state.busyId !== null || Boolean(open.optionsProblem)}
                onClick={() => void state.approve(open.id)}
              >
                {state.busyId === open.id ? t('approvals.working') : t('approvals.approve')}
              </Button>
            </div>
          }
        >
          <ApprovalDetail edit={open} />
        </Sheet>
      ) : null}
    </div>
  );
}
