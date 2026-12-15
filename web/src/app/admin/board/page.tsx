'use client';

// Admin live board, read-only (tasks.md 3.2 first slice).
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { BoardView } from '@/features/admin-board/presentation/components/BoardView';
import { useAdminBoard } from '@/features/admin-board/presentation/useAdminBoard';
import { useI18n } from '@/i18n';

export default function AdminBoardPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminBoard();

  return (
    <AdminShell activeKey="board" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.board.title')}
        subtitle={t('admin.board.subtitle')}
        session={session}
      />
      <BoardView state={state} />
    </AdminShell>
  );
}
