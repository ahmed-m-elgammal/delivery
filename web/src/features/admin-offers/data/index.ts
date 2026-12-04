import { supabaseClient } from '@/lib/supabase';
import { createFixtureOffersRepository } from './fixture-offers-repository';
import { createSupabaseOffersRepository, type OffersRepository } from './offers-repository';

export const offersRepository: OffersRepository = supabaseClient
  ? createSupabaseOffersRepository(supabaseClient)
  : createFixtureOffersRepository();

export { OffersError } from './offers-repository';
