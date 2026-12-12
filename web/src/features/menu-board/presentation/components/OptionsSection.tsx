'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { localName, type MenuItem } from '@/features/menu/domain/menu';
import type { ItemOptionGroup } from '@/features/menu/domain/itemOptions';
import { useItemOptions } from '../useItemOptions';
import { OptionGroupEditor } from './OptionGroupEditor';
import styles from './options.module.css';

/** What the item offers now, as a customer would read it: the group, its bounds, its options. */
function ChoicesSummary({ groups }: { groups: ItemOptionGroup[] }) {
  const { t, locale } = useI18n();
  if (groups.length === 0) return <p className={styles.hintSoft}>{t('opt.none')}</p>;
  return (
    <>
      {groups.map((group, index) => (
        <div className={styles.groupCard} key={index}>
          <span className={styles.name}>
            <bdi>{localName(group.nameAr, group.nameEn, locale)}</bdi>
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
                <bdi>{localName(option.nameAr, option.nameEn, locale)}</bdi>
                <PriceLabel piasters={option.pricePiasters} />
                {option.available ? null : <Pill tone="warning">{t('opt.availableOff')}</Pill>}
              </span>
            ))}
          </div>
        </div>
      ))}
    </>
  );
}

/**
 * The choices section of the item editor. It opens on what the item sells now
 * and turns into the editor on demand, so the sheet stays short for the vendor
 * who only came to change a price.
 *
 * The send is its own button, apart from the sheet's, because the vendor's door
 * for choices (0171) queues an option set on its own row: the database keeps one
 * pending row per item, so a rename and a set of choices cannot travel together
 * and each has to be sent when the other is not waiting.
 */
export function OptionsSection({
  item,
  pending,
  onQueued,
}: {
  item: MenuItem;
  /** A change for this item is already waiting for approval. */
  pending: boolean;
  onQueued: () => void;
}) {
  const { t } = useI18n();
  const options = useItemOptions(item.id, onQueued);
  const [editing, setEditing] = useState(false);
  const outcome = options.outcome;
  const refusal =
    outcome === 'failed' ? t('opt.failed') : outcome === 'notAllowed' ? t('opt.notAllowed') : outcome === 'alreadyPending' ? t('opt.pending') : null;

  return (
    <section className={styles.section} aria-label={t('opt.title')}>
      <div className={styles.sectionHead}>
        <h3 className={styles.sectionTitle}>{t('opt.title')}</h3>
        {pending ? null : (
          <Button variant="ghost" onClick={() => setEditing((open) => !open)}>
            {t(editing ? 'opt.done' : 'opt.edit')}
          </Button>
        )}
      </div>
      <p className={styles.hint}>{t('opt.hint')}</p>
      {pending ? <p className={styles.hintSoft}>{t('opt.pending')}</p> : null}
      {options.status === 'error' ? (
        <div className={styles.notice} role="alert">
          <span>{t('opt.loadFailed')}</span>
          <Button variant="secondary" onClick={options.retry}>
            {t('opt.retry')}
          </Button>
        </div>
      ) : options.status === 'loading' ? (
        <p className={styles.hintSoft}>{t('opt.loading')}</p>
      ) : editing ? (
        <>
          {options.groups.map((group, index) => (
            <OptionGroupEditor
              key={group.key}
              group={group}
              index={index}
              count={options.groups.length}
              state={options}
            />
          ))}
          <div className={styles.actions}>
            <Button variant="secondary" onClick={options.addGroup}>
              {t('opt.addGroup')}
            </Button>
          </div>
          {options.problems.length > 0 ? (
            <p className={styles.problem} role="alert">
              {t('opt.fixFirst')}
            </p>
          ) : null}
          {outcome === 'noChange' ? <p className={styles.hintSoft}>{t('opt.noChange')}</p> : null}
          {refusal ? (
            <p className={styles.problem} role="alert">
              {refusal}
            </p>
          ) : null}
          {outcome === 'queued' ? (
            <div className={styles.notice} role="status" aria-live="polite">
              <span>{t('opt.queued')}</span>
            </div>
          ) : null}
          <div className={styles.actions}>
            {/* secondary: the sheet's own Send stays the one filled button on screen */}
            <Button variant="secondary" onClick={options.submit} disabled={options.busy || pending}>
              {options.busy ? t('opt.sending') : t('opt.send')}
            </Button>
          </div>
        </>
      ) : (
        <ChoicesSummary groups={options.live} />
      )}
    </section>
  );
}
