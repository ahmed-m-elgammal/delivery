'use client';

// One proposal, in full, inside the side sheet: the store, what it changes, the
// prices before and after, the choices it would publish, and the photo it was
// read from. The table carries the decision; this carries the evidence for it.
import type { ReactNode } from 'react';
import { Callout } from '@/components/ui/Callout';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatDay } from '@/lib/format';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { pick, type PendingEdit } from '../../domain/approvals';
import { MenuPhoto } from './MenuPhoto';
import { OptionProposal } from './OptionProposal';
import styles from './approvals.module.css';

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className={styles.detailRow}>
      <span className={styles.detailLabel}>{label}</span>
      <span className={styles.detailValue}>{children}</span>
    </div>
  );
}

export function ApprovalDetail({ edit }: { edit: PendingEdit }) {
  const { t, locale } = useI18n();
  const sent = formatDay(cairoDayIso(new Date(edit.submittedAt).getTime()), locale);
  const prices = edit.changes.filter((change) => change.newPricePiasters !== null);
  const stock = edit.changes.filter((change) => change.newPricePiasters === null && change.available !== null);

  return (
    <div className={styles.detail}>
      <Row label={t('approvals.tableVendor')}>
        <bdi>{pick(edit.vendorName, locale)}</bdi>
      </Row>
      {pick(edit.category, locale) === '' ? null : (
        <Row label={t('approvals.category')}>
          <bdi>{pick(edit.category, locale)}</bdi>
        </Row>
      )}
      <Row label={t('approvals.tableSent')}>{sent}</Row>

      {edit.kind === 'catalog' ? <Callout tone="info">{t('approvals.catalogNote')}</Callout> : null}
      {edit.kind === 'removal' ? <Callout tone="warning">{t('approvals.removalNote')}</Callout> : null}

      {edit.renameTo ? (
        <Row label={t('approvals.renameTo')}>
          <bdi>{pick(edit.renameTo, locale)}</bdi>
        </Row>
      ) : null}
      {edit.moveToCategory ? (
        <Row label={t('approvals.categoryTo')}>
          <bdi>{pick(edit.moveToCategory, locale)}</bdi>
        </Row>
      ) : null}
      {edit.preparation === null ? null : (
        <Row label={t('approvals.preparation')}>
          {t(edit.preparation ? 'approvals.preparationOn' : 'approvals.preparationOff')}
        </Row>
      )}
      {edit.archive ? (
        <Row label={t('approvals.archiveKind')}>{t('approvals.archiveNote')}</Row>
      ) : null}

      {prices.length === 0 ? null : (
        <Row label={t('approvals.row.price')}>
          <span className={styles.chips}>
            {prices.map((change, index) => (
              <span className={styles.chip} key={index}>
                {change.label ? <bdi>{pick(change.label, locale)}</bdi> : null}
                {change.oldPricePiasters === null ? null : (
                  <>
                    <span className={styles.oldPrice}>
                      <PriceLabel piasters={change.oldPricePiasters} />
                    </span>
                    <span className={styles.meta}>{t('approvals.to')}</span>
                  </>
                )}
                <PriceLabel piasters={change.newPricePiasters as number} />
              </span>
            ))}
          </span>
        </Row>
      )}

      {stock.length === 0 ? null : (
        <Row label={t('approvals.row.stock')}>
          <span className={styles.chips}>
            {stock.map((change, index) => (
              <span className={styles.chip} key={index}>
                {change.label ? <bdi>{pick(change.label, locale)}</bdi> : null}
                <Pill tone={change.available ? 'success' : 'warning'}>
                  {t(change.available ? 'approvals.backInStock' : 'menu.out')}
                </Pill>
              </span>
            ))}
          </span>
        </Row>
      )}

      {edit.variants.length === 0 ? null : (
        <Row label={t('approvals.variants')}>
          <span className={styles.chips}>
            {edit.variants.map((variant, index) => (
              <span className={styles.chip} key={index}>
                {variant.label ? <bdi>{pick(variant.label, locale)}</bdi> : null}
                <PriceLabel piasters={variant.pricePiasters} />
                {variant.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
              </span>
            ))}
          </span>
        </Row>
      )}

      {edit.optionGroups === null && !edit.optionsProblem ? null : (
        <div className={styles.detailBlock}>
          <OptionProposal groups={edit.optionGroups} problem={edit.optionsProblem ?? null} />
        </div>
      )}

      {edit.photoKey ? (
        <div className={styles.detailBlock}>
          <span className={styles.detailLabel}>{t('approvals.photo.alt')}</span>
          <MenuPhoto photoKey={edit.photoKey} />
        </div>
      ) : null}

      {edit.optionsProblem ? (
        <Callout tone="warning">{t(`approvals.options${edit.optionsProblem === 'unreadable' ? 'Unreadable' : 'Incomplete'}`)}</Callout>
      ) : null}
    </div>
  );
}
