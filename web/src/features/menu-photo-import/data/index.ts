import { supabaseClient } from '@/lib/supabase';
import { createPhotoGateway, type PhotoGateway } from './photo-gateway';

const gatewayUrl = process.env.NEXT_PUBLIC_MENU_PHOTOS_URL;
const client = supabaseClient;

/** Null while the build has no gateway address or no Supabase config: the screen says so. */
export const photoGateway: PhotoGateway | null =
  gatewayUrl && client
    ? createPhotoGateway(gatewayUrl, async () => {
        const { data } = await client.auth.getSession();
        return data.session?.access_token ?? null;
      })
    : null;
