import { supabaseClient } from '@/lib/supabase';
import { createSupabaseMenuApprovalsRepository } from './menu-approvals-repository';
import { createFixtureMenuApprovalsRepository } from './fixture-menu-approvals-repository';

export const menuApprovalsRepository = supabaseClient
  ? createSupabaseMenuApprovalsRepository(supabaseClient)
  : createFixtureMenuApprovalsRepository();
