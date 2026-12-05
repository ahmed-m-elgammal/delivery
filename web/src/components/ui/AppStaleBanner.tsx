'use client';

// A refresh that failed while rows are already on screen. The rows stay; this
// says they may be old. The rule behind it is in stale-state.ts.
import { useI18n } from '@/i18n';
import { IconAlert } from './icons';
import styles from './app-stale-banner.module.css';

/**
 * Pinned above the rows it describes, never in their place. Icon and words, so
 * the state does not rest on colour alone, and role=status so a screen reader
 * says it once when it appears.
 */
export function AppStaleBanner() {
  const { t } = useI18n();
  return (
    <p className={styles.banner} role="status" aria-live="polite">
      <IconAlert size="sm" />
      <span>{t('common.stale')}</span>
    </p>
  );
}
