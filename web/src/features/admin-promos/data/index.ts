import { supabaseClient } from '@/lib/supabase';
import { MockPromosRepository } from './mock-promos-repository';
import {
  createSupabasePromosRepository,
  type PromosRepository,
} from './promos-repository';

/** Composition root: the real promos when configured, fixtures in a demo build. */
export const promosRepository: PromosRepository = supabaseClient
  ? createSupabasePromosRepository(supabaseClient)
  : new MockPromosRepository();

export { PromosError } from './promos-repository';
