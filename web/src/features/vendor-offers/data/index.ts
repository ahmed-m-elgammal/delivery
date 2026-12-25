import { supabaseClient } from '@/lib/supabase';
import { createFixtureVendorOffersRepository } from './fixture-vendor-offers-repository';
import {
  createSupabaseVendorOffersRepository,
  type VendorOffersRepository,
} from './vendor-offers-repository';

/** The vendor's own offers. A build with no Supabase config keeps them in memory. */
export const vendorOffersRepository: VendorOffersRepository = supabaseClient
  ? createSupabaseVendorOffersRepository(supabaseClient)
  : createFixtureVendorOffersRepository();

export type { VendorOffersRepository, SubmitOfferInput } from './vendor-offers-repository';
export { VendorOffersError } from './vendor-offers-repository';
