import { supabaseClient } from '@/lib/supabase';
import { createFixtureMenuRepository } from './fixture-menu-repository';
import { createItemPhotoGateway, type ItemPhotoGateway } from './item-photo-gateway';
import { createSupabaseMenuRepository, type MenuRepository } from './menu-repository';

export const menuRepository: MenuRepository = supabaseClient
  ? createSupabaseMenuRepository(supabaseClient)
  : createFixtureMenuRepository();

const gatewayUrl = process.env.NEXT_PUBLIC_MENU_PHOTOS_URL;
const client = supabaseClient;

/**
 * Null while the build has no gateway address or no Supabase config: the item
 * sheet says pictures cannot be uploaded here instead of offering a button that
 * cannot work.
 */
export const itemPhotoGateway: ItemPhotoGateway | null =
  gatewayUrl && client
    ? createItemPhotoGateway(gatewayUrl, async () => {
        const { data } = await client.auth.getSession();
        return data.session?.access_token ?? null;
      })
    : null;

/** The public address an item's stored picture is read back from, for previews. */
export const itemPhotoBaseUrl: string = gatewayUrl ?? '';

export { MenuError, SectionRemovalError } from './menu-repository';
export type { MenuFailure, MenuRepository } from './menu-repository';
export type { ItemPhotoGateway } from './item-photo-gateway';
export { ItemPhotoGatewayError } from './item-photo-gateway';
