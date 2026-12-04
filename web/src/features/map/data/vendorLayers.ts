import type { GeoJSONSource, Map as MapLibreMap } from 'maplibre-gl';
import { VENDOR_SOURCE } from '../domain/mapConfig';
import { isUsablePin, type GeoPoint } from '../domain/geo';

export interface VendorDot extends GeoPoint {
  id: string;
}

export interface VendorColors {
  dot: string;
  ring: string;
  clusterText: string;
}

export const DOT_LAYER = 'vendor-dots';
export const CLUSTER_LAYER = 'vendor-clusters';
const COUNT_LAYER = 'vendor-cluster-count';

/** Above this many vendors the dots merge into counted clusters, so panning stays smooth on a phone. */
export const CLUSTER_THRESHOLD = 1000;
const CLUSTER_MAX_ZOOM = 14;
const CLUSTER_RADIUS = 48;
const DOT_RADIUS = 7;
const DOT_STROKE = 2;
const COUNT_TEXT_SIZE = 12;
const COUNT_FONT = 'Noto Sans Medium';

export const shouldCluster = (count: number): boolean => count > CLUSTER_THRESHOLD;

const toFeatures = (vendors: readonly VendorDot[]) => ({
  type: 'FeatureCollection' as const,
  features: vendors.filter(isUsablePin).map((v) => ({
    type: 'Feature' as const,
    properties: { id: v.id },
    geometry: { type: 'Point' as const, coordinates: [v.lon, v.lat] },
  })),
});

const clustered = new WeakMap<MapLibreMap, boolean>();

function install(map: MapLibreMap, vendors: readonly VendorDot[], colors: VendorColors): void {
  const cluster = shouldCluster(vendors.length);
  clustered.set(map, cluster);
  map.addSource(VENDOR_SOURCE, {
    type: 'geojson',
    data: toFeatures(vendors),
    cluster,
    clusterMaxZoom: CLUSTER_MAX_ZOOM,
    clusterRadius: CLUSTER_RADIUS,
  });
  map.addLayer({
    id: DOT_LAYER,
    type: 'circle',
    source: VENDOR_SOURCE,
    filter: ['!', ['has', 'point_count']],
    paint: {
      'circle-radius': DOT_RADIUS,
      'circle-color': colors.dot,
      'circle-stroke-color': colors.ring,
      'circle-stroke-width': DOT_STROKE,
    },
  });
  if (!cluster) return;
  map.addLayer({
    id: CLUSTER_LAYER,
    type: 'circle',
    source: VENDOR_SOURCE,
    filter: ['has', 'point_count'],
    paint: {
      'circle-radius': ['step', ['get', 'point_count'], 16, 50, 20, 500, 26],
      'circle-color': colors.dot,
      'circle-stroke-color': colors.ring,
      'circle-stroke-width': DOT_STROKE,
    },
  });
  map.addLayer({
    id: COUNT_LAYER,
    type: 'symbol',
    source: VENDOR_SOURCE,
    filter: ['has', 'point_count'],
    layout: { 'text-field': ['get', 'point_count_abbreviated'], 'text-font': [COUNT_FONT], 'text-size': COUNT_TEXT_SIZE },
    paint: { 'text-color': colors.clusterText },
  });
}

function remove(map: MapLibreMap): void {
  for (const id of [COUNT_LAYER, CLUSTER_LAYER, DOT_LAYER]) if (map.getLayer(id)) map.removeLayer(id);
  if (map.getSource(VENDOR_SOURCE)) map.removeSource(VENDOR_SOURCE);
}

/** Adds the vendor layers, or updates them: new data in place, a rebuild only when the list crosses the cluster threshold. */
export function showVendors(map: MapLibreMap, vendors: readonly VendorDot[], colors: VendorColors): void {
  if (!map.getSource(VENDOR_SOURCE)) {
    install(map, vendors, colors);
    return;
  }
  if (clustered.get(map) !== shouldCluster(vendors.length)) {
    remove(map);
    install(map, vendors, colors);
    return;
  }
  (map.getSource(VENDOR_SOURCE) as GeoJSONSource).setData(toFeatures(vendors));
}

/** Zooms into the cluster under the point; false when there is none. */
export async function expandClusterAt(map: MapLibreMap, point: { x: number; y: number }): Promise<boolean> {
  if (!map.getLayer(CLUSTER_LAYER)) return false;
  const [hit] = map.queryRenderedFeatures([point.x, point.y], { layers: [CLUSTER_LAYER] });
  if (!hit || hit.geometry.type !== 'Point') return false;
  const source = map.getSource(VENDOR_SOURCE) as GeoJSONSource;
  const zoom = await source.getClusterExpansionZoom(Number(hit.properties?.cluster_id));
  const [lon, lat] = hit.geometry.coordinates;
  map.easeTo({ center: [lon as number, lat as number], zoom });
  return true;
}
