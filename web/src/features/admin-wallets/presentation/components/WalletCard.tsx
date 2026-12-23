'use client';

// One card of the Wallets tab: its rows, then one save for the whole card, so a
// number and the limit beside it cannot half-save. The write is the same call
// the Settings screen makes (update_settings), so the rules, the bounds and the
// change log are the ones that already exist.
import type { ReactNode } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import type { WalletCard as WalletCardName } from '../../domain/wallets';
import type { AdminWalletsState } from '../useAdminWallets';
import styles from './wallets.module.css';

export function WalletCard({
  id,
  titleKey,
  hintKey,
  note,
  card,
  state,
  children,
}: {
  id: string;
  titleKey: string;
  hintKey: string;
  /** One more line about how the card behaves, when the hint is not enough. */
  note?: string;
  card: WalletCardName;
  state: AdminWalletsState;
  children: ReactNode;
}) {
  const { t } = useI18n();
  const saving = state.isSaving(card);
  const notice = state.noticeFor(card);
  const dirty = state.isDirty(card);
  const failedLabel = notice?.key ? t(`admin.wallets.f.${notice.key}.label`) : '';

  return (
    <section className={layout.section} aria-labelledby={id}>
      <header className={styles.cardHead}>
        <h2 className={layout.sectionTitle} id={id}>
          {t(titleKey)}
        </h2>
        <p className={layout.sectionNote}>{t(hintKey)}</p>
        {note ? <p className={layout.sectionNote}>{note}</p> : null}
      </header>

      <ul className={styles.rows}>{children}</ul>

      {notice?.kind === 'error' ? (
        <Callout tone="danger">
          {t(`admin.wallets.fail.${notice.failure ?? 'failed'}`, { label: failedLabel })}
        </Callout>
      ) : null}

      <footer className={styles.cardFoot}>
        {notice?.kind === 'saved' ? (
          <span className={styles.saved} role="status">
            {t('admin.wallets.saved')}
          </span>
        ) : null}
        <div className={styles.actions}>
          {dirty ? (
            <Button variant="ghost" disabled={saving} onClick={() => state.discard(card)}>
              {t('admin.wallets.discard')}
            </Button>
          ) : null}
          <Button disabled={!state.canSave(card)} onClick={() => state.save(card)}>
            {saving ? t('admin.wallets.saving') : t('admin.wallets.save')}
          </Button>
        </div>
      </footer>
    </section>
  );
}
