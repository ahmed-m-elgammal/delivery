'use client';

import { useEffect, useState, type ReactNode } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import { authRepository, isDemoAuth } from '../../data/auth-repository';
import { gateDecision } from '../../domain/auth';

/**
 * Keeps signed-out visitors on the login screen and sends signed-in ones past
 * it. Renders nothing until the stored session has been read, so a protected
 * screen never flashes. Demo builds (no Supabase config) are not gated.
 */
export function SessionGate({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const [allowedPath, setAllowedPath] = useState<string | null>(null);

  useEffect(() => {
    if (isDemoAuth) return;
    let cancelled = false;
    void authRepository.hasSession().then((signedIn) => {
      if (cancelled) return;
      const decision = gateDecision(pathname, signedIn);
      if (decision === 'allow') setAllowedPath(pathname);
      else router.replace(decision === 'toLogin' ? '/login/' : '/');
    });
    return () => {
      cancelled = true;
    };
  }, [pathname, router]);

  if (isDemoAuth || allowedPath === pathname) return <>{children}</>;
  return null;
}
