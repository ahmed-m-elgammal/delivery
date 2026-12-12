'use client';

import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatCount } from '@/lib/format';
import { useI18n } from '@/i18n';
import { pick, type PendingOptionGroup } from '../../domain/approvals';
import styles from './approvals.module.css';

/**
 * The choices a proposal would leave the item with, as the admin decides on it.
 *
 * This is the part an approval used to be blind to: the queue read name,
 * variants and availability, so a proposal that also carried option_groups was
 * approved without anyone seeing the groups or the add-on on each option - and
 * approving publishes them (0169 applies them in the same live edit as a price).
 */
export function OptionProposal({
  groups,
  problem = null,
}: {
  groups: PendingOptionGroup[] | null;
  /** Set when the proposal's choices cannot be approved as they stand. */
  problem?: 'unreadable' | 'incomplete' | null;
}) {
  const { t, locale } = useI18n();
  if (problem) {
    // the queue says what it cannot read instead of showing an empty list, which
    // would read as "this clears every choice"
    return (
      <div className={styles.options} role="alert">
        <span className={styles.meta}>
          {t(problem === 'unreadable' ? 'approvals.optionsUnreadable' : 'approvals.optionsIncomplete')}
        </span>
      </div>
    );
  }
  // a row written before this key existed carries nothing, and a proposal that
  // does not touch the choices is not this component's business
  if (!groups) return null;
  return (
    <div className={styles.options}>
      <span className={styles.meta}>{t('approvals.options')}</span>
      <span className={styles.meta}>
        {t(groups.length === 0 ? 'approvals.optionsCleared' : 'approvals.optionsHint')}
      </span>
      {groups.map((group, index) => (
        <div className={styles.optionGroup} key={index}>
          <span className={styles.name}>
            <bdi>{pick(group.name, locale)}</bdi>
          </span>
          <div className={styles.chips}>
            <Pill tone="primary">{t(group.kind === 'choice' ? 'opt.kindChoice' : 'opt.kindExtra')}</Pill>
            <span className={styles.meta}>
              {t('opt.min')}: {formatCount(group.minSelect, locale)}
            </span>
            <span className={styles.meta}>
              {t('opt.max')}:{' '}
              {group.kind === 'choice'
                ? formatCount(1, locale)
                : group.maxSelect === null
                  ? t('opt.noMax')
                  : formatCount(group.maxSelect, locale)}
            </span>
          </div>
          {group.minSelect > group.options.filter((entry) => entry.available).length ? (
            <Pill tone="error">{t('approvals.optionsShort')}</Pill>
          ) : null}
          <div className={styles.chips}>
            {group.options.map((option, optionIndex) => (
              <span className={styles.chip} key={optionIndex}>
                <bdi>{pick(option.name, locale)}</bdi>
                <PriceLabel piasters={option.pricePiasters} />
                {option.available ? null : <Pill tone="warning">{t('approvals.optionOff')}</Pill>}
              </span>
            ))}
          </div>
        </div>
      ))}
    </div>
  );
}
