import { supabaseClient } from '@/lib/supabase';
import { MockVendorPromosRepository } from './mock-vendor-promos-repository';
import {
  createSupabaseVendorPromosRepository,
  type VendorPromosRepository,
} from './vendor-promos-repository';

/** Composition root: the vendor's real promos when configured, fixtures only in a demo build. */
export const vendorPromosRepository: VendorPromosRepository = supabaseClient
  ? createSupabaseVendorPromosRepository(supabaseClient)
  : new MockVendorPromosRepository();

export { VendorPromosError, type NewPromoArgs } from './vendor-promos-repository';
export type { VendorPromoFailure } from '../domain/promos';
