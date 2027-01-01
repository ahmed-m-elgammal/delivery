'use client';

// The vendor's menu as a grid: one column per catalog, its items as rows, add
// item and add column at the end of the columns, and a click on a column opens
// it alone. The same screen for every kind of vendor - a restaurant's sections,
// a market's aisles, a shop's shelves - because a column is just a category the
// shop already has.
import Link from 'next/link';
import { AppShell } from '@/components/ui/AppShell';
import { MenuBoardView } from '@/features/menu-board/presentation/components/MenuBoardView';
import { useMenuBoard } from '@/features/menu-board/presentation/useMenuBoard';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';
import styles from './menu-page.module.css';

export default function MenuPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const board = useMenuBoard(session.vendor?.id ?? null);

  return (
    <AppShell activeKey="menu" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('menuBoard.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <p className={styles.attachLink}>
        <Link href="/menu/photos/">{t('attach.open')}</Link>
      </p>
      <MenuBoardView state={board} />
    </AppShell>
  );
}
