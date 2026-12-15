'use client';

// Menu board: items live in their category sections and you move one by
// dragging it onto another section. Nothing is written from the browser: a move
// becomes one pending item edit and an admin approves it, so the card stays in
// its live section with a waiting pill until then.
import { AppShell } from '@/components/ui/AppShell';
import { MenuBoardView } from '@/features/menu-board/presentation/components/MenuBoardView';
import { useMenuBoard } from '@/features/menu-board/presentation/useMenuBoard';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuBoardPage() {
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
      <MenuBoardView state={board} vendorId={session.vendor?.id ?? null} />
    </AppShell>
  );
}
