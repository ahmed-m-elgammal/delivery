import { supabaseClient } from '@/lib/supabase';
import { createFixtureBranchRepository } from './fixture-branch-repository';
import { createSupabaseBranchRepository, type BranchRepository } from './branch-repository';

export const branchRepository: BranchRepository = supabaseClient
  ? createSupabaseBranchRepository(supabaseClient)
  : createFixtureBranchRepository();

export type { BranchRepository } from './branch-repository';
export { BranchError } from './branch-repository';
