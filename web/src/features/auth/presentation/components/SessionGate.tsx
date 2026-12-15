'use client';

import { useEffect, useState, type ReactNode } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import { authRepository, isDemoAuth } from '../../data/auth-repository';
import { adminGateDecision, gateDecision, isAdminPath, isLoginPath } from '../../domain/auth';

/**
 * Keeps signed-out visitors on the login screen and sends signed-in ones past
 * it. The stored session is read once, on mount, and kept: moving between
 * screens never re-reads it and never blanks the page. The login screen is
 * always rendered (its form ships in the exported HTML); a session found there
 * redirects away. A protected screen renders nothing until the first read
 * finishes, so it never flashes for a signed-out visitor. Admin screens also
 * wait for the role check and send a non-admin to the vendor home. Demo builds (no
 * Supabase config) are not gated.
 */
export function SessionGate({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const [signedIn, setSignedIn] = useState<boolean | null>(null);

  useEffect(() => {
    if (isDemoAuth) return;
    let cancelled = false;
    void authRepository.hasSession().then((found) => {
      if (!cancelled) setSignedIn(found);
    });
    return () => {
      cancelled = true;
    };
  }, []);

  const needsAdmin = signedIn === true && isAdminPath(pathname);
  const [admin, setAdmin] = useState<boolean | null>(null);

  useEffect(() => {
    if (!needsAdmin || admin !== null) return;
    let cancelled = false;
    void authRepository.isAdmin().then((found) => {
      if (!cancelled) setAdmin(found);
    });
    return () => {
      cancelled = true;
    };
  }, [needsAdmin, admin]);

  useEffect(() => {
    if (needsAdmin && admin !== null && adminGateDecision(pathname, admin) === 'toHome') router.replace('/');
  }, [needsAdmin, admin, pathname, router]);

  useEffect(() => {
    if (signedIn === null) return;
    const decision = gateDecision(pathname, signedIn);
    if (decision === 'toLogin') router.replace(isAdminPath(pathname) ? '/admin/login/' : '/login/');
    else if (decision === 'toHome') {
      // an admin signing in lands on the admin home, everyone else on the vendor board
      void authRepository.isAdmin().then((found) => router.replace(found ? '/admin/' : '/'));
    }
  }, [signedIn, pathname, router]);

  if (isDemoAuth || isLoginPath(pathname)) return <>{children}</>;
  if (needsAdmin) return admin === true ? <>{children}</> : null;
  if (signedIn === true) return <>{children}</>;
  return null;
}
