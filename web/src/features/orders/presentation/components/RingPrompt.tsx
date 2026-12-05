'use client';

import { Button } from '@/components/ui/Button';
import { IconVolumeOff } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import styles from './orders.module.css';

interface RingPromptProps {
  onEnable: () => void;
}

/**
 * One quiet line on the board, shown only when a new order arrived and the
 * browser refused to let the ring sound. It says what happened and offers the
 * single tap that fixes it, instead of the board pretending it rang.
 */
export function RingPrompt({ onEnable }: RingPromptProps) {
  const { t } = useI18n();
  return (
    <div className={styles.ringPrompt} role="status">
      <span className={styles.ringPromptIcon} aria-hidden="true">
        <IconVolumeOff size="sm" />
      </span>
      <span className={styles.ringPromptText}>{t('ring.blocked')}</span>
      <Button variant="ghost" onClick={onEnable}>
        {t('ring.enable')}
      </Button>
    </div>
  );
}
