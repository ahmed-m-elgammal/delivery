'use client';

import { useCallback, useEffect, useState } from 'react';
import { authRepository } from '@/features/auth/data/auth-repository';
import { supabaseClient } from '@/lib/supabase';
import { readAdminIdentity } from '../data/admin-identity-repository';
import { demoAdmin, type AdminIdentity } from '../domain/admin-identity';

export interface AdminSessionState {
  admin: AdminIdentity;
  signOut: () => void;
}

/** Placeholder shown for the moment the real name is loading. */
const LOADING_ADMIN: AdminIdentity = { id: '', nameAr: '...', nameEn: '...', initialAr: '-', initialEn: '-' };

/** Admin header state: who is signed in (from the database) and how to leave. */
export function useAdminSession(): AdminSessionState {
  // a demo build has no backend, so it keeps the fixture admin
  const [admin, setAdmin] = useState<AdminIdentity>(supabaseClient ? LOADING_ADMIN : demoAdmin);

  useEffect(() => {
    if (!supabaseClient) return;
    let cancelled = false;
    void readAdminIdentity(supabaseClient).then((identity) => {
      if (!cancelled && identity) setAdmin(identity);
    });
    return () => {
      cancelled = true;
    };
  }, []);

  const signOut = useCallback(() => {
    void authRepository
      .signOut()
      .catch(() => {})
      .finally(() => {
        window.location.href = '/login/';
      });
  }, []);

  return { admin, signOut };
}
