import { supabaseClient } from '@/lib/supabase';
import { createSupabaseCustomersRepository, demoCustomersRepository } from './customers-repository';

export const customersRepository = supabaseClient
  ? createSupabaseCustomersRepository(supabaseClient)
  : demoCustomersRepository;
