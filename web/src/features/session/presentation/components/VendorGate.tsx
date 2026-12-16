'use client';

import type { ReactNode } from 'react';
import { usePathname } from 'next/navigation';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { isLoginPath, isResetPath } from '@/features/auth/domain/auth';
import { authRepository } from '@/features/auth/data/auth-repository';
import { useI18n } from '@/i18n';
import { useVendorIdentity } from '../VendorSessionProvider';
import { StoreChooser } from './StoreChooser';
import gate from './vendor-gate.module.css';

const isAdminPath = (pathname: string) => pathname === '/admin' || pathname.startsWith('/admin/');

/**
 * Vendor screens need a vendor branch. A login that is not linked to one gets a
 * plain explanation instead of a board that would read nothing. Login and admin
 * screens pass through.
 */
export function VendorGate({ children }: { children: ReactNode }) {
  const { t } = useI18n();
  const pathname = usePathname();
  const { status, reload } = useVendorIdentity();

  if (isLoginPath(pathname) || isResetPath(pathname) || isAdminPath(pathname) || status === 'ready') return <>{children}</>;
  if (status === 'loading') return <div className={gate.page}>{t('common.loading')}</div>;
  // more than one store and none chosen: ask, with the stores as buttons. This
  // is what makes the gateway's vendor_required answer something a person can
  // act on rather than a dead end.
  if (status === 'choosing') return <StoreChooser />;

  const signOut = () => {
    void authRepository
      .signOut()
      .catch(() => {})
      .finally(() => {
        window.location.href = '/login/';
      });
  };

  return (
    <div className={gate.page}>
      <div className={gate.card}>
        {status === 'error' ? (
          <>
            <EmptyState title={t('session.error.title')} hint={t('session.error.hint')} />
            <Button onClick={reload}>{t('common.retry')}</Button>
          </>
        ) : (
          <EmptyState title={t('session.noBranch.title')} hint={t('session.noBranch.hint')} />
        )}
        <Button variant="secondary" onClick={signOut}>
          {t('common.signOut')}
        </Button>
      </div>
    </div>
  );
}
