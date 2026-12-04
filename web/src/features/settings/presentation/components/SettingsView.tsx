'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { SETTING_GROUPS } from '../../domain/setting-definitions';
import type { AdminSettingsState } from '../useAdminSettings';
import { SettingsCard } from './SettingsCard';
import { SettingsHistory } from './SettingsHistory';
import styles from './settings.module.css';

export function SettingsView({ state }: { state: AdminSettingsState }) {
  const { t } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.settings.error')} hint={t('admin.settings.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.settings.subtitle')}</p>
      <div className={styles.grid}>
        {SETTING_GROUPS.map((group) => (
          <SettingsCard key={group} group={group} state={state} />
        ))}
      </div>
      <SettingsHistory entries={state.history} />
    </div>
  );
}
