'use client';

import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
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
export function OptionProposal({ groups }: { groups: PendingOptionGroup[] | null }) {
  const { t, locale } = useI18n();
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
              {t('opt.min')}: {String(group.minSelect)}
            </span>
            <span className={styles.meta}>
              {t('opt.max')}: {group.maxSelect === null ? t('opt.noMax') : String(group.maxSelect)}
            </span>
          </div>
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
