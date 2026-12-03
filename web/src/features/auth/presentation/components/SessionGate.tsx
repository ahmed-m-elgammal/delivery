'use client';

import { useEffect, useState, type ReactNode } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import { authRepository, isDemoAuth } from '../../data/auth-repository';
import { gateDecision, isLoginPath } from '../../domain/auth';

/**
 * Keeps signed-out visitors on the login screen and sends signed-in ones past
 * it. The stored session is read once, on mount, and kept: moving between
 * screens never re-reads it and never blanks the page. The login screen is
 * always rendered (its form ships in the exported HTML); a session found there
 * redirects away. A protected screen renders nothing until the first read
 * finishes, so it never flashes for a signed-out visitor. Demo builds (no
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

  useEffect(() => {
    if (signedIn === null) return;
    const decision = gateDecision(pathname, signedIn);
    if (decision === 'toLogin') router.replace('/login/');
    else if (decision === 'toHome') router.replace('/');
  }, [signedIn, pathname, router]);

  if (isDemoAuth || isLoginPath(pathname) || signedIn === true) return <>{children}</>;
  return null;
}
