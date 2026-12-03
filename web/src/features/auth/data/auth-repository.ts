import { createClient } from '@supabase/supabase-js';
import type { AuthRepository } from '../domain/auth';
import { mockAuthRepository } from './mock-auth';
import { createSupabaseAuthRepository } from './supabase-auth';

// Public client values (URL + publishable key), baked in at build time. Never
// put the service-role key here. Without them the build keeps the demo seam.
const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const publishableKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;

/** True while the build has no Supabase config and sign-in is the demo seam. */
export const isDemoAuth = !(url && publishableKey);

export const authRepository: AuthRepository =
  !isDemoAuth && url && publishableKey
    ? createSupabaseAuthRepository(createClient(url, publishableKey))
    : mockAuthRepository;
