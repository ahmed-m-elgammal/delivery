import { supabaseClient } from '@/lib/supabase';
import { createBrandingGateway, type BrandingGateway } from './branding-gateway';
import { createFixtureBrandingRepository } from './fixture-branding-repository';
import { createSupabaseBrandingRepository, type BrandingRepository } from './branding-repository';

const gatewayUrl = process.env.NEXT_PUBLIC_MENU_PHOTOS_URL;

/**
 * Null while the build has no gateway address or no Supabase config: the
 * screen says pictures cannot be uploaded here instead of offering a button
 * that cannot work.
 */
const client = supabaseClient;

export const brandingGateway: BrandingGateway | null =
  gatewayUrl && client
    ? createBrandingGateway(gatewayUrl, async () => {
        const { data } = await client.auth.getSession();
        return data.session?.access_token ?? null;
      })
    : null;

/** The public address the stored pictures are read back from, for the previews. */
export const brandingBaseUrl: string = gatewayUrl ?? '';

export const brandingRepository: BrandingRepository = supabaseClient
  ? createSupabaseBrandingRepository(supabaseClient)
  : createFixtureBrandingRepository();

export type { BrandingRepository } from './branding-repository';
export { BrandingError } from './branding-repository';
export type { BrandingGateway } from './branding-gateway';
export { BrandingGatewayError } from './branding-gateway';
