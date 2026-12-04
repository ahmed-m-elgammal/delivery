import { supabaseClient } from '@/lib/supabase';
import {
  createSupabasePromosRepository,
  emptyPromosRepository,
  type PromosRepository,
} from './promos-repository';

export const promosRepository: PromosRepository = supabaseClient
  ? createSupabasePromosRepository(supabaseClient)
  : emptyPromosRepository;

export { PromosError } from './promos-repository';
