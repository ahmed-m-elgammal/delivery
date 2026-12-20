// What the link reader answered, as the screen needs it.
//
// The reader is a Cloudflare Worker (workers/maps-link): a short Google Maps
// link is a redirect the page cannot follow, so the hop happens there and this
// side only reads the answer. Three shapes come back: a point, a point that is
// only the block (a decoded plus code), or a refusal that says why. A refusal
// is never turned into a point here - the number fields are the way out.
import type { GeoPoint } from './geo.ts';

export type LinkRefusal =
  | 'no_pin'
  | 'needs_reference'
  | 'not_a_maps_link'
  | 'unreachable'
  | 'failed'
  /** This build carries no reader address, so nothing was asked. */
  | 'not_configured';

export interface LinkResolution {
  point: GeoPoint;
  /** True for a decoded plus code: the block, not the door. The screen says so. */
  approximate: boolean;
}

const REFUSALS: readonly LinkRefusal[] = ['no_pin', 'needs_reference', 'not_a_maps_link', 'unreachable'];

export function readLinkAnswer(status: number, body: unknown): LinkResolution | LinkRefusal {
  if (status === 200 && body && typeof body === 'object') {
    const answer = body as Record<string, unknown>;
    const lat = answer.lat;
    const lon = answer.lon;
    if (typeof lat === 'number' && typeof lon === 'number' && Number.isFinite(lat) && Number.isFinite(lon)) {
      return { point: { lat, lon }, approximate: answer.approximate === true };
    }
    return 'failed';
  }
  const code = (body as { error?: unknown } | null)?.error;
  return REFUSALS.find((refusal) => refusal === code) ?? 'failed';
}
