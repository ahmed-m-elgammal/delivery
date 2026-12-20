'use client';

// Asking the link reader about one pasted link.
//
// The address is a build value (NEXT_PUBLIC_MAPS_LINK_URL) because the worker is
// deployed per environment: the test dashboard and production are two workers.
// A build without the value is not broken, it just has no reader, and the field
// says so instead of failing silently.
import type { GeoPoint } from '../domain/geo';
import { readLinkAnswer, type LinkRefusal, type LinkResolution } from '../domain/mapsLink';

/** Read at call time: the address is a build value, and a build without one is a state, not a crash. */
const readerUrl = () => (process.env.NEXT_PUBLIC_MAPS_LINK_URL ?? '').replace(/\/$/, '');

export async function resolveMapsLink(link: string, near: GeoPoint | null): Promise<LinkResolution | LinkRefusal> {
  const reader = readerUrl();
  if (!reader) return 'not_configured';
  const url = new URL(`${reader}/resolve`);
  url.searchParams.set('url', link.trim());
  if (near) url.searchParams.set('near', `${near.lat},${near.lon}`);
  try {
    const response = await fetch(url.toString(), { headers: { accept: 'application/json' } });
    const body: unknown = await response.json().catch(() => null);
    return readLinkAnswer(response.status, body);
  } catch {
    return 'failed';
  }
}
