import { layers, namedFlavor } from '@protomaps/basemaps';
import type { StyleSpecification } from 'maplibre-gl';
import { MAX_TILE_ZOOM } from './mapConfig.ts';
import type { MapEndpoints } from './mapConfig.ts';

export type MapLang = 'ar' | 'en';

const SOURCE = 'protomaps';
const ATTRIBUTION = '© OpenStreetMap contributors';

/**
 * The basemap style: one vector source (our PMTiles file), the Protomaps light
 * flavor in the dashboard's language. Light theme only (AGENTS.md, rule 2).
 */
export function buildStyle(endpoints: MapEndpoints, lang: MapLang): StyleSpecification {
  return {
    version: 8,
    glyphs: `${endpoints.assetsUrl}/fonts/{fontstack}/{range}.pbf`,
    sprite: `${endpoints.assetsUrl}/sprites/v4/light`,
    sources: {
      [SOURCE]: {
        type: 'vector',
        url: `pmtiles://${endpoints.tilesUrl}`,
        attribution: ATTRIBUTION,
        maxzoom: MAX_TILE_ZOOM,
      },
    },
    layers: layers(SOURCE, namedFlavor('light'), { lang }),
  };
}
