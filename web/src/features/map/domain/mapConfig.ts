import type { GeoPoint } from './geo.ts';

/** Where the map opens when nothing else says: Arish, the launch city (docs/hosting-free-tiers-v1.1.md). */
export const DEFAULT_CENTER: GeoPoint = { lat: 31.1316, lon: 33.7984 };
export const DEFAULT_ZOOM = 12;
export const PIN_ZOOM = 16;
/** The extract ends at this zoom; the map overzooms past it instead of asking for tiles that do not exist. */
export const MAX_TILE_ZOOM = 15;
export const MAX_ZOOM = 19;
export const MIN_ZOOM = 5;
/** Rows of vendors the preview draws as dots: one GeoJSON source, no DOM node per vendor. */
export const VENDOR_SOURCE = 'vendors';

const PROTOMAPS_ASSETS = 'https://protomaps.github.io/basemaps-assets';

export interface MapEndpoints {
  /** The single PMTiles file: our worker in production, a local file in development. */
  tilesUrl: string;
  /** Fonts and icons the style reads. Own worker when it serves them, else the Protomaps assets. */
  assetsUrl: string;
}

/**
 * The build's public env, never user input. Next replaces only the literal
 * `process.env.NEXT_PUBLIC_X` at build time, so each one is named here; reading
 * them off a `process.env` object would leave both empty in the browser.
 */
export function buildEnv(): Record<string, string | undefined> {
  return {
    NEXT_PUBLIC_MAP_TILES_URL: process.env.NEXT_PUBLIC_MAP_TILES_URL,
    NEXT_PUBLIC_MAP_ASSETS_URL: process.env.NEXT_PUBLIC_MAP_ASSETS_URL,
  };
}

export function mapEndpoints(env: Record<string, string | undefined> = buildEnv()): MapEndpoints {
  return {
    tilesUrl: env.NEXT_PUBLIC_MAP_TILES_URL || '/map/region.pmtiles',
    assetsUrl: (env.NEXT_PUBLIC_MAP_ASSETS_URL || PROTOMAPS_ASSETS).replace(/\/$/, ''),
  };
}
