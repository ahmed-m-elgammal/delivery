import { isDemoBackend, supabaseClient } from '@/lib/supabase';
import type { AuthRepository } from '../domain/auth';
import { mockAuthRepository } from './mock-auth';
import { createSupabaseAuthRepository } from './supabase-auth';

/** True while the build has no Supabase config and sign-in is the demo seam. */
export const isDemoAuth = isDemoBackend;

export const authRepository: AuthRepository = supabaseClient
  ? createSupabaseAuthRepository(supabaseClient)
  : mockAuthRepository;
