'use client';

import { useCallback } from 'react';
import { authRepository } from '@/features/auth/data/auth-repository';
import { demoAdmin, type AdminIdentity } from '../domain/admin-identity';

export interface AdminSessionState {
  admin: AdminIdentity;
  signOut: () => void;
}

/** Admin header state: who is signed in and how to leave. */
export function useAdminSession(): AdminSessionState {
  const signOut = useCallback(() => {
    void authRepository
      .signOut()
      .catch(() => {})
      .finally(() => {
        window.location.href = '/login/';
      });
  }, []);

  return { admin: demoAdmin, signOut };
}
