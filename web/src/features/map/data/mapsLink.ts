'use client';

// Asking about one pasted link.
//
// The hop happens in the reverse-geocode function (supabase/functions/
// reverse-geocode/mapsLink.ts): a maps.app.goo.gl link is a redirect, Google
// sends no CORS header, and the page cannot follow it. The function is the door
// the dashboards already have, so there is no second address to configure: the
// build's own Supabase values are enough, and a build with no backend simply has
// no reader and says so.
import type { GeoPoint } from '../domain/geo';
import { readLinkAnswer, type LinkRefusal, type LinkResolution } from '../domain/mapsLink';

const ROUTE = '/functions/v1/reverse-geocode/maps-link';

/** Read at call time: a build without these has no reader, which is a state, not a crash. */
const backend = () => ({
  url: (process.env.NEXT_PUBLIC_SUPABASE_URL ?? '').replace(/\/$/, ''),
  key: process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ?? '',
});

export async function resolveMapsLink(link: string, near: GeoPoint | null): Promise<LinkResolution | LinkRefusal> {
  const { url, key } = backend();
  if (!url || !key) return 'not_configured';
  try {
    const response = await fetch(`${url}${ROUTE}`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        accept: 'application/json',
        apikey: key,
        authorization: `Bearer ${key}`,
      },
      body: JSON.stringify({ link: link.trim(), near: near ?? undefined }),
    });
    const body: unknown = await response.json().catch(() => null);
    return readLinkAnswer(response.status, body);
  } catch {
    return 'failed';
  }
}
