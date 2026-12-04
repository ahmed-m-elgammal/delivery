import { supabaseClient } from '@/lib/supabase';
import { createSupabaseCustomersRepository, emptyCustomersRepository } from './customers-repository';

export const customersRepository = supabaseClient
  ? createSupabaseCustomersRepository(supabaseClient)
  : emptyCustomersRepository;
