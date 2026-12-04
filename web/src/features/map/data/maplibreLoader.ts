import type * as MapLibre from 'maplibre-gl';

export type MapLibreModule = typeof MapLibre;

/** Copied there by scripts/copy-map-worker.mjs before every dev and build. */
const WORKER_PATH = '/map/maplibre-gl-worker.mjs';

let loading: Promise<MapLibreModule> | null = null;

/**
 * Loads the map engine and the PMTiles protocol once per page, and only in the
 * browser: the engine needs `window`, and the dashboards are a static export, so
 * every screen that has no map never downloads it.
 */
export function loadMapLibre(): Promise<MapLibreModule> {
  if (!loading) {
    loading = Promise.all([
      import('maplibre-gl'),
      import('pmtiles'),
    ]).then(([maplibre, pmtiles]) => {
      const protocol = new pmtiles.Protocol();
      maplibre.addProtocol('pmtiles', protocol.tile);
      maplibre.setWorkerUrl(new URL(WORKER_PATH, window.location.origin).href);
      return maplibre;
    });
    loading.catch(() => {
      loading = null;
    });
  }
  return loading;
}
