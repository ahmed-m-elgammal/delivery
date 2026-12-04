import { createClient, type SupabaseClient } from '@supabase/supabase-js';

// Public client values (URL + publishable key), baked in at build time. Never
// put the service-role key here: every call from the browser runs on the
// signed-in person's own session, so row level security does the protecting.
const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const publishableKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;

/** True while the build has no Supabase config and everything runs on the demo seam. */
export const isDemoBackend = !(url && publishableKey);

/** One shared client, so there is one session. Null in a demo build. */
export const supabaseClient: SupabaseClient | null =
  url && publishableKey ? createClient(url, publishableKey) : null;
