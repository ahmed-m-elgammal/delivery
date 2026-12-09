'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { itemName, type MenuItem } from '@/features/menu/domain/menu';
import { Sheet } from './Sheet';
import styles from './board.module.css';

/**
 * The bulk price path: every one-price item in one list, typed through, sent
 * together. "Together" is the screen, not the row: the database keeps one
 * pending row per item, so a section of fifty repriced dishes is fifty pending
 * rows that an admin still approves one at a time. An item whose change is
 * already waiting is shown but locked, because a second row would be refused.
 */
export function PricesSheet({
  items,
  drafts,
  count,
  problem,
  busy,
  onChange,
  onSend,
  onClose,
}: {
  items: MenuItem[];
  drafts: Record<string, string>;
  count: number;
  problem: 'badPrice' | 'noChange' | null;
  busy: boolean;
  onChange: (itemId: string, text: string) => void;
  onSend: () => void;
  onClose: () => void;
}) {
  const { t, locale } = useI18n();
  return (
    <Sheet open title={t('menuBoard.pricesTitle')} onClose={onClose}>
      <p className={styles.hintSoft}>{t('menuBoard.pricesHint')}</p>
      <div className={styles.sheetFields}>
        {items.map((item) => {
          const name = itemName(item, locale);
          const text = drafts[item.id];
          if (text === undefined) {
            return (
              <p key={item.id} className={styles.priceSizes}>
                {name}: {t('menuBoard.pricesSizes')}
              </p>
            );
          }
          return (
            <TextField
              key={item.id}
              label={`${name} (${t('common.egp')})`}
              inputMode="decimal"
              dir="ltr"
              value={text}
              disabled={item.pendingEdit}
              onChange={(event) => onChange(item.id, event.target.value)}
            />
          );
        })}
      </div>
      {problem ? (
        <p className={styles.sheetProblem} role="alert">
          {problem === 'badPrice' ? t('menuBoard.pricesBad') : t('menuBoard.pricesNone')}
        </p>
      ) : null}
      <div className={styles.sheetActions}>
        <Button onClick={onSend} disabled={busy || count === 0}>
          {busy ? t('menuBoard.sending') : t('menuBoard.sendPrices', { count: String(count) })}
        </Button>
        <Button variant="secondary" onClick={onClose} disabled={busy}>
          {t('details.cancel')}
        </Button>
      </div>
    </Sheet>
  );
}
