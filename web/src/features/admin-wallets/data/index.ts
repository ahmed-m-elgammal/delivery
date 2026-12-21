import { supabaseClient } from '@/lib/supabase';
import { createMockWalletsRepository } from './mock-wallets-repository.ts';
import { createSupabaseWalletsRepository } from './supabase-wallets-repository.ts';

// The one place the Wallets tab picks its data source: the signed-in admin's
// Supabase session on a configured build, an in-memory demo otherwise.
export const walletsRepository = supabaseClient
  ? createSupabaseWalletsRepository(supabaseClient)
  : createMockWalletsRepository();
