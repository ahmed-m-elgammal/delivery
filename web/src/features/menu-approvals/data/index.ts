import { supabaseClient } from '@/lib/supabase';
import { createSupabaseMenuApprovalsRepository, emptyMenuApprovalsRepository } from './menu-approvals-repository';

export const menuApprovalsRepository = supabaseClient
  ? createSupabaseMenuApprovalsRepository(supabaseClient)
  : emptyMenuApprovalsRepository;
