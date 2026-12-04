'use client';

// Insights screen: what sells, when orders come in, and how many are turned away.
import { AppShell } from '@/components/ui/AppShell';
import { InsightsView } from '@/features/vendor-insights/presentation/components/InsightsView';
import { useInsights } from '@/features/vendor-insights/presentation/useInsights';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function InsightsPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const insights = useInsights();

  return (
    <AppShell activeKey="insights" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('insights.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <InsightsView state={insights} />
    </AppShell>
  );
}
