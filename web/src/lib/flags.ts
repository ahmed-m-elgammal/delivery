/** Features that are not ready for vendors yet, and the honest test for each. */

/**
 * Menu photo import posts photographs to a gateway and needs a Supabase session,
 * which is exactly what the screen's own gateway needs. With either missing the
 * link is not rendered and the page says it is not ready, so the first thing a
 * vendor tries is never the thing that fails. Flip it by configuring the build,
 * not by editing this file.
 */
export const menuPhotoImport =
  Boolean(process.env.NEXT_PUBLIC_MENU_PHOTOS_URL) && Boolean(process.env.NEXT_PUBLIC_SUPABASE_URL);
