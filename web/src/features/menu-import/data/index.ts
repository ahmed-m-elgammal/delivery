import { supabaseClient } from '@/lib/supabase';
import { createSupabaseMenuImportRepository, localMenuImportRepository } from './menu-import-repository';

/** Real writes when the build has Supabase config; otherwise the local demo seam. */
export const menuImportRepository = supabaseClient
  ? createSupabaseMenuImportRepository(supabaseClient)
  : localMenuImportRepository;

export const importWritesToBackend = supabaseClient !== null;
